import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/cached_formats.dart';

/// The name of [tier] in the language of [l10n].
String planTierLabel(AppLocalizations l10n, PlanTier tier) => switch (tier) {
  PlanTier.free => l10n.planTierFree,
  PlanTier.premium => l10n.planTierPremium,
  PlanTier.aiUltraPlus => l10n.planTierAiUltraPlus,
};

/// Where a Plan comes from, in the language of [l10n].
String planSourceLabel(AppLocalizations l10n, PlanSourceKind source) =>
    switch (source) {
      PlanSourceKind.store => l10n.planSourceStore,
      PlanSourceKind.grant => l10n.planSourceGrant,
      PlanSourceKind.promo => l10n.planSourcePromo,
    };

/// "Hết hạn" with the date, or "Trọn đời" when [expiresAt] is `null`.
String planExpiryLabel(
  AppLocalizations l10n,
  String locale,
  DateTime? expiresAt,
) => expiresAt == null
    ? l10n.planLifetime
    : l10n.planExpiresOn(dateYMMMdFormatOf(locale).format(expiresAt.toLocal()));

/// The second line of a plan: the source and the expiry for a paid plan, the
/// Free note for Free.
String planDetailsLabel(
  AppLocalizations l10n,
  String locale,
  EffectivePlan plan,
) {
  final source = plan.source;
  if (source == null) return l10n.planFreeHelper;
  return '${planSourceLabel(l10n, source)} · '
      '${planExpiryLabel(l10n, locale, plan.expiresAt)}';
}
