import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_elevation.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Minimum height of a text field box (DESIGN `text-field` `minHeight`).
const double textFieldMinHeight = 56;

/// Padding inside a text field box (DESIGN `text-field` `padding`:
/// `space-sm-md` vertical, `space-md` horizontal).
const EdgeInsets textFieldPadding = EdgeInsets.symmetric(
  vertical: AppSpacing.spaceSmMd,
  horizontal: AppSpacing.spaceMd,
);

/// Border width of a text field at rest (DESIGN `text-field`
/// `borderWidth`).
const double textFieldBorderWidth = 1;

/// Border width of a focused text field (DESIGN `text-field`
/// `focusedBorderWidth`).
const double textFieldFocusedBorderWidth = 2;

/// Border width of an unchecked checkbox (DESIGN `checkbox` `borderWidth`).
const double checkboxBorderWidth = 2;

/// Border width of the track of a switch that is off (DESIGN
/// `toggle-switch` `trackOffBorderWidth`).
const double switchTrackOffBorderWidth = 2;

/// Opacity of a disabled control, as DESIGN gives for its other controls
/// (`disabledOpacity`).
const double disabledOpacity = 0.38;

/// Weight of every icon (Material Symbols Rounded, UX-DR28).
const double appIconWeight = 300;

/// Reads the DESIGN tokens of the current [Theme].
extension AppThemeContext on BuildContext {
  /// The DESIGN colours of the current brightness.
  AppColors get appColors {
    final theme = Theme.of(this);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark
            ? AppColors.defaultDark
            : AppColors.defaultLight);
  }

  /// The DESIGN shadows of the current brightness.
  AppElevation get appElevation {
    final theme = Theme.of(this);
    return theme.extension<AppElevation>() ??
        (theme.brightness == Brightness.dark
            ? AppElevation.dark
            : AppElevation.light);
  }
}

/// Builds the OurMoney [ThemeData] for [brightness] from the DESIGN tokens.
///
/// [platform] defaults to the current platform, as in [ThemeData].
/// [colorTheme] is the scheme the brand and surface colours come from
/// ([defaultColorScheme], deepBlue, by default); the meaning tokens do not
/// change with it. [incomeExpensePair] sets the four Income and Expense
/// tokens (the default pair is the DESIGN tokens).
ThemeData buildAppTheme(
  Brightness brightness, {
  TargetPlatform? platform,
  FlexScheme colorTheme = defaultColorScheme,
  IncomeExpensePair? incomeExpensePair,
}) {
  final dark = brightness == Brightness.dark;
  final pair = incomeExpensePair ?? defaultIncomeExpensePair;
  final colors = (dark ? AppColors.dark : AppColors.light)
      .withColorScheme(colorSchemeFor(colorTheme, brightness))
      .withIncomeExpenseTones(dark ? pair.dark : pair.light);
  final elevation = dark ? AppElevation.dark : AppElevation.light;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    platform: platform,
    colorScheme: appColorScheme(brightness, colors),
    fontFamily: appFontFamily,
    textTheme: AppTypography.textTheme,
    extensions: [colors, elevation],
    scaffoldBackgroundColor: colors.surface,
    // Keeps 48dp targets on desktop too, where the framework would default
    // to a compact density and shrink-wrapped targets.
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    pageTransitionsTheme: appPageTransitionsTheme,
    filledButtonTheme: FilledButtonThemeData(style: _filledButtonStyle(colors)),
    textButtonTheme: TextButtonThemeData(style: _textButtonStyle(colors)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: _outlinedButtonStyle(colors),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: _elevatedButtonStyle(colors),
    ),
    // Material Symbols Rounded, weight 300, fill 0 (UX-DR28); a selected
    // nav item passes `fill: 1` itself.
    iconTheme: const IconThemeData(weight: appIconWeight, fill: 0),
    // The framework's own back and close buttons draw from the same set.
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icon(Symbols.arrow_back_rounded),
      closeButtonIconBuilder: (_) => const Icon(Symbols.close_rounded),
    ),
    iconButtonTheme: IconButtonThemeData(style: _iconButtonStyle()),
    inputDecorationTheme: _inputDecorationTheme(colors),
    checkboxTheme: _checkboxTheme(colors),
    switchTheme: _switchTheme(colors),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surfaceContainerLowest,
      modalBackgroundColor: colors.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: colors.scrim.withValues(alpha: scrimOpacity),
      showDragHandle: true,
      dragHandleColor: colors.outline,
      dragHandleSize: const Size(32, 4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
    ),
    dialogTheme: DialogThemeData(
      barrierColor: colors.scrim.withValues(alpha: scrimOpacity),
    ),
  );
}

