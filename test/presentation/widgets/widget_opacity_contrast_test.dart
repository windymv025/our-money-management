import 'dart:ui' show Brightness, Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/contrast.dart';
import 'package:our_money/presentation/widgets/quick_record_widget_sync.dart';

/// [surface] at [percent] opacity over the opaque [backdrop], as the
/// launcher composes the widget background over a wallpaper.
Color _over(Color backdrop, Color surface, int percent) =>
    Color.alphaBlend(surface.withValues(alpha: percent / 100), backdrop);

/// DESIGN contrast: body text 4.5:1; `primary` (the "Còn lại" figure) 3:1.
const double _textRatio = 4.5;
const double _primaryRatio = 3;

void main() {
  group('widget opacity levels', () {
    test('the minimum is a multiple of the step below 100', () {
      expect(widgetMaxOpacityPercent, 100);
      expect(
        (widgetMaxOpacityPercent - widgetMinOpacityPercent) %
            widgetOpacityPercentStep,
        0,
      );
    });

    test('text on the background keeps its ratio on a black or white wallpaper '
        'at every level, in every theme and mode', () {
      for (final theme in colorThemes) {
        for (final brightness in Brightness.values) {
          final palette = widgetPalette(theme.scheme, brightness);
          final surface = Color(palette.surface);
          for (
            var percent = widgetMaxOpacityPercent;
            percent >= widgetMinOpacityPercent;
            percent -= widgetOpacityPercentStep
          ) {
            for (final backdrop in const [
              Color(0xFF000000),
              Color(0xFFFFFFFF),
            ]) {
              final background = _over(backdrop, surface, percent);
              for (final (name, text, ratio) in [
                ('on-surface', Color(palette.onSurface), _textRatio),
                ('primary', Color(palette.primary), _primaryRatio),
              ]) {
                expect(
                  contrastRatio(text, background),
                  greaterThanOrEqualTo(ratio),
                  reason:
                      '${theme.name} ${brightness.name} $name '
                      'at $percent% over $backdrop',
                );
              }
            }
          }
        }
      }
    });

    test('the level just below the minimum fails somewhere, so the minimum '
        'is the largest allowed set', () {
      const below = widgetMinOpacityPercent - widgetOpacityPercentStep;
      var fails = false;
      for (final theme in colorThemes) {
        for (final brightness in Brightness.values) {
          final palette = widgetPalette(theme.scheme, brightness);
          final surface = Color(palette.surface);
          for (final backdrop in const [Color(0xFF000000), Color(0xFFFFFFFF)]) {
            final background = _over(backdrop, surface, below);
            if (contrastRatio(Color(palette.onSurface), background) <
                    _textRatio ||
                contrastRatio(Color(palette.primary), background) <
                    _primaryRatio) {
              fails = true;
            }
          }
        }
      }
      expect(fails, isTrue);
    });
  });
}
