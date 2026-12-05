import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Size of the icon in front of each step of S5.
const double homeScreenHintStepIconSize = 24;

/// Opens S5 over the whole app (root navigator) as a DESIGN `bottom-sheet`.
Future<void> showHomeScreenHintSheet(BuildContext context) =>
    showAppModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const HomeScreenHintSheet(),
    );

/// S5 (FR-56, Story 1.9): how to add OurMoney to the iPhone Home Screen
/// from Safari, and why.
///
/// The sheet's frame (background, top corners, handle, scrim) comes from
/// the theme's `bottomSheetTheme`. On top: the title (`headline-sm`, a
/// heading for screen readers) and "Đóng"; below, scrolling when the text
/// is large: the intro, three steps with their icons, and the two reasons
/// under "Vì sao nên thêm".
///
/// Show it with [showHomeScreenHintSheet].
class HomeScreenHintSheet extends StatelessWidget {
  /// Creates S5.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final bodyStyle = AppTypography.bodyMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.margin,
          0,
          AppSpacing.margin,
          AppSpacing.spaceLg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.homeScreenHintTitle,
                      style: AppTypography.headlineSm.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                TextButton(
                  autofocus: true,
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.commonClose),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.homeScreenHintIntro, style: bodyStyle),
                    const SizedBox(height: AppSpacing.spaceMd),
                    _Step(
                      icon: Symbols.ios_share_rounded,
                      text: l10n.homeScreenHintStepShare,
                    ),
                    const SizedBox(height: AppSpacing.spaceSmMd),
                    _Step(
                      icon: Symbols.add_box_rounded,
                      text: l10n.homeScreenHintStepAdd,
                    ),
                    const SizedBox(height: AppSpacing.spaceSmMd),
                    _Step(
                      icon: Symbols.check_circle_rounded,
                      text: l10n.homeScreenHintStepConfirm,
                    ),
                    const SizedBox(height: AppSpacing.spaceLg),
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.homeScreenHintWhyHeading,
                        style: AppTypography.labelLg.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    Text(l10n.homeScreenHintWhyData, style: bodyStyle),
                    const SizedBox(height: AppSpacing.spaceSm),
                    Text(l10n.homeScreenHintWhyReminders, style: bodyStyle),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One step of S5: an icon in `primary`, then the step in `body-md`
/// `on-surface`.
class _Step extends StatelessWidget {
  const new({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Icon(
            icon,
            size: homeScreenHintStepIconSize,
            color: colors.primary,
          ),
        ),
        const SizedBox(width: AppSpacing.spaceSmMd),
        Expanded(
          child: Text(
            text,
            style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
          ),
        ),
      ],
    );
  }
}
