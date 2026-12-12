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
/// `space-sm` vertical, `space-sm-md` horizontal).
const EdgeInsets textFieldPadding = EdgeInsets.symmetric(
  vertical: AppSpacing.spaceSm,
  horizontal: AppSpacing.spaceSmMd,
);

/// Border width of a text field in error: a field has no border at rest
/// (Calm Layers), an error draws a 1.5px `error` one (DESIGN `text-field`
/// `errorBorderWidth`).
const double textFieldErrorBorderWidth = 1.5;

/// Border width of a focused text field (DESIGN `text-field`
/// `focusedBorderWidth`, Calm Layers).
const double textFieldFocusedBorderWidth = 1.5;

/// Border width of an unchecked checkbox (DESIGN `checkbox` `borderWidth`).
const double checkboxBorderWidth = 2;

/// Border width of the track of a switch that is off (DESIGN
/// `toggle-switch` `trackOffBorderWidth`).
const double switchTrackOffBorderWidth = 2;

/// Opacity of a disabled control, as DESIGN gives for its other controls
/// (`disabledOpacity`).
const double disabledOpacity = 0.38;

/// Opacity of a disabled primary button, fill and label (DESIGN
/// `button-primary` `disabledOpacity`).
const double primaryButtonDisabledOpacity = 0.40;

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
    cardTheme: _cardTheme(colors, elevation),
    // Keeps 48dp targets on desktop too, where the framework would default
    // to a compact density and shrink-wrapped targets.
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    pageTransitionsTheme: appPageTransitionsTheme,
    filledButtonTheme: FilledButtonThemeData(
      style: _filledButtonStyle(colors, elevation),
    ),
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
      backgroundColor: colors.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      barrierColor: colors.scrim.withValues(alpha: scrimOpacity),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.xl)),
      ),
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

/// DESIGN `card` (Calm Layers): a white card (`surface-container-lowest`)
/// with a 1px `outline-variant` border, `rounded.lg` corners and the
/// `level-1` shadow; in dark mode no shadow, the card is lighter than the
/// screen. A Material card has one elevation and no layered shadow, so the
/// first layer colour of `level-1` is the shadow colour at elevation 1.
CardThemeData _cardTheme(AppColors colors, AppElevation elevation) {
  final shadows = elevation.level1;
  return CardThemeData(
    color: colors.surfaceContainerLowest,
    surfaceTintColor: Colors.transparent,
    shadowColor: shadows.isEmpty ? Colors.transparent : shadows.first.color,
    elevation: shadows.isEmpty ? 0 : 1,
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
      side: BorderSide(color: colors.outlineVariant),
    ),
  );
}

/// DESIGN `button-primary`: the filled theme `primary`, `rounded.md`, the
/// `level-2` shadow. Disabled it stays a filled button at 40% opacity (never
/// a grey box that reads as an empty field) and loses its shadow.
ButtonStyle _filledButtonStyle(AppColors colors, AppElevation elevation) {
  final shadows = elevation.level2;
  return FilledButton.styleFrom(
    backgroundColor: colors.primary,
    foregroundColor: colors.onPrimary,
    disabledBackgroundColor: colors.primary.withValues(
      alpha: primaryButtonDisabledOpacity,
    ),
    disabledForegroundColor: colors.onPrimary.withValues(
      alpha: primaryButtonDisabledOpacity,
    ),
    shadowColor: shadows.isEmpty ? Colors.transparent : shadows.first.color,
    elevation: shadows.isEmpty ? 0 : 2,
    textStyle: AppTypography.labelLg,
    minimumSize: const Size.square(AppSpacing.minTouchTarget),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
    ),
    backgroundBuilder: focusRingLayer(AppRadius.md),
  );
}

/// DESIGN `button-text`.
ButtonStyle _textButtonStyle(AppColors colors) => TextButton.styleFrom(
  foregroundColor: colors.primary,
  textStyle: AppTypography.labelLg,
  minimumSize: const Size.square(AppSpacing.minTouchTarget),
  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceSmMd),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
  ),
  backgroundBuilder: focusRingLayer(AppRadius.md),
);

