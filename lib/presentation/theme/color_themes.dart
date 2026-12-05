import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:material_ui/material_ui.dart';

/// One colour theme the user can choose (FR-25, DESIGN "Chủ đề màu").
@immutable
class ColorTheme {
  /// Creates a colour theme.
  const new(this.scheme, {this.paid = false});

  /// The `flex_color_scheme` scheme the colours come from.
  final FlexScheme scheme;

  /// Whether the theme needs the paid plan (locked until P3).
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
/// theme (DESIGN "Chủ đề màu"); see the Design Notes of Story 1.11 for how
/// they were chosen from the contrast measurements.
///
/// - `levelSurfacesLowScaffold` with blend 4 keeps the surfaces close to
///   neutral (a little of the theme colour).
/// - `blendOnLevel` 0: text on a colour stays black or white.
/// - Key colours on: the tonal palette makes the dark `on-primary` and
///   `primary` pairs reach 4.5:1, which the plain scheme colours of
///   deepBlue and bigStone do not.
const FlexSurfaceMode _surfaceMode = FlexSurfaceMode.levelSurfacesLowScaffold;
const int _blendLevel = 4;
const FlexSubThemesData _subThemes = FlexSubThemesData(blendOnLevel: 0);
const FlexKeyColors _keyColors = FlexKeyColors();

final Map<(FlexScheme, Brightness), ColorScheme> _cache = {};

/// The Material [ColorScheme] of [scheme] for [brightness], made with the
/// shared parameters.
ColorScheme colorSchemeFor(FlexScheme scheme, Brightness brightness) =>
    _cache.putIfAbsent((scheme, brightness), () {
      return (brightness == Brightness.dark
              ? FlexColorScheme.dark(
                  scheme: scheme,
                  surfaceMode: _surfaceMode,
                  blendLevel: _blendLevel,
                  subThemesData: _subThemes,
                  keyColors: _keyColors,
                )
              : FlexColorScheme.light(
                  scheme: scheme,
                  surfaceMode: _surfaceMode,
                  blendLevel: _blendLevel,
                  subThemesData: _subThemes,
                  keyColors: _keyColors,
                ))
          .toScheme;
    });
