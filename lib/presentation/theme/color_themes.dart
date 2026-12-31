import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/contrast.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// One colour theme the user can choose (FR-25, DESIGN "Chủ đề màu").
@immutable
class ColorTheme {
  /// Creates a colour theme.
  const new(this.scheme, {this.paid = false});

  /// The `flex_color_scheme` scheme the colours come from.
  final FlexScheme scheme;

  /// Whether the theme needs the paid plan once themes are sold; for now
  /// every theme is free (`allColorThemesFreeProvider`).
  final bool paid;

  /// The name stored in `users/{uid}.theme_scheme`.
  String get name => scheme.name;
}

/// The theme the app shows when none was chosen, when the stored name is not
/// known, and when a paid theme is stored without the right to use it.
const FlexScheme defaultColorScheme = FlexScheme.deepBlue;

/// The themes the user can choose, free ones first, in the order shown.
///
/// A scheme is listed only when every required pair of DESIGN "Độ tương
/// phản" passes in it, light and dark (`contrast_test.dart` checks each
/// one); a scheme that fails is not offered.
const List<ColorTheme> colorThemes = [
  ColorTheme(FlexScheme.deepBlue),
  ColorTheme(FlexScheme.bigStone),
  ColorTheme(FlexScheme.money),
  ColorTheme(FlexScheme.indigoM3),
  ColorTheme(FlexScheme.sakura),
  ColorTheme(FlexScheme.mandyRed, paid: true),
  ColorTheme(FlexScheme.jungle, paid: true),
  ColorTheme(FlexScheme.gold, paid: true),
  ColorTheme(FlexScheme.deepPurple, paid: true),
  ColorTheme(FlexScheme.outerSpace, paid: true),
  ColorTheme(FlexScheme.barossa, paid: true),
  ColorTheme(FlexScheme.red, paid: true),
  ColorTheme(FlexScheme.deepOrangeM3, paid: true),
  ColorTheme(FlexScheme.orangeM3, paid: true),
  ColorTheme(FlexScheme.mango, paid: true),
  ColorTheme(FlexScheme.limeM3, paid: true),
  ColorTheme(FlexScheme.green, paid: true),
  ColorTheme(FlexScheme.tealM3, paid: true),
  ColorTheme(FlexScheme.cyanM3, paid: true),
  ColorTheme(FlexScheme.blueWhale, paid: true),
  ColorTheme(FlexScheme.blue, paid: true),
  ColorTheme(FlexScheme.shadViolet, paid: true),
  ColorTheme(FlexScheme.purpleM3, paid: true),
  ColorTheme(FlexScheme.shadRose, paid: true),
  ColorTheme(FlexScheme.redWine, paid: true),
  ColorTheme(FlexScheme.espresso, paid: true),
  ColorTheme(FlexScheme.greyLaw, paid: true),
  ColorTheme(FlexScheme.greys, paid: true),
  ColorTheme(FlexScheme.sanJuanBlue, paid: true),
];

/// The theme named [name] in [colorThemes], or `null` when there is none.
ColorTheme? colorThemeNamed(String? name) {
  for (final theme in colorThemes) {
    if (theme.name == name) return theme;
  }
  return null;
}

/// The scheme to build the app theme from.
///
/// [stored] is `theme_scheme` as saved. An unknown name, or a paid theme
/// while [paidUnlocked] is false, gives [defaultColorScheme]; the stored
/// value itself is never changed.
FlexScheme resolveColorTheme(String? stored, {required bool paidUnlocked}) {
  final theme = colorThemeNamed(stored);
  if (theme == null || (theme.paid && !paidUnlocked)) {
    return defaultColorScheme;
  }
  return theme.scheme;
}

/// The one place for the `flex_color_scheme` parameters shared by every
/// theme (DESIGN "Chủ đề màu", Calm Layers); see the Design Notes of Story 1.11
/// and Story 19.1.
///
/// - `blendLevel` stays at its default 0: the library adds no theme colour
///   to any surface. Every surface, text and outline role is then
///   overwritten with the fixed DESIGN token (see [colorSchemeFor]), so a
///   theme changes the accent roles only.
/// - `blendOnLevel` 0: text on a colour stays black or white.
/// - Key colours on: the tonal palette makes the dark `on-primary` and
///   `primary` pairs reach 4.5:1, which the plain scheme colours of
///   deepBlue and bigStone do not.
/// - `keepPrimary` in light mode when the theme seed reaches
///   [_minPrimaryOnCard] on a white card (DESIGN O-13: deepBlue keeps
///   its seed); otherwise the tone 40 of the key colours is used.
const FlexSubThemesData _subThemes = FlexSubThemesData(blendOnLevel: 0);

/// High enough for `primary` on its own tonal fill (5.5:1) too.
const double _minPrimaryOnCard = 6.42;

final Map<(FlexScheme, Brightness), ColorScheme> _cache = {};

/// The Material [ColorScheme] of [scheme] for [brightness]: accent roles from
/// `flex_color_scheme`, every surface, text and outline role from the DESIGN
/// tokens (the same for every theme).
ColorScheme colorSchemeFor(FlexScheme scheme, Brightness brightness) =>
    _cache.putIfAbsent((scheme, brightness), () {
      final dark = brightness == Brightness.dark;
      final seed = scheme.data.light.primary;
      final keepPrimary =
          !dark &&
          contrastRatio(seed, lightColorTokens['surface-container-lowest']!) >=
              _minPrimaryOnCard;
      final keyColors = FlexKeyColors(keepPrimary: keepPrimary);
      final accent =
          (dark
                  ? FlexColorScheme.dark(
                      scheme: scheme,
                      subThemesData: _subThemes,
                      keyColors: keyColors,
                    )
                  : FlexColorScheme.light(
                      scheme: scheme,
                      subThemesData: _subThemes,
                      keyColors: keyColors,
                    ))
              .toScheme;
      Color token(String key) => dark
          ? darkColorTokens['$key$darkTokenSuffix']!
          : lightColorTokens[key]!;
      return accent.copyWith(
        surface: token('surface'),
        surfaceContainerLowest: token('surface-container-lowest'),
        surfaceContainerLow: token('surface-container-low'),
        surfaceContainer: token('surface-container'),
        surfaceContainerHigh: token('surface-container-high'),
        surfaceContainerHighest: token('surface-container-highest'),
        onSurface: token('on-surface'),
        onSurfaceVariant: token('on-surface-variant'),
        outline: token('outline'),
        outlineVariant: token('outline-variant'),
        inverseSurface: token('inverse-surface'),
        onInverseSurface: token('inverse-on-surface'),
      );
    });