/// The Material [ColorScheme] for [brightness], assigned slot by slot from
/// [colors].
///
/// Slots with a token of the same name take it; `onSecondary` takes
/// `on-primary` (secondary is only used for Pending, never under text);
/// `surfaceTint` is transparent so Material does not tint raised surfaces
/// (DESIGN separates layers by tone and shadow). Other slots keep the
/// framework default; no OurMoney component uses them.
ColorScheme appColorScheme(Brightness brightness, AppColors colors) {
  return ColorScheme(
    brightness: brightness,
    primary: colors.primary,
    onPrimary: colors.onPrimary,
    primaryContainer: colors.primaryContainer,
    onPrimaryContainer: colors.onPrimaryContainer,
    primaryFixed: colors.primaryFixed,
    onPrimaryFixedVariant: colors.onPrimaryFixedVariant,
    secondary: colors.secondary,
    onSecondary: colors.onPrimary,
    error: colors.error,
    onError: colors.onError,
    errorContainer: colors.errorContainer,
    onErrorContainer: colors.onErrorContainer,
    surface: colors.surface,
    onSurface: colors.onSurface,
    onSurfaceVariant: colors.onSurfaceVariant,
    surfaceContainerLowest: colors.surfaceContainerLowest,
    surfaceContainerLow: colors.surfaceContainerLow,
    surfaceContainer: colors.surfaceContainer,
    surfaceContainerHigh: colors.surfaceContainerHigh,
    surfaceContainerHighest: colors.surfaceContainerHighest,
    outline: colors.outline,
    outlineVariant: colors.outlineVariant,
    inverseSurface: colors.inverseSurface,
    onInverseSurface: colors.inverseOnSurface,
    scrim: colors.scrim,
    shadow: colors.scrim,
    surfaceTint: Colors.transparent,
  );
}

/// A [ButtonStyle.backgroundBuilder] that draws the [FocusRing] around a
/// button with corners of [radius] while it has focus.
ButtonLayerBuilder focusRingLayer(double radius) {
  final borderRadius = BorderRadius.circular(radius);
  return (context, states, child) => FocusRing(
    borderRadius: borderRadius,
    focused: states.contains(WidgetState.focused),
    child: child ?? const SizedBox.shrink(),
  );
}

/// DESIGN `button-primary`.
ButtonStyle _filledButtonStyle(AppColors colors) => FilledButton.styleFrom(
  backgroundColor: colors.primary,
  foregroundColor: colors.onPrimary,
  disabledBackgroundColor: colors.surfaceContainerHigh,
  disabledForegroundColor: colors.onSurfaceVariant,
  textStyle: AppTypography.labelLg,
  minimumSize: const Size.square(AppSpacing.minTouchTarget),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
  ),
  backgroundBuilder: focusRingLayer(AppRadius.lg),
);

/// DESIGN `button-text`.
ButtonStyle _textButtonStyle(AppColors colors) => TextButton.styleFrom(
  foregroundColor: colors.primary,
  textStyle: AppTypography.labelLg,
  minimumSize: const Size.square(AppSpacing.minTouchTarget),
  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceSmMd),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.full)),
  ),
  backgroundBuilder: focusRingLayer(AppRadius.full),
);

/// Outlined buttons: no DESIGN component of their own, so they follow
/// `button-primary` (shape, label, 48 minimum) with an `outline` border.
ButtonStyle _outlinedButtonStyle(AppColors colors) => OutlinedButton.styleFrom(
  foregroundColor: colors.primary,
  side: BorderSide(color: colors.outline),
  textStyle: AppTypography.labelLg,
  minimumSize: const Size.square(AppSpacing.minTouchTarget),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
  ),
  backgroundBuilder: focusRingLayer(AppRadius.lg),
);

/// Elevated buttons: no DESIGN component of their own, so they follow
/// `button-primary` (shape, label, 48 minimum) on a card surface.
ButtonStyle _elevatedButtonStyle(AppColors colors) => ElevatedButton.styleFrom(
  backgroundColor: colors.surfaceContainerLowest,
  foregroundColor: colors.primary,
  textStyle: AppTypography.labelLg,
  minimumSize: const Size.square(AppSpacing.minTouchTarget),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
  ),
  backgroundBuilder: focusRingLayer(AppRadius.lg),
);

/// Icon buttons: round (`rounded.full`), at least 48x48.
ButtonStyle _iconButtonStyle() => IconButton.styleFrom(
  minimumSize: const Size.square(AppSpacing.minTouchTarget),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.full)),
  ),
).copyWith(backgroundBuilder: focusRingLayer(AppRadius.full));

