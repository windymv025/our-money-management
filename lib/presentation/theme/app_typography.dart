import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Converts a DESIGN typography token to a [TextStyle] in [appFontFamily].
///
/// `lineHeight` becomes `height = lineHeight / fontSize` and the letter
/// spacing in em becomes logical pixels. The leading is
/// [TextLeadingDistribution.even], as CSS `line-height` in the DESIGN
/// mockups and Material's text geometry: without it, text inheriting the
/// theme's `DefaultTextStyle` and text styled directly (such as button
/// labels) would sit at different heights in the same line box.
/// [tabularFigures] adds [FontFeature.tabularFigures] for amounts. No colour:
/// it comes from the [Theme].
TextStyle textStyleFromToken(
  TypographyToken token, {
  bool tabularFigures = false,
}) {
  return TextStyle(
    fontFamily: appFontFamily,
    fontSize: token.fontSize,
    fontWeight: token.fontWeight,
    height: token.lineHeight / token.fontSize,
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: token.letterSpacingEm * token.fontSize,
    fontFeatures: tabularFigures ? const [FontFeature.tabularFigures()] : null,
  );
}

/// The [TextStyle] of every DESIGN typography token.
abstract final class AppTypography {
  /// Typography tokens that show amounts and so use tabular figures.
  static const Set<String> currencyTokens = {
    'display-lg',
    'display-lg-mobile',
    'currency-display',
    'currency-body',
  };

  /// Every token style, keyed by the DESIGN token name.
  static final Map<String, TextStyle> byToken = Map.unmodifiable({
    for (final MapEntry(:key, :value) in typographyTokens.entries)
      key: textStyleFromToken(
        value,
        tabularFigures: currencyTokens.contains(key),
      ),
  });

  /// `display-lg`, with tabular figures.
  static TextStyle get displayLg => byToken['display-lg']!;

  /// `display-lg-mobile`, with tabular figures.
  static TextStyle get displayLgMobile => byToken['display-lg-mobile']!;

  /// `headline-lg`.
  static TextStyle get headlineLg => byToken['headline-lg']!;

  /// `headline-md`.
  static TextStyle get headlineMd => byToken['headline-md']!;

  /// `headline-sm`.
  static TextStyle get headlineSm => byToken['headline-sm']!;

  /// `body-lg`.
  static TextStyle get bodyLg => byToken['body-lg']!;

  /// `body-md`.
  static TextStyle get bodyMd => byToken['body-md']!;

  /// `body-sm`.
  static TextStyle get bodySm => byToken['body-sm']!;

  /// `label-lg`.
  static TextStyle get labelLg => byToken['label-lg']!;

  /// `label-md`.
  static TextStyle get labelMd => byToken['label-md']!;

  /// `label-sm`: pills and row tags only.
  static TextStyle get labelSm => byToken['label-sm']!;

  /// `group-title`: title of a grouped list outside the card.
  static TextStyle get groupTitle => byToken['group-title']!;

  /// `currency-display`, with tabular figures.
  static TextStyle get currencyDisplay => byToken['currency-display']!;

  /// `currency-body`, with tabular figures.
  static TextStyle get currencyBody => byToken['currency-body']!;

  /// The Material 3 [TextTheme] mapped from the tokens.
  ///
  /// `titleLarge` is `headline-sm` (top bar title in DESIGN); the currency
  /// tokens have no slot and are read from [AppTypography] directly.
  static TextTheme get textTheme => TextTheme(
    displayLarge: displayLg,
    displayMedium: displayLgMobile,
    headlineLarge: headlineLg,
    headlineMedium: headlineMd,
    headlineSmall: headlineSm,
    titleLarge: headlineSm,
    titleMedium: labelLg,
    titleSmall: labelMd,
    bodyLarge: bodyLg,
    bodyMedium: bodyMd,
    bodySmall: bodySm,
    labelLarge: labelLg,
    labelMedium: labelMd,
    labelSmall: labelSm,
  );
}
