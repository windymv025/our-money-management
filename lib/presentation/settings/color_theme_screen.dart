import 'dart:async';

import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/settings/settings_controller.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/color_theme_provider.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/hero_gradient.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// The name of [theme] in the language of [l10n].
String colorThemeNameOf(AppLocalizations l10n, ColorTheme theme) =>
    switch (theme.scheme) {
      FlexScheme.deepBlue => l10n.colorThemeNameDeepBlue,
      FlexScheme.bigStone => l10n.colorThemeNameBigStone,
      FlexScheme.money => l10n.colorThemeNameMoney,
      FlexScheme.indigoM3 => l10n.colorThemeNameIndigoM3,
      FlexScheme.sakura => l10n.colorThemeNameSakura,
      FlexScheme.mandyRed => l10n.colorThemeNameMandyRed,
      FlexScheme.jungle => l10n.colorThemeNameJungle,
      FlexScheme.gold => l10n.colorThemeNameGold,
      FlexScheme.deepPurple => l10n.colorThemeNameDeepPurple,
      FlexScheme.outerSpace => l10n.colorThemeNameOuterSpace,
      FlexScheme.barossa => l10n.colorThemeNameBarossa,
      FlexScheme.red => l10n.colorThemeNameRed,
      FlexScheme.deepOrangeM3 => l10n.colorThemeNameDeepOrangeM3,
      FlexScheme.orangeM3 => l10n.colorThemeNameOrangeM3,
      FlexScheme.mango => l10n.colorThemeNameMango,
      FlexScheme.limeM3 => l10n.colorThemeNameLimeM3,
      FlexScheme.green => l10n.colorThemeNameGreen,
      FlexScheme.tealM3 => l10n.colorThemeNameTealM3,
      FlexScheme.cyanM3 => l10n.colorThemeNameCyanM3,
      FlexScheme.blueWhale => l10n.colorThemeNameBlueWhale,
      FlexScheme.blue => l10n.colorThemeNameBlue,
      FlexScheme.shadViolet => l10n.colorThemeNameShadViolet,
      FlexScheme.purpleM3 => l10n.colorThemeNamePurpleM3,
      FlexScheme.shadRose => l10n.colorThemeNameShadRose,
      FlexScheme.redWine => l10n.colorThemeNameRedWine,
      FlexScheme.espresso => l10n.colorThemeNameEspresso,
      FlexScheme.greyLaw => l10n.colorThemeNameGreyLaw,
      FlexScheme.greys => l10n.colorThemeNameGreys,
      FlexScheme.sanJuanBlue => l10n.colorThemeNameSanJuanBlue,
      _ => theme.name,
    };

/// The key of the tile of the theme named [name] (`color-theme-<name>`).
ValueKey<String> colorThemeTileKey(String name) =>
    ValueKey('color-theme-$name');

/// The color theme screen (S34 > "Chủ đề màu", Story 1.11, FR-25): a grid of
/// the themes, free ones first. Each tile shows the name and three swatches
/// (`primary`, `primary-container`, `surface`) in the mode in use; the theme
/// in use has a check mark, and deepBlue is labelled "Mặc định". A free
/// theme applies at once and is saved to the user's settings. While
/// [colorThemesUnlockedProvider] is false, a paid theme
/// is locked ("Premium · sắp có"): a tap opens a sheet that explains it,
/// with no buy button, and changes nothing.
class ColorThemeScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: AppDestination.settings,
    title: AppLocalizations.of(context).colorThemeTitle,
    body: (context, padding) => _ColorThemeGrid(padding: padding),
  );
}

class _ColorThemeGrid extends ConsumerWidget {
  const new({required this.padding});

  final EdgeInsets padding;

