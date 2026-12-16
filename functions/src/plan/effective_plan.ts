// `effectivePlan(sources, now)` (Story 18.1, spine AD-33): the Plan a
// household has from every source applied to it. Pure: no clock, no I/O. The
// Dart copy is `lib/domain/plan/effective_plan.dart`; both run
// `test/fixtures/effective_plan_cases.json`, so they cannot drift apart.

/** The tiers a source can give; `free` is what no source gives. */
export type PlanTier = 'free' | 'premium' | 'ai_ultra_plus';

/** A tier a source gives. */
export type SourceTier = Exclude<PlanTier, 'free'>;

/** Where a source comes from. */
export type PlanSourceKind = 'store' | 'grant' | 'promo';

/** One source, as `effectivePlan` reads it. */
export interface PlanSourceInput {
  readonly source: PlanSourceKind;
  readonly tier: SourceTier;
  /** `null` means the source already started. */
  readonly startsAt: Date | null;
  /** `null` means lifetime. */
  readonly expiresAt: Date | null;
  readonly revokedAt: Date | null;
  /** Whether the owner is still an active member of the household. */
  readonly ownerActive: boolean;
}

/** The Plan `effectivePlan` picks. */
export interface EffectivePlan {
  readonly tier: PlanTier;
  /** The winning source; `null` for `free`. */
  readonly source: PlanSourceKind | null;
  /** The winning source's expiry; `null` for lifetime and for `free`. */
  readonly expiresAt: Date | null;
}

export const FREE_PLAN: EffectivePlan = { tier: 'free', source: null, expiresAt: null };

const TIER_RANK: Readonly<Record<PlanTier, number>> = { free: 0, premium: 1, ai_ultra_plus: 2 };

/** Whether [source] counts at [now]. */
export function isSourceActive(source: PlanSourceInput, now: Date): boolean {
  if (source.revokedAt !== null) return false;
  if (!source.ownerActive) return false;
  if (source.startsAt !== null && source.startsAt.getTime() > now.getTime()) return false;
  return source.expiresAt === null || source.expiresAt.getTime() > now.getTime();
}

/** Millisecond value for ordering expiries; lifetime is the furthest. */
function expiryOrder(expiresAt: Date | null): number {
  return expiresAt === null ? Number.POSITIVE_INFINITY : expiresAt.getTime();
}

/**
 * The Plan of [sources] at [now]: the highest tier among the active sources,
 * then the furthest expiry (lifetime is furthest); `free` when none is active.
 * The first of two equal sources wins.
 */
export function effectivePlan(sources: readonly PlanSourceInput[], now: Date): EffectivePlan {
  let best: PlanSourceInput | undefined;
  for (const source of sources) {
    if (!isSourceActive(source, now)) continue;
    if (best === undefined) {
      best = source;
      continue;
    }
    const byTier = TIER_RANK[source.tier] - TIER_RANK[best.tier];
    if (byTier > 0 || (byTier === 0 && expiryOrder(source.expiresAt) > expiryOrder(best.expiresAt))) {
      best = source;
    }
  }
  if (best === undefined) return FREE_PLAN;
  return { tier: best.tier, source: best.source, expiresAt: best.expiresAt };
}
