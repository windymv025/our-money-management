import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart'
    show ledgerZonePath;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meal_plan_proposal.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:our_money/services/error_reporter.dart';

/// The collection of proposals under the private zone of a member.
const String proposalsCollection = 'proposals';

/// How long a status write may wait for the server before it counts as
/// queued: offline, Firestore keeps the write and sends it later.
const Duration proposalWriteWait = Duration(seconds: 3);

/// Fixed `reason` of every [ProposalFailedError] report.
const String proposalFailedReason = 'ai proposal failed';

/// Reported to the `ErrorReporter` when a proposal call fails for an
/// unexpected reason. Holds only the error [code], never the proposal
/// (AD-15).
@immutable
final class ProposalFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'ProposalFailedError($code)';
}

DateTime? _timeOf(Object? value) =>
    value is Timestamp ? value.toDate().toUtc() : null;

/// The [AiProposal] stored in [data], or `null` when it does not look like
/// one.
AiProposal? aiProposalFrom(Map<String, Object?> data) {
  final id = data['id'];
  final action = ProposalAction.fromWire(data['action']);
  final created = _timeOf(data['created_at']);
  final expires = _timeOf(data['expires_at']);
  final payload = data['payload'];
  final client = data['client_name'];
  if (id is! String ||
      action == null ||
      created == null ||
      expires == null ||
      payload is! Map) {
    return null;
  }
  final target = data['target_id'];
  return AiProposal(
    id: id,
    action: action,
    targetId: target is String ? target : null,
    targetZone: ProposalZone.fromWire(data['target_zone']),
    baseEditedAt: _timeOf(data['base_edited_at']),
    payload: {
      for (final entry in payload.entries)
        if (entry.key is String) entry.key as String: entry.value,
    },
    clientName: client is String ? client : '',
    createdAt: created,
    expiresAt: expires,
  );
}

/// The [MealPlanProposal] stored in [data] (`action: meal_plan`), or `null`
/// when it is not one or does not look like one. A malformed item makes the
/// whole proposal `null`: the app never applies half of a plan.
MealPlanProposal? mealPlanProposalFrom(Map<String, Object?> data) {
  final id = data['id'];
  final created = _timeOf(data['created_at']);
  final expires = _timeOf(data['expires_at']);
  final payload = data['payload'];
  final profileId = data['target_id'];
  if (data['action'] != mealPlanActionWire ||
      id is! String ||
      profileId is! String ||
      created == null ||
      expires == null ||
      payload is! Map) {
    return null;
  }
  final mode = MealPlanMode.fromWire(payload['mode']);
  final rawItems = payload['items'];
  if (mode == null || rawItems is! List || rawItems.isEmpty) return null;
  final items = <ProposedMealItem>[];
  for (final raw in rawItems) {
    if (raw is! Map) return null;
    final day = raw['occurred_on'];
    final quantity = raw['quantity'];
    final food = raw['food_id'];
    final meal = MealType.fromWire(raw['meal']);
    final parsedDay = day is String ? CalendarDay.tryParse(day) : null;
    if (parsedDay == null || meal == null || food is! String) return null;
    if (quantity is! num || !quantity.isFinite || quantity <= 0) return null;
    final cooking = raw['cooking'];
    final note = raw['note'];
    items.add(
      ProposedMealItem(
        day: parsedDay,
        meal: meal,
        foodId: food,
        quantity: quantity.toDouble(),
        cooking: cooking is String ? cooking : null,
        note: note is String ? note : null,
      ),
    );
  }
  final note = payload['note'];
  final client = data['client_name'];
  return MealPlanProposal(
    id: id,
    profileId: profileId,
    mode: mode,
    items: items,
    note: note is String && note.isNotEmpty ? note : null,
    clientName: client is String ? client : '',
    createdAt: created,
    expiresAt: expires,
  );
}

/// [ProposalRepository] on `households/{hid}/private/{membershipId}/proposals`.
///
/// Reads the `pending` ones; marks one `confirmed` or `dismissed` with
/// `status` and `resolved_at` = the server time, the only change the rules
/// allow. Never throws: a refused write gives [SyncRejectedFailure] and goes
/// to [reporter] as a [ProposalFailedError] with the error code only.
class FirestoreProposalRepository implements ProposalRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({this.reporter, FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  /// Receives a [ProposalFailedError] for every unexpected failure.
  final ErrorReporter? reporter;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _proposals(
    String householdId,
    String membershipId,
  ) => _firestore.collection(
    '${ledgerZonePath(householdId, membershipId)}/$proposalsCollection',
  );

  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    unawaited(
      sink.recordError(
        ProposalFailedError(code),
        StackTrace.current,
        reason: proposalFailedReason,
      ),
    );
  }

  @override
  Stream<List<AiProposal>> watchPending(
    String householdId,
    String membershipId,
  ) {
    try {
      return _proposals(
        householdId,
        membershipId,
      ).where('status', isEqualTo: 'pending').snapshots().map((snapshot) {
        final proposals = [
          for (final doc in snapshot.docs) ?aiProposalFrom(doc.data()),
        ];
        return proposals..sort((a, b) {
          final byTime = b.createdAt.compareTo(a.createdAt);
          return byTime != 0 ? byTime : b.id.compareTo(a.id);
        });
      });
    } on Object {
      // Firebase did not start (or the device is not signed in yet): there
      // is nothing to show. Not reported: the book watches this on every start.
      return Stream.value(const []);
    }
  }

  @override
  Stream<List<MealPlanProposal>> watchPendingMealPlans(
    String householdId,
    String membershipId,
  ) {
    try {
      return _proposals(
        householdId,
        membershipId,
      ).where('status', isEqualTo: 'pending').snapshots().map((snapshot) {
        final proposals = [
          for (final doc in snapshot.docs) ?mealPlanProposalFrom(doc.data()),
        ];
        return proposals..sort((a, b) {
          final byTime = b.createdAt.compareTo(a.createdAt);
          return byTime != 0 ? byTime : b.id.compareTo(a.id);
        });
      });
    } on Object {
      return Stream.value(const []);
    }
  }

  @override
  Future<Result<void, Failure>> markConfirmed(
    String householdId,
    String membershipId,
    String id,
  ) => _resolve(householdId, membershipId, id, 'confirmed');

  @override
  Future<Result<void, Failure>> markDismissed(
    String householdId,
    String membershipId,
    String id,
  ) => _resolve(householdId, membershipId, id, 'dismissed');

  Future<Result<void, Failure>> _resolve(
    String householdId,
    String membershipId,
    String id,
    String status,
  ) async {
    try {
      await _proposals(householdId, membershipId)
          .doc(id)
          .update({
            'status': status,
            'resolved_at': FieldValue.serverTimestamp(),
          })
          .timeout(proposalWriteWait);
      return const Ok(null);
    } on TimeoutException {
      // Offline: Firestore keeps the write and sends it when it can.
      return const Ok(null);
    } on FirebaseException catch (error) {
      _report(error.code);
      return const Err(SyncRejectedFailure());
    } on Object {
      _report(ProposalFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }
}
