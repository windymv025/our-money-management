import 'package:meta/meta.dart';

/// The tiers of a household's Plan (FR-33, FR-40); `free` is what no source
/// gives.
enum PlanTier {
  /// The Free plan.
  free('free'),

  /// Premium.
  premium('premium'),

  /// Premium with the most AI turns.
  aiUltraPlus('ai_ultra_plus');

  new(this.key);

  /// The value stored in `tier`.
  final String key;

  /// The tier stored as [key], or `null` when it is not one.
  static PlanTier? fromKey(Object? key) {
    for (final tier in values) {
      if (tier.key == key) return tier;
    }
    return null;
  }
}

/// Where a Plan source comes from (spine AD-33).
enum PlanSourceKind {
  /// A purchase in a store, through RevenueCat.
  store('store'),

  /// A gift from OurMoney.
  grant('grant'),

  /// A promo code.
  promo('promo');

  new(this.key);

  /// The value stored in `source`.
  final String key;

  /// The kind stored as [key], or `null` when it is not one.
  static PlanSourceKind? fromKey(Object? key) {
    for (final kind in values) {
      if (kind.key == key) return kind;
    }
    return null;
  }
}

/// One source of Plan, as [effectivePlan] reads it.
@immutable
final class PlanSource {
  /// Creates a source. [tier] is `premium` or `aiUltraPlus`.
  const new({
    required this.kind,
    required this.tier,
    this.startsAt,
    this.expiresAt,
    this.revokedAt,
    this.ownerActive = true,
  });

  /// Where the source comes from.
  final PlanSourceKind kind;

  /// The tier the source gives.
  final PlanTier tier;

  /// When the source starts; `null` means it already started.
  final DateTime? startsAt;

  /// When the source ends; `null` means lifetime.
  final DateTime? expiresAt;

  /// When the source was revoked, if it was.
  final DateTime? revokedAt;

  /// Whether the owner is still an active member of the household.
  final bool ownerActive;

  /// Whether the source counts at [now]: not revoked, started, not expired
  /// (an expiry equal to [now] is over) and with an active owner.
  bool isActiveAt(DateTime now) {
    if (revokedAt != null || !ownerActive) return false;
    if (startsAt case final start? when start.isAfter(now)) return false;
    return expiresAt == null || expiresAt!.isAfter(now);
  }
}

/// The Plan [effectivePlan] picks.
@immutable
final class EffectivePlan {
  /// Creates a Plan.
  const new({required this.tier, this.source, this.expiresAt});

  /// The Free plan: no source, no expiry.
  static const EffectivePlan free = EffectivePlan(tier: PlanTier.free);

  /// The tier.
  final PlanTier tier;

  /// The winning source; `null` for Free.
  final PlanSourceKind? source;

  /// When the winning source ends; `null` for lifetime and for Free.
  final DateTime? expiresAt;

  /// Whether the household has any paid tier.
  bool get isPaid => tier != PlanTier.free;

  @override
  bool operator ==(Object other) =>
      other is EffectivePlan &&
      other.tier == tier &&
      other.source == source &&
      other.expiresAt == expiresAt;

  @override
  int get hashCode => Object.hash(tier, source, expiresAt);

  @override
  String toString() => 'EffectivePlan($tier, $source, $expiresAt)';
}

/// The Plan of [sources] at [now] (spine AD-33): the highest tier among the
/// active sources, then the furthest expiry (lifetime is furthest); Free
/// when none is active. The first of two equal sources wins.
///
/// Pure. The TypeScript copy is `functions/src/plan/effective_plan.ts`; both
/// run `test/fixtures/effective_plan_cases.json`.
EffectivePlan effectivePlan(Iterable<PlanSource> sources, DateTime now) {
  PlanSource? best;
  for (final source in sources) {
    if (!source.isActiveAt(now)) continue;
    if (best == null || _beats(source, best)) best = source;
  }
  if (best == null) return EffectivePlan.free;
  return EffectivePlan(
    tier: best.tier,
    source: best.kind,
    expiresAt: best.expiresAt,
  );
}

bool _beats(PlanSource candidate, PlanSource best) {
  final byTier = candidate.tier.index - best.tier.index;
  if (byTier != 0) return byTier > 0;
  final candidateEnd = candidate.expiresAt;
  final bestEnd = best.expiresAt;
  if (bestEnd == null) return false;
  if (candidateEnd == null) return true;
  return candidateEnd.isAfter(bestEnd);
}
