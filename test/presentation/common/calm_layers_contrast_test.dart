import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/contrast.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The text pairs of the shared Calm Layers components of Story 19.2
/// (UX-DR490, UX-DR491, UX-DR488), measured in every colour theme, light and
/// dark.
void main() {
  for (final theme in colorThemes) {
    final light = AppColors.light.withColorScheme(
      colorSchemeFor(theme.scheme, Brightness.light),
    );
    final dark = AppColors.dark.withColorScheme(
      colorSchemeFor(theme.scheme, Brightness.dark),
    );

    group(theme.name, () {
      test('segmented-control: the selected label on the thumb', () {
        expect(
          contrastRatio(light.onSurface, light.surfaceContainerLowest),
          greaterThanOrEqualTo(5.5),
        );
        expect(
          contrastRatio(dark.onSurface, dark.surfaceContainerHighest),
          greaterThanOrEqualTo(5.5),
        );
        // S11: the selected label in the kind colour, on the thumb.
        expect(
          contrastRatio(light.expenseText, light.surfaceContainerLowest),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrastRatio(light.incomeText, light.surfaceContainerLowest),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrastRatio(dark.expenseText, dark.surfaceContainerHighest),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrastRatio(dark.incomeText, dark.surfaceContainerHighest),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('segmented-control: the other labels on the track', () {
        expect(
          contrastRatio(light.onSurfaceVariant, light.surfaceContainerHigh),
          greaterThanOrEqualTo(5.5),
        );
        expect(
          contrastRatio(dark.onSurfaceVariant, dark.surfaceContainerLow),
          greaterThanOrEqualTo(5.5),
        );
      });

      test('button-tonal: the label on the tonal fill', () {
        final fill = Color.alphaBlend(
          light.primary.withValues(alpha: ButtonTonalTokens.backgroundOpacity),
          light.surfaceContainerLowest,
        );
        expect(contrastRatio(light.primary, fill), greaterThanOrEqualTo(5.5));
        expect(
          contrastRatio(dark.onPrimaryContainer, dark.primaryContainer),
          greaterThanOrEqualTo(5.5),
        );
      });

      test('button-danger-tonal: the label on the fill', () {
        expect(
          contrastRatio(light.onDangerTonal, light.dangerTonal),
          greaterThanOrEqualTo(5.5),
        );
        expect(
          contrastRatio(dark.onDangerTonal, dark.dangerTonal),
          greaterThanOrEqualTo(5.5),
        );
      });

      test('hero-card: white text, eyebrow and chips on the gradient', () {
        const white = heroForeground;
        final base = light.onPrimaryFixedVariant;
        // The hero is the same in both modes: the light base.
        final start = Color.lerp(base, heroMixWhite, heroStartWhiteShare)!;
        // White text is measured on the start and the mid stop; the eyebrow
        // and the chips sit lower, on the mid stop (DESIGN `hero-card`).
        for (final stop in [start, base]) {
          expect(contrastRatio(white, stop), greaterThanOrEqualTo(5.5));
        }
        final eyebrow = Color.alphaBlend(
          white.withValues(alpha: HeroCardTokens.eyebrowOpacity),
          base,
        );
        expect(contrastRatio(eyebrow, base), greaterThanOrEqualTo(5.5));
        final chip = Color.alphaBlend(
          white.withValues(alpha: HeroCardTokens.chipOpacity),
          base,
        );
        expect(contrastRatio(white, chip), greaterThanOrEqualTo(5.5));
      });

      test('settings-row: the value and the note on the card', () {
        for (final colors in [light, dark]) {
          expect(
            contrastRatio(
              colors.onSurfaceVariant,
              colors.surfaceContainerLowest,
            ),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrastRatio(colors.onSurfaceMuted, colors.surfaceContainerLowest),
            greaterThanOrEqualTo(4.5),
          );
        }
      });

      test('grouped-list: the title and the note on the screen', () {
        expect(
          contrastRatio(light.groupTitle, light.surface),
          greaterThanOrEqualTo(5.5),
        );
        expect(
          contrastRatio(dark.groupTitle, dark.surface),
          greaterThanOrEqualTo(5.5),
        );
        expect(
          contrastRatio(light.onSurfaceMuted, light.surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrastRatio(dark.onSurfaceMuted, dark.surface),
          greaterThanOrEqualTo(4.5),
        );
      });
    });
  }
}
