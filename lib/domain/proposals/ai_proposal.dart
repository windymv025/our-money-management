// A proposal from an external AI (Story 14.4, AD-26): what the `mcp`
// function stored under the member's private zone for the member to confirm
// or dismiss. The AI only proposes; the app is the only writer of the ledger.

import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_proposal.dart';

/// What a proposal asks for.
enum ProposalAction {
  /// A new transaction (Thêm).
  create('create'),

  /// Changes to a transaction (Sửa).
  edit('edit'),

  /// The delete of a transaction (Xoá).
  delete('delete');

  new(this.wireName);

  /// The value stored in `action`.
  final String wireName;

  /// The action stored as [value], or `null`.
  static ProposalAction? fromWire(Object? value) {
    for (final action in values) {
      if (action.wireName == value) return action;
    }
    return null;
  }
}

/// Where the target transaction of an edit or delete lives.
enum ProposalZone {
  /// The household's shared book.
  shared('shared'),

  /// The member's private zone.
  private('private');

  new(this.wireName);

  /// The value stored in `target_zone`.
  final String wireName;

  /// The zone stored as [value], or `null`.
  static ProposalZone? fromWire(Object? value) {
    for (final zone in values) {
      if (zone.wireName == value) return zone;
    }
    return null;
  }
}

/// One pending proposal of the signed-in member.
@immutable
final class AiProposal {
  /// Creates a proposal.
  const new({
    required this.id,
    required this.action,
    required this.payload,
    required this.clientName,
    required this.createdAt,
    required this.expiresAt,
    this.targetId,
    this.targetZone,
    this.baseEditedAt,
  });

  /// The proposal ID (a UUID v7); it is also the `proposal_id` of the
  /// transaction a confirmation creates.
  final String id;

  /// What it asks for.
  final ProposalAction action;

  /// The transaction an edit or delete is about, `null` for a new one.
  final String? targetId;

  /// Where that transaction was when proposed.
  final ProposalZone? targetZone;

  /// The `edited_at` of the target when proposed; the card warns when the
  /// target has been edited since.
  final DateTime? baseEditedAt;

  /// The proposed fields, as the server stored them: `kind`, `amount`,
  /// `account_id`, `to_account_id`, `category_id`, `occurred_on`,
  /// `occurred_time`, `note`, `currency` for a new transaction; only the
  /// changed ones for an edit; empty for a delete. Amounts are integers in
  /// the minor unit.
  final Map<String, Object?> payload;

  /// The name of the AI app that proposed it (user data: never logged).
  final String clientName;

  /// When it was proposed.
  final DateTime createdAt;

  /// When it expires (7 days after [createdAt]).
  final DateTime expiresAt;

  /// Whether it has expired at [now]; an expired proposal does not show.
  bool isExpiredAt(DateTime now) => !expiresAt.isAfter(now);

  @override
  bool operator ==(Object other) =>
      other is AiProposal &&
      other.id == id &&
      other.action == action &&
      other.targetId == targetId &&
      other.targetZone == targetZone &&
      other.baseEditedAt == baseEditedAt &&
      _samePayload(other.payload, payload) &&
      other.clientName == clientName &&
      other.createdAt == createdAt &&
      other.expiresAt == expiresAt;

  @override
  int get hashCode => Object.hash(
    id,
    action,
    targetId,
    targetZone,
    baseEditedAt,
    payload.entries.fold<int>(0, (sum, e) => sum ^ Object.hash(e.key, e.value)),
    clientName,
    createdAt,
    expiresAt,
  );

  // Never print the payload or the client name: user data.
  @override
  String toString() => 'AiProposal($id, ${action.wireName})';

  static bool _samePayload(Map<String, Object?> a, Map<String, Object?> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }
}

/// The pending proposals of one member's private zone (Story 14.4). The
/// server creates them; the app only reads them and marks them `confirmed`
/// or `dismissed` (the rules allow nothing else).
abstract interface class ProposalRepository {
  /// The `pending` proposals of [membershipId] in [householdId], newest
  /// first, then every change. Includes proposals past `expires_at` that
  /// the hourly job has not marked yet: filter with [AiProposal.isExpiredAt].
  Stream<List<AiProposal>> watchPending(
    String householdId,
    String membershipId,
  );

  /// The `pending` meal plan proposals (`action: meal_plan`, Story 23.3) of
  /// [membershipId], newest first, then every change. Expired ones are
  /// included: filter with [MealPlanProposal.isExpiredAt].
  Stream<List<MealPlanProposal>> watchPendingMealPlans(
    String householdId,
    String membershipId,
  );

  /// Marks proposal [id] `confirmed`. Works offline: the write waits in the
  /// Firestore queue.
  Future<Result<void, Failure>> markConfirmed(
    String householdId,
    String membershipId,
    String id,
  );

  /// Marks proposal [id] `dismissed`.
  Future<Result<void, Failure>> markDismissed(
    String householdId,
    String membershipId,
    String id,
  );
}

/// The proposals of [all] that show at [now]: not expired.
List<AiProposal> liveProposals(Iterable<AiProposal> all, DateTime now) => [
  for (final proposal in all)
    if (!proposal.isExpiredAt(now)) proposal,
];

/// A [ProposalRepository] with no proposals, for an app that has not set up
/// the Firebase one (a test, or before sign-in): nothing shows, and marking
/// one does nothing.
final class NoProposalRepository implements ProposalRepository {
  /// Creates the repository.
  const new();

  @override
  Stream<List<AiProposal>> watchPending(
    String householdId,
    String membershipId,
  ) => Stream.value(const []);

  @override
  Stream<List<MealPlanProposal>> watchPendingMealPlans(
    String householdId,
    String membershipId,
  ) => Stream.value(const []);

  @override
  Future<Result<void, Failure>> markConfirmed(
    String householdId,
    String membershipId,
    String id,
  ) async => const Ok(null);

  @override
  Future<Result<void, Failure>> markDismissed(
    String householdId,
    String membershipId,
    String id,
  ) async => const Ok(null);
}