/// DESIGN `text-field` and `field-error`: no fill, a 1px `outline-field`
/// border (2px `primary` when focused, `error` on error), `rounded.md`
/// corners. An empty, unfocused field shows its label inside in `body-lg`;
/// focused or filled, the label floats onto the top border in `label-md`
/// (`primary` when focused). The hint shows only while the label floats.
/// Helper and error text are `body-sm`.
///
/// The `field-error` icon is added by the field itself (`FieldError`), so
/// an error is never shown by colour alone.
InputDecorationThemeData _inputDecorationTheme(AppColors colors) {
  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
    borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
    borderSide: BorderSide(color: color, width: width),
  );
  final restingStyle = AppTypography.bodyLg.copyWith(
    color: colors.onSurfaceVariant,
  );
  Color labelColor(Set<WidgetState> states, {required bool floating}) {
    if (states.contains(WidgetState.disabled)) {
      return colors.onSurfaceVariant.withValues(alpha: disabledOpacity);
    }
    if (states.contains(WidgetState.error)) return colors.error;
    if (floating && states.contains(WidgetState.focused)) return colors.primary;
    return colors.onSurfaceVariant;
  }

  final restingLabelStyle = WidgetStateTextStyle.resolveWith(
    (states) => AppTypography.bodyLg.copyWith(
      color: labelColor(states, floating: false),
    ),
  );
  final floatingStyle = WidgetStateTextStyle.resolveWith(
    (states) => AppTypography.labelMd.copyWith(
      color: labelColor(states, floating: true),
    ),
  );
  return InputDecorationThemeData(
    contentPadding: textFieldPadding,
    constraints: const BoxConstraints(minHeight: textFieldMinHeight),
    labelStyle: restingLabelStyle,
    floatingLabelStyle: floatingStyle,
    hintStyle: restingStyle,
    helperStyle: AppTypography.bodySm.copyWith(color: colors.onSurfaceVariant),
    helperMaxLines: 3,
    errorStyle: AppTypography.bodySm.copyWith(color: colors.error),
    errorMaxLines: 3,
    border: border(colors.outlineField, textFieldBorderWidth),
    enabledBorder: border(colors.outlineField, textFieldBorderWidth),
    focusedBorder: border(colors.primary, textFieldFocusedBorderWidth),
    errorBorder: border(colors.error, textFieldBorderWidth),
    focusedErrorBorder: border(colors.error, textFieldFocusedBorderWidth),
    disabledBorder: border(
      colors.outlineField.withValues(alpha: disabledOpacity),
      textFieldBorderWidth,
    ),
  );
}

/// DESIGN `checkbox`: an 18px box with `rounded.sm` corners and a 2px
/// `on-surface-variant` border; checked, a `primary` fill with an
/// `on-primary` check.
CheckboxThemeData _checkboxTheme(AppColors colors) {
  final disabled = colors.onSurface.withValues(alpha: disabledOpacity);
  return CheckboxThemeData(
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadius.sm)),
    ),
    fillColor: WidgetStateProperty.resolveWith((states) {
      if (!states.contains(WidgetState.selected)) return Colors.transparent;
      return states.contains(WidgetState.disabled) ? disabled : colors.primary;
    }),
    checkColor: WidgetStatePropertyAll(colors.onPrimary),
    side: WidgetStateBorderSide.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return const BorderSide(width: 0, color: Colors.transparent);
      }
      return BorderSide(
        color: states.contains(WidgetState.disabled)
            ? disabled
            : colors.onSurfaceVariant,
        width: checkboxBorderWidth,
      );
    }),
  );
}

/// DESIGN `toggle-switch`: on, a `primary` track with an `on-primary` thumb
/// holding a `primary` check; off, a `surface-container-highest` track with a
/// 2px `outline` border and an `outline` thumb. Disabled, the same colours at
/// [disabledOpacity]. The 52x32 size is the Material 3 default.
SwitchThemeData _switchTheme(AppColors colors) {
  Color faded(Color color, Set<WidgetState> states) =>
      states.contains(WidgetState.disabled)
      ? color.withValues(alpha: disabledOpacity)
      : color;
  return SwitchThemeData(
    trackColor: WidgetStateProperty.resolveWith(
      (states) => faded(
        states.contains(WidgetState.selected)
            ? colors.primary
            : colors.surfaceContainerHighest,
        states,
      ),
    ),
    thumbColor: WidgetStateProperty.resolveWith(
      (states) => faded(
        states.contains(WidgetState.selected)
            ? colors.onPrimary
            : colors.outline,
        states,
      ),
    ),
    trackOutlineColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? Colors.transparent
          : faded(colors.outline, states),
    ),
    trackOutlineWidth: const WidgetStatePropertyAll(switchTrackOffBorderWidth),
    thumbIcon: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? Icon(Symbols.check_rounded, color: faded(colors.primary, states))
          : null,
    ),
  );
}
