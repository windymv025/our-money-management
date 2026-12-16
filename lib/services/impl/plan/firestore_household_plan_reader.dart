import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:our_money/domain/plan/plan_ports.dart';
import 'package:our_money/services/error_reporter.dart';

/// Fixed `reason` of a plan read failure report.
const String planReadFailedReason = 'plan read failed';

/// Reported to the `ErrorReporter` when the plan document cannot be read for
/// a reason other than losing access. Holds the error code only.
final class PlanReadFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or `unexpected`.
  final String code;

  @override
  String toString() => 'PlanReadFailedError($code)';
}

/// The summary in the data of `households/{hid}/server/plan`: its `sources`
/// (kind, tier, expiry), each one valid, never throwing. `null` data (no
/// document yet) is [HouseholdPlanSummary.none]. A source that is not well
/// formed is left out, so it never gives a paid plan by mistake.
HouseholdPlanSummary planSummaryFromData(Map<String, dynamic>? data) {
  final sources = data?['sources'];
  if (sources is! List) return HouseholdPlanSummary.none;
  final result = <PlanSource>[];
  for (final entry in sources) {
    if (entry is! Map) continue;
    final kind = PlanSourceKind.fromKey(entry['source']);
    final tier = PlanTier.fromKey(entry['tier']);
    if (kind == null || tier == null || tier == PlanTier.free) continue;
    final expires = entry['expires_at'];
    if (expires != null && expires is! Timestamp) continue;
    result.add(
      PlanSource(
        kind: kind,
        tier: tier,
        expiresAt: expires is Timestamp ? expires.toDate().toUtc() : null,
      ),
    );
  }
  return HouseholdPlanSummary(sources: result);
}

/// [PlanReader] on `households/{hid}/server/plan` (Story 18.1, AD-33): the
/// server writes the summary, every active member reads it. The device runs
/// [effectivePlan] over its `sources` itself, so an expiry takes effect at
/// once ([planOverTime]); offline, the Firestore cache answers.
///
/// A document that does not exist, cannot be read or holds nothing valid is
/// Free. Losing access (`permission-denied`, for example after leaving the
/// household) is Free without a report; other failures are reported with the
/// error code only.
class FirestoreHouseholdPlanReader implements PlanReader {
  /// Creates the reader. [firestore] defaults to the default Firebase app's
  /// instance, read only when needed; [clock] to the device clock.
  new({FirebaseFirestore? firestore, this.reporter, DateTime Function()? clock})
    : _firestoreOverride = firestore,
      _clock = clock ?? DateTime.now;

  final FirebaseFirestore? _firestoreOverride;
  final DateTime Function() _clock;

  /// Receives read failures, with their error code only.
  final ErrorReporter? reporter;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  /// The summary of [householdId], then every change.
  Stream<HouseholdPlanSummary> watchSummary(String householdId) {
    final Stream<DocumentSnapshot<Map<String, dynamic>>> source;
    try {
      source = _firestore
          .collection('households')
          .doc(householdId)
          .collection('server')
          .doc('plan')
          .snapshots();
    } on Object catch (error) {
      _report(error);
      return Stream.value(HouseholdPlanSummary.none);
    }
    return source
        .map((snapshot) => planSummaryFromData(snapshot.data()))
        .transform(
          StreamTransformer.fromHandlers(
            handleError: (error, stack, sink) {
              if (!(error is FirebaseException &&
                  error.code == 'permission-denied')) {
                _report(error);
              }
              sink.add(HouseholdPlanSummary.none);
            },
          ),
        );
  }

  @override
  Stream<EffectivePlan> watchPlan(String householdId) =>
      planOverTime(watchSummary(householdId), clock: _clock);

  @override
  Stream<HouseholdPlanTier> watch(String householdId) =>
      watchPlan(householdId).map(householdPlanTierOf).distinct();

  void _report(Object error) {
    final sink = reporter;
    if (sink == null) return;
    final code = error is FirebaseException ? error.code : 'unexpected';
    try {
      unawaited(
        sink
            .recordError(
              PlanReadFailedError(code),
              StackTrace.current,
              reason: planReadFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the plan.
    }
  }
}