/// Outlined buttons are no longer a DESIGN component (Calm Layers replaces
/// them with `button-tonal`, Story 19.2). Until every use is replaced they
/// keep a plain shape, label and 48 minimum, with an `outline` border.
ButtonStyle _outlinedButtonStyle(AppColors colors) => OutlinedButton.styleFrom(
  foregroundColor: colors.primary,
  side: BorderSide(color: colors.outline),
  textStyle: AppTypography.labelLg,
  minimumSize: const Size.square(AppSpacing.minTouchTarget),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
  ),
  backgroundBuilder: focusRingLayer(AppRadius.md),
);

/// Elevated buttons: no DESIGN component of their own, so they follow
/// `button-primary` (shape, label, 48 minimum) on a card surface.
ButtonStyle _elevatedButtonStyle(AppColors colors) => ElevatedButton.styleFrom(
  backgroundColor: colors.surfaceContainerLowest,
  foregroundColor: colors.primary,
  textStyle: AppTypography.labelLg,
  minimumSize: const Size.square(AppSpacing.minTouchTarget),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
  ),
  backgroundBuilder: focusRingLayer(AppRadius.md),
);

/// Icon buttons: round (`rounded.full`), at least 48x48.
ButtonStyle _iconButtonStyle() => IconButton.styleFrom(
  minimumSize: const Size.square(AppSpacing.minTouchTarget),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.full)),
  ),
).copyWith(backgroundBuilder: focusRingLayer(AppRadius.full));

/// DESIGN `text-field` and `field-error` (Calm Layers): a recessed field,
/// filled `surface-container-low`, no border at rest, `rounded.md` corners.
/// Focused, the fill turns white (`surface-container-lowest`) and a 1.5px
/// `primary` border appears; on error a 1px `error` border. An empty,
/// unfocused field shows its label inside in `body-lg`; focused or filled,
/// the label floats in `body-sm` (`primary` when focused). Labels, hints
/// and helper text are `on-surface-muted`. The hint shows only while the
/// label floats.
///
/// The `field-error` icon is added by the field itself (`FieldError`), so
/// an error is never shown by colour alone.
InputDecorationThemeData _inputDecorationTheme(AppColors colors) {
  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
    borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
    borderSide: BorderSide(color: color, width: width),
  );
  const noBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
    borderSide: BorderSide.none,
  );
  final restingStyle = AppTypography.bodyLg.copyWith(
    color: colors.onSurfaceMuted,
  );
  Color labelColor(Set<WidgetState> states, {required bool floating}) {
    if (states.contains(WidgetState.disabled)) {
      return colors.onSurfaceMuted.withValues(alpha: disabledOpacity);
    }
    if (states.contains(WidgetState.error)) return colors.error;
    if (floating && states.contains(WidgetState.focused)) return colors.primary;
    return colors.onSurfaceMuted;
  }

  final restingLabelStyle = WidgetStateTextStyle.resolveWith(
    (states) => AppTypography.bodyLg.copyWith(
      color: labelColor(states, floating: false),
    ),
  );
  final floatingStyle = WidgetStateTextStyle.resolveWith(
    (states) => AppTypography.bodySm.copyWith(
      color: labelColor(states, floating: true),
    ),
  );
  return InputDecorationThemeData(
    filled: true,
    fillColor: WidgetStateColor.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return colors.surfaceContainerLow.withValues(alpha: disabledOpacity);
      }
      return states.contains(WidgetState.focused)
          ? colors.surfaceContainerLowest
          : colors.surfaceContainerLow;
    }),
    contentPadding: textFieldPadding,
    constraints: const BoxConstraints(minHeight: textFieldMinHeight),
    labelStyle: restingLabelStyle,
    floatingLabelStyle: floatingStyle,
    hintStyle: restingStyle,
    helperStyle: AppTypography.bodySm.copyWith(color: colors.onSurfaceMuted),
    helperMaxLines: 3,
    errorStyle: AppTypography.bodySm.copyWith(color: colors.error),
    errorMaxLines: 3,
    border: noBorder,
    enabledBorder: noBorder,
    focusedBorder: border(colors.primary, textFieldFocusedBorderWidth),
    errorBorder: border(colors.error, textFieldErrorBorderWidth),
    focusedErrorBorder: border(colors.error, textFieldFocusedBorderWidth),
    disabledBorder: noBorder,
  );
}

/// DESIGN `checkbox`: an 18px box with `rounded.sm` corners and a 2px
/// `outline-field` border; checked, a `primary` fill with an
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
            : colors.outlineField,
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
