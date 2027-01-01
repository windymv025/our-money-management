import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/household/household_choice.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Minimum height of a row of the [HouseholdSwitcherSheet] (DESIGN
/// `picker-sheet` `rowMinHeight`), above the 48 dp touch target.
const double householdSwitcherRowMinHeight = 56;

/// Key of the progress ring S9 shows while a household loads.
const ValueKey<String> householdSwitcherLoadingKey = ValueKey(
  'household-switcher-loading',
);

/// Opens S9 over the whole app (root navigator) as a DESIGN `bottom-sheet`.
Future<void> showHouseholdSwitcherSheet(BuildContext context) =>
    showAppModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const HouseholdSwitcherSheet(),
    );

/// S9, the household list (FR-3, FR-4): the user's `active` households
/// ([householdChoicesProvider]), sorted by name, each with its house icon,
/// its name and the user's role in it; the current household has a check
/// and is `selected` for screen readers. After the list: "Tạo Hộ mới"
/// (S3) and "Tham gia bằng mã" (S4 with an empty code field).
///
/// The sheet's frame comes from the theme's `bottomSheetTheme`; on top the
/// title "Chọn Hộ" (a heading) and "Đóng", as every DESIGN `bottom-sheet`.
/// While a household loads, a progress ring stands in for the whole list.
///
/// Choosing another household closes the sheet, makes it the household of
/// the session ([PreferredHouseholdId.set], which also saves it as the one
/// used last) and goes to the book; choosing the current one only closes the
/// sheet. Works offline, from the data on the device.
///
/// Show it with [showHouseholdSwitcherSheet].
class HouseholdSwitcherSheet extends ConsumerWidget {
  /// Creates S9.
  const new({super.key});

  /// Closes the sheet, then goes to [location] with the app's router.
  void _closeAndGo(BuildContext context, String location) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.go(location);
  }

  void _choose(BuildContext context, WidgetRef ref, HouseholdChoice choice) {
    if (choice.isCurrent) {
      Navigator.of(context).pop();
      return;
    }
    final preferred = ref.read(preferredHouseholdIdProvider.notifier);
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    preferred.set(choice.id);
    router.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final choices = ref.watch(householdChoicesProvider);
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
                      l10n.householdSwitcherTitle,
                      style: AppTypography.headlineSm.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                TextButton(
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
                    switch (choices) {
                      AsyncData(:final value) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final choice in value)
                            _SheetRow(
                              icon: Symbols.house_rounded,
                              iconColor: colors.primary,
                              title: choice.name,
                              subtitle: roleLabel(l10n, choice.role),
                              selected: choice.isCurrent,
                              onTap: () => _choose(context, ref, choice),
                            ),
                        ],
                      ),
                      AsyncError() => const SizedBox.shrink(),
                      AsyncLoading() => const Padding(
                        key: householdSwitcherLoadingKey,
                        padding: EdgeInsets.symmetric(
                          vertical: AppSpacing.spaceMd,
                        ),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    },
                    const SizedBox(height: AppSpacing.spaceXs),
                    const Divider(height: AppSpacing.spaceMd),
                    _SheetRow(
                      icon: Symbols.add_rounded,
                      iconColor: colors.onSurfaceVariant,
                      title: l10n.householdSwitcherCreate,
                      onTap: () =>
                          _closeAndGo(context, AppRoutes.createHousehold),
                    ),
                    _SheetRow(
                      icon: Symbols.vpn_key_rounded,
                      iconColor: colors.onSurfaceVariant,
                      title: l10n.householdSwitcherJoin,
                      onTap: () => _closeAndGo(context, AppRoutes.join),
                    ),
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

/// One row of S9, at least [householdSwitcherRowMinHeight] tall: [icon],
/// [title] in `body-lg` over the optional [subtitle] in `body-md`
/// `on-surface-variant`, and a `check` when [selected] (never color alone).
/// A button for screen readers, with the [selected] state of a household
/// row (`null` for the two rows after the list).
class _SheetRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.selected,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final bool? selected;
  final VoidCallback onTap;

  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(AppRadius.base),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final subtitle = this.subtitle;
    final row = Material(
      type: MaterialType.transparency,
      child: FocusRing(
        borderRadius: _radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: _radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: householdSwitcherRowMinHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceSm),
              child: Row(
                children: [
                  ExcludeSemantics(child: Icon(icon, color: iconColor)),
                  const SizedBox(width: AppSpacing.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTypography.bodyLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle,
                            style: AppTypography.bodyMd.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (selected ?? false) ...[
                    const SizedBox(width: AppSpacing.spaceSm),
                    ExcludeSemantics(
                      child: Icon(Symbols.check_rounded, color: colors.primary),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(button: true, selected: selected, child: row),
    );
  }
}
