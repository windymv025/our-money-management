import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The DESIGN colours of the current brightness, read through the base token
/// name (`context.appColors.primary`).
///
/// [light] holds the light tokens and [dark] the `-dark` tokens under the same
/// keys, so a component never picks a mode itself: the [Theme] does.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  /// Builds the colours from [tokens], whose keys are the base token names
  /// followed by [suffix] (`''` for light, `-dark` for dark).
  factory fromTokens(Map<String, Color> tokens, {String suffix = ''}) {
    assert(
      tokens.keys.every((key) => key.endsWith(suffix)),
      'every token key must end with "$suffix"',
    );
    return AppColors._(
      Map.unmodifiable(<String, Color>{
        for (final MapEntry(:key, :value) in tokens.entries)
          key.substring(0, key.length - suffix.length): value,
      }),
    );
  }

  const new _(this._colors);

  /// The light-mode colours.
  static final AppColors light = AppColors.fromTokens(lightColorTokens);

  /// The dark-mode colours (the `-dark` tokens).
  static final AppColors dark = AppColors.fromTokens(
    darkColorTokens,
    suffix: darkTokenSuffix,
  );

  /// [light] with the accent colours of the default colour theme
  /// ([defaultColorScheme], deepBlue): what the app shows before the user
  /// chooses a theme.
  static final AppColors defaultLight = light.withColorScheme(
    colorSchemeFor(defaultColorScheme, Brightness.light),
  );

  /// [dark] with the accent colours of the default colour theme.
  static final AppColors defaultDark = dark.withColorScheme(
    colorSchemeFor(defaultColorScheme, Brightness.dark),
  );

  final Map<String, Color> _colors;

  /// These colours with the six accent tokens taken from [scheme], the
  /// [ColorScheme] of the chosen colour theme (Story 1.11, Calm Layers). Only
  /// `primary`, `on-primary`, `primary-container`, `on-primary-container`,
  /// `primary-fixed` and `on-primary-fixed-variant` change with the theme;
  /// every surface, text and outline token, the meaning tokens (Income,
  /// Expense, Transfer, Pending, error, charts, scrim), `secondary`,
  /// `on-surface-muted`, `group-title`, `danger-tonal`, `on-danger-tonal`
  /// and `hero-accent` stay the fixed DESIGN tokens.
  AppColors withColorScheme(ColorScheme scheme) => copyWith(
    colors: {
      'primary': scheme.primary,
      'on-primary': scheme.onPrimary,
      'primary-container': scheme.primaryContainer,
      'on-primary-container': scheme.onPrimaryContainer,
      'primary-fixed': scheme.primaryFixed,
      'on-primary-fixed-variant': scheme.onPrimaryFixedVariant,
    },
  );

  /// These colours with `income`, `income-text`, `expense` and
  /// `expense-text` taken from [tones], the chosen Income and Expense pair
  /// for this mode (Story 13.1).
  AppColors withIncomeExpenseTones(IncomeExpenseTones tones) =>
      copyWith(colors: tones.tokens);

  /// The base token names, in DESIGN order.
  Iterable<String> get keys => _colors.keys;

  /// The colour of the base token [key], for example `income-text`.
  Color operator [](String key) {
    final color = _colors[key];
    if (color == null) throw ArgumentError.value(key, 'key', 'unknown token');
    return color;
  }

  /// `primary`.
  Color get primary => this['primary'];

  /// `on-primary`.
  Color get onPrimary => this['on-primary'];

  /// `primary-container`.
  Color get primaryContainer => this['primary-container'];

  /// `on-primary-container`.
  Color get onPrimaryContainer => this['on-primary-container'];

  /// `primary-fixed`.
  Color get primaryFixed => this['primary-fixed'];

  /// `on-primary-fixed-variant`.
  Color get onPrimaryFixedVariant => this['on-primary-fixed-variant'];

  /// `secondary`: Pending sync and attention only.
  Color get secondary => this['secondary'];

  /// `income`: icons, dots and tints of Income; never amount text.
  Color get income => this['income'];

  /// `expense`: icons, dots and tints of Expense; never amount text.
  Color get expense => this['expense'];

  /// `transfer`: neutral colour of internal transfers.
  Color get transfer => this['transfer'];

  /// `pending`: Pending sync and attention only.
  Color get pending => this['pending'];

  /// `pending-container`.
  Color get pendingContainer => this['pending-container'];

  /// `on-pending-container`.
  Color get onPendingContainer => this['on-pending-container'];

  /// `surface`: screen background.
  Color get surface => this['surface'];

  /// `surface-container-lowest`: cards and rows.
  Color get surfaceContainerLowest => this['surface-container-lowest'];

  /// `surface-container-low`.
  Color get surfaceContainerLow => this['surface-container-low'];

  /// `surface-container`.
  Color get surfaceContainer => this['surface-container'];

  /// `surface-container-high`.
  Color get surfaceContainerHigh => this['surface-container-high'];

  /// `surface-container-highest`.
  Color get surfaceContainerHighest => this['surface-container-highest'];

  /// `on-surface`.
  Color get onSurface => this['on-surface'];

  /// `on-surface-variant`.
  Color get onSurfaceVariant => this['on-surface-variant'];

  /// `on-surface-muted`: meta lines, captions, field labels and placeholders.
  Color get onSurfaceMuted => this['on-surface-muted'];

  /// `group-title`: title of a grouped list, on the screen background.
  Color get groupTitle => this['group-title'];

  /// `danger-tonal`: fill of the danger tonal button.
  Color get dangerTonal => this['danger-tonal'];

  /// `on-danger-tonal`: label of the danger tonal button.
  Color get onDangerTonal => this['on-danger-tonal'];

  /// `hero-accent`: champagne hairline and progress bar of the hero card.
  Color get heroAccent => this['hero-accent'];

  /// `outline`: non-text details only.
  Color get outline => this['outline'];

  /// `outline-variant`: decorative hairlines only.
  Color get outlineVariant => this['outline-variant'];

  /// `outline-field`: the border of a text field, date-time field and
  /// amount input.
  Color get outlineField => this['outline-field'];

  /// `error`.
  Color get error => this['error'];

  /// `on-error`.
  Color get onError => this['on-error'];

  /// `error-container`.
  Color get errorContainer => this['error-container'];

  /// `on-error-container`.
  Color get onErrorContainer => this['on-error-container'];

  /// `income-text`: amount text of Income and refunds.
  Color get incomeText => this['income-text'];

  /// `expense-text`: amount text of Expense and every negative number.
  Color get expenseText => this['expense-text'];

  /// `inverse-surface`.
  Color get inverseSurface => this['inverse-surface'];

  /// `inverse-on-surface`.
  Color get inverseOnSurface => this['inverse-on-surface'];

  /// `scrim`: used at [scrimOpacity] behind dialogs and sheets.
  Color get scrim => this['scrim'];

  /// `chart-1`.
  Color get chart1 => this['chart-1'];

  /// `chart-2`.
  Color get chart2 => this['chart-2'];

  /// `chart-3`.
  Color get chart3 => this['chart-3'];

  /// `chart-4`.
  Color get chart4 => this['chart-4'];

  /// `chart-5`.
  Color get chart5 => this['chart-5'];

  /// `chart-6`.
  Color get chart6 => this['chart-6'];

  /// `chart-7`.
  Color get chart7 => this['chart-7'];

  /// `chart-8`.
  Color get chart8 => this['chart-8'];

  /// `chart-line`.
  Color get chartLine => this['chart-line'];

  /// `note-violet`.
  Color get noteViolet => this['note-violet'];

  /// `note-blue`.
  Color get noteBlue => this['note-blue'];

  /// `note-cyan`.
  Color get noteCyan => this['note-cyan'];

  /// `note-indigo`.
  Color get noteIndigo => this['note-indigo'];

  /// `note-magenta`.
  Color get noteMagenta => this['note-magenta'];

  /// `note-pink`.
  Color get notePink => this['note-pink'];

  @override
  AppColors copyWith({Map<String, Color>? colors}) {
    if (colors == null) return this;
    assert(
      colors.keys.every(_colors.containsKey),
      'copyWith only replaces existing tokens',
    );
    return AppColors._(
      Map.unmodifiable(<String, Color>{..._colors, ...colors}),
    );
  }

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    return AppColors._(
      Map.unmodifiable(<String, Color>{
        for (final MapEntry(:key, :value) in _colors.entries)
          key: Color.lerp(value, other[key], t)!,
      }),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppColors && mapEquals(other._colors, _colors);

  @override
  int get hashCode => Object.hashAllUnordered(
    _colors.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );
}
