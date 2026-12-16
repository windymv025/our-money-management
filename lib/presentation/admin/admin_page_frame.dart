import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_user.dart';
import 'package:our_money/domain/admin/usage_marker.dart' show vietnamDay;
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The widest a user page of the admin console grows.
const double adminPageMaxWidth = 1100;

/// The widest the single-column pages (S57) grow.
const double adminNarrowPageMaxWidth = 720;

/// A scrolling page of the admin console: [child] with the window's margin,
/// centred and at most [maxWidth] wide.
class AdminPageFrame extends StatelessWidget {
  /// Creates the frame.
  const new({
    super.key,
    required this.child,
    this.maxWidth = adminNarrowPageMaxWidth,
  });

  /// The content.
  final Widget child;

  /// The widest the content grows.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final expanded =
        WindowClass.fromWidth(MediaQuery.sizeOf(context).width) ==
        WindowClass.expanded;
    final margin = expanded ? AppSpacing.marginDesktop : AppSpacing.margin;
    return SingleChildScrollView(
      padding: EdgeInsets.all(margin),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
}

/// The Vietnam day [day] (`YYYY-MM-DD`) as the user reads it, or [none] when
/// it is `null` or not a day.
String adminDayText(String? day, AppLanguage language, String none) {
  final parts = day?.split('-');
  if (parts == null || parts.length != 3) return none;
  final numbers = parts.map(int.tryParse).toList();
  if (numbers.contains(null)) return none;
  return formatDay(numbers[0]!, numbers[1]!, numbers[2]!, language);
}

/// The Vietnam day of [time] as the user reads it, or [none] when `null`.
String adminTimeText(DateTime? time, AppLanguage language, String none) =>
    time == null ? none : adminDayText(vietnamDay(time), language, none);

/// The name of a Plan tier.
String adminTierLabel(AppLocalizations l10n, AdminPlanTier tier) =>
    switch (tier) {
      AdminPlanTier.free => l10n.planTierFree,
      AdminPlanTier.premium => l10n.planTierPremium,
      AdminPlanTier.aiUltraPlus => l10n.planTierAiUltraPlus,
    };

/// The name of a Plan source kind.
String adminSourceKindLabel(AppLocalizations l10n, AdminSourceKind kind) =>
    switch (kind) {
      AdminSourceKind.store => l10n.adminSourceStore,
      AdminSourceKind.grant => l10n.adminSourceGrant,
      AdminSourceKind.promo => l10n.adminSourcePromo,
    };

/// The plain-language line of an [AdminFailure] of an action.
String adminFailureText(AppLocalizations l10n, AdminFailure failure) =>
    switch (failure) {
      AdminFailure.notFound => l10n.adminFailNotFound,
      AdminFailure.failedPrecondition => l10n.adminFailPrecondition,
      AdminFailure.invalid => l10n.adminFailInvalid,
      AdminFailure.networkRequired => l10n.adminFailNetwork,
      AdminFailure.reauth => l10n.adminFailReauth,
      AdminFailure.permissionDenied ||
      AdminFailure.unknown => l10n.adminFailGeneric,
    };
