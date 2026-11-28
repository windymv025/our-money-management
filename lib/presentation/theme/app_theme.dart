import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_elevation.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Reads the DESIGN tokens of the current [Theme].
extension AppThemeContext on BuildContext {
  /// The DESIGN colours of the current brightness.
  AppColors get appColors {
    final theme = Theme.of(this);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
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
ThemeData buildAppTheme(Brightness brightness, {TargetPlatform? platform}) {
  final dark = brightness == Brightness.dark;
  final colors = dark ? AppColors.dark : AppColors.light;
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
    iconButtonTheme: IconButtonThemeData(style: _iconButtonStyle()),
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