  /// Space between tiles.
  static const double _gap = AppSpacing.spaceSm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inUse = ref.watch(appColorThemeProvider);
    final stored = ref.watch(
      currentUserSettingsProvider.select((s) => s.themeScheme),
    );
    final paidUnlocked = ref.watch(colorThemesUnlockedProvider);
    // Watched so the controller lives as long as the screen is open.
    ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final brightness = Theme.of(context).brightness;
    return SingleChildScrollView(
      padding: padding.add(const EdgeInsets.symmetric(vertical: _gap)),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 480 ? 3 : 2;
              final width =
                  (constraints.maxWidth - _gap * (columns - 1)) / columns;
              return Wrap(
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  for (final theme in colorThemes)
                    SizedBox(
                      width: width,
                      child: _ColorThemeTile(
                        theme: theme,
                        brightness: brightness,
                        selected: theme.scheme == inUse,
                        locked: theme.paid && !paidUnlocked,
                        onSelect: () {
                          // A stored name that cannot be used shows as
                          // deepBlue; tapping it still saves deepBlue.
                          if (theme.scheme == inUse &&
                              (stored == null || stored == theme.name)) {
                            return;
                          }
                          unawaited(
                            showSaveFailure(
                              context,
                              controller.setThemeScheme(theme.name),
                            ),
                          );
                        },
                        onLocked: () =>
                            unawaited(showPremiumThemeSheet(context)),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ColorThemeTile extends StatelessWidget {
  const new({
    required this.theme,
    required this.brightness,
    required this.selected,
    required this.locked,
    required this.onSelect,
    required this.onLocked,
  });

  final ColorTheme theme;
  final Brightness brightness;
  final bool selected;
  final bool locked;
  final VoidCallback onSelect;
  final VoidCallback onLocked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final swatches = colorSchemeFor(theme.scheme, brightness);
    final name = colorThemeNameOf(l10n, theme);
    final note = locked
        ? l10n.colorThemePremiumLabel
        : theme.scheme == defaultColorScheme
        ? l10n.colorThemeDefaultLabel
        : null;
    const radius = BorderRadius.all(Radius.circular(AppRadius.lg));
    final labelStyle = AppTypography.bodyLg.copyWith(
      color: colors.onSurface,
      fontWeight: selected ? FontWeight.w700 : null,
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        inMutuallyExclusiveGroup: !locked,
        checked: locked ? null : selected,
        child: FocusRing(
          borderRadius: radius,
          child: Material(
            color: colors.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                color: selected ? colors.primary : colors.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: colorThemeTileKey(theme.name),
              onTap: locked ? onLocked : onSelect,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.spaceSm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Row(
                          children: [
                            for (final color in [
                              swatches.primary,
                              swatches.primaryContainer,
                            ])
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: AppSpacing.spaceXs,
                                ),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: colors.outline),
                                  ),
                                  child: const SizedBox.square(dimension: 24),
                                ),
                              ),
                            HeroSwatch(scheme: theme.scheme),
                            const Spacer(),
                            if (selected)
                              Icon(
                                Symbols.check_circle_rounded,
                                fill: 1,
                                color: colors.primary,
                              )
                            else if (locked)
                              Icon(
                                Symbols.lock_rounded,
                                color: colors.onSurfaceVariant,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.spaceXs),
                      Text(name, style: labelStyle),
                      if (note != null)
                        Text(
                          note,
                          style: AppTypography.bodySm.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the sheet that says paid colour themes are coming soon (no buy
/// button, nothing changes).
Future<void> showPremiumThemeSheet(BuildContext context) =>
    showAppModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: pickerSheetConstraintsOf(context),
      builder: (_) => const PremiumThemeSheet(),
    );

/// "Premium · sắp có" (`premium-theme-sheet`): what a locked theme is.
class PremiumThemeSheet extends StatelessWidget {
  /// Creates the sheet.
  const new({super.key = const ValueKey('premium-theme-sheet')});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PickerSheetFrame(
      title: l10n.colorThemePremiumSheetTitle,
      child: Text(
        l10n.colorThemePremiumSheetBody,
        style: AppTypography.bodyMd.copyWith(
          color: context.appColors.onSurfaceVariant,
        ),
      ),
    );
  }
}
