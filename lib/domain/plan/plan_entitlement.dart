import 'package:meta/meta.dart';
import 'package:our_money/domain/plan/effective_plan.dart';

/// One of the user's own Plan sources: a gift, a promo code or a store
/// purchase (`entitlements/{id}`, spine AD-33). Read only: the server writes
/// them.
@immutable
final class PlanEntitlement {
  /// Creates an entitlement.
  const new({
    required this.id,
    required this.kind,
    required this.tier,
    required this.appliedHouseholdId,
    required this.startsAt,
    required this.expiresAt,
    required this.revokedAt,
  });

  /// The entitlement's ID (UUID v7).
  final String id;

  /// Where it comes from.
  final PlanSourceKind kind;

  /// The tier it gives: `premium` or `aiUltraPlus`.
  final PlanTier tier;

  /// The household it applies to; `null` when it is not applied.
  final String? appliedHouseholdId;

  /// When it starts; `null` means it already started.
  final DateTime? startsAt;

  /// When it ends; `null` means lifetime.
  final DateTime? expiresAt;

  /// When it was revoked; `null` when it was not.
  final DateTime? revokedAt;

  /// Whether it was revoked.
  bool get isRevoked => revokedAt != null;

  /// Whether it has ended at [now] (not counting a revoke).
  bool isExpiredAt(DateTime now) =>
      expiresAt != null && !expiresAt!.isAfter(now);

  /// Whether it can still be applied at [now]: not revoked, not expired.
  bool isOpenAt(DateTime now) => !isRevoked && !isExpiredAt(now);

  @override
  bool operator ==(Object other) =>
      other is PlanEntitlement &&
      other.id == id &&
      other.kind == kind &&
      other.tier == tier &&
      other.appliedHouseholdId == appliedHouseholdId &&
      other.startsAt == startsAt &&
      other.expiresAt == expiresAt &&
      other.revokedAt == revokedAt;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    tier,
    appliedHouseholdId,
    startsAt,
    expiresAt,
    revokedAt,
  );
}

/// The household's Plan summary (`households/{hid}/server/plan`): the active
/// sources the server found, so the app can run [effectivePlan] again at any
/// moment and an expiry takes effect at once.
@immutable
final class HouseholdPlanSummary {
  /// Creates a summary.
  const new({required this.sources});

  /// The summary of a household without a plan document: Free.
  static const HouseholdPlanSummary none = HouseholdPlanSummary(sources: []);

  /// The sources applied to the household, short: kind, tier, expiry.
  final List<PlanSource> sources;

  /// The Plan at [now]: [effectivePlan] over [sources].
  EffectivePlan at(DateTime now) => effectivePlan(sources, now);

  @override
  bool operator ==(Object other) =>
      other is HouseholdPlanSummary && _sameSources(other.sources, sources);

  @override
  int get hashCode => Object.hashAll(
    sources.map((s) => Object.hash(s.kind, s.tier, s.expiresAt)),
  );
}

bool _sameSources(List<PlanSource> a, List<PlanSource> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].kind != b[i].kind ||
        a[i].tier != b[i].tier ||
        a[i].expiresAt != b[i].expiresAt) {
      return false;
    }
  }
  return true;
}
