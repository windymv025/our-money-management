import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_elevation.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

String _base(String key) => key.endsWith(darkTokenSuffix)
    ? key.substring(0, key.length - darkTokenSuffix.length)
    : key;

/// Every [AppColors] getter with the token it must return.
final Map<String, Color Function(AppColors)> _colorGetters = {
  'primary': (c) => c.primary,
  'on-primary': (c) => c.onPrimary,
  'primary-container': (c) => c.primaryContainer,
  'on-primary-container': (c) => c.onPrimaryContainer,
  'primary-fixed': (c) => c.primaryFixed,
  'on-primary-fixed-variant': (c) => c.onPrimaryFixedVariant,
  'secondary': (c) => c.secondary,
  'income': (c) => c.income,
  'expense': (c) => c.expense,
  'transfer': (c) => c.transfer,
  'pending': (c) => c.pending,
  'pending-container': (c) => c.pendingContainer,
  'on-pending-container': (c) => c.onPendingContainer,
  'surface': (c) => c.surface,
  'surface-container-lowest': (c) => c.surfaceContainerLowest,
  'surface-container-low': (c) => c.surfaceContainerLow,
  'surface-container': (c) => c.surfaceContainer,
  'surface-container-high': (c) => c.surfaceContainerHigh,
  'surface-container-highest': (c) => c.surfaceContainerHighest,
  'on-surface': (c) => c.onSurface,
  'on-surface-variant': (c) => c.onSurfaceVariant,
  'on-surface-muted': (c) => c.onSurfaceMuted,
  'group-title': (c) => c.groupTitle,
  'outline': (c) => c.outline,
  'outline-variant': (c) => c.outlineVariant,
  'outline-field': (c) => c.outlineField,
  'danger-tonal': (c) => c.dangerTonal,
  'on-danger-tonal': (c) => c.onDangerTonal,
  'hero-accent': (c) => c.heroAccent,
  'error': (c) => c.error,
  'on-error': (c) => c.onError,
  'error-container': (c) => c.errorContainer,
  'on-error-container': (c) => c.onErrorContainer,
  'income-text': (c) => c.incomeText,
  'expense-text': (c) => c.expenseText,
  'inverse-surface': (c) => c.inverseSurface,
  'inverse-on-surface': (c) => c.inverseOnSurface,
  'scrim': (c) => c.scrim,
  'chart-1': (c) => c.chart1,
  'chart-2': (c) => c.chart2,
  'chart-3': (c) => c.chart3,
  'chart-4': (c) => c.chart4,
  'chart-5': (c) => c.chart5,
  'chart-6': (c) => c.chart6,
  'chart-7': (c) => c.chart7,
  'chart-8': (c) => c.chart8,
  'chart-line': (c) => c.chartLine,
  'note-violet': (c) => c.noteViolet,
  'note-blue': (c) => c.noteBlue,
  'note-cyan': (c) => c.noteCyan,
  'note-indigo': (c) => c.noteIndigo,
  'note-magenta': (c) => c.noteMagenta,
  'note-pink': (c) => c.notePink,
};

/// Every [AppElevation] getter with the token it must return.
final Map<String, List<BoxShadow> Function(AppElevation)> _elevationGetters = {
  'level-0': (e) => e.level0,
  'level-1': (e) => e.level1,
  'level-1-row': (e) => e.level1Row,
  'bar-top': (e) => e.barTop,
  'bar-bottom': (e) => e.barBottom,
  'level-2': (e) => e.level2,
  'level-3': (e) => e.level3,
  'level-hero': (e) => e.levelHero,
};

void main() {
  final design = readDesignFrontmatter();
  final colors = design['colors'] as YamlMap;
  final typography = design['typography'] as YamlMap;
  final spacing = design['spacing'] as YamlMap;
  final rounded = design['rounded'] as YamlMap;
  final elevation = design['elevation'] as YamlMap;

  group('tokens match the DESIGN.md frontmatter', () {
    test('colours: 53 light + 53 dark, same values', () {
      final light = {
        for (final MapEntry(:key, :value) in colors.entries)
          if (!(key as String).endsWith(darkTokenSuffix))
            key: parseHexColor(value as String),
      };
      final dark = {
        for (final MapEntry(:key, :value) in colors.entries)
          if ((key as String).endsWith(darkTokenSuffix))
            key: parseHexColor(value as String),
      };

      expect(light, hasLength(53));
      expect(dark, hasLength(53));
      expect(lightColorTokens, light);
      expect(darkColorTokens, dark);
    });

    test('typography: 14 tokens, same size, weight, height and spacing', () {
      expect(typography, hasLength(14));
      expect(typographyTokens.keys, unorderedEquals(typography.keys));
      expect(AppTypography.byToken.keys, unorderedEquals(typography.keys));
      for (final MapEntry(:key, :value) in typography.entries) {
        final spec = value as YamlMap;
        final fontSize = parsePx(spec['fontSize']);
        final lineHeight = parsePx(spec['lineHeight']);
        final weight = int.parse('${spec['fontWeight']}');
        final letterSpacingEm = spec['letterSpacing'] == null
            ? 0.0
            : parseEm(spec['letterSpacing']);
        final token = typographyTokens[key]!;
        final style = AppTypography.byToken[key]!;
        final reason = 'typography.$key';

        expect(spec['fontFamily'], 'Inter', reason: reason);
        expect(appFontFamily, 'Inter');
        expect(token.fontSize, fontSize, reason: reason);
        expect(token.lineHeight, lineHeight, reason: reason);
        expect(token.fontWeight.value, weight, reason: reason);
        expect(token.letterSpacingEm, letterSpacingEm, reason: reason);

        expect(style.fontFamily, appFontFamily, reason: reason);
        expect(style.fontSize, fontSize, reason: reason);
        expect(
          style.fontWeight,
          FontWeight.values[weight ~/ 100 - 1],
          reason: reason,
        );
        expect(style.height! * fontSize, closeTo(lineHeight, 1e-9));
        expect(
          style.letterSpacing,
          closeTo(letterSpacingEm * fontSize, 1e-9),
          reason: reason,
        );
        expect(
          style.fontFeatures,
          (key.toString().startsWith('currency-') ||
                  key.toString().startsWith('display-'))
              ? [const FontFeature.tabularFigures()]
              : isNull,
          reason: reason,
        );
      }
    });

    test('spacing: 13 tokens, same px', () {
      expect(spacing, hasLength(13));
      expect(spacingTokens, {
        for (final MapEntry(:key, :value) in spacing.entries)
          key: parsePx(value),
      });
    });

    test('rounded: 6 tokens, same px', () {
      expect(rounded, hasLength(6));
      expect(radiusTokens, {
        for (final MapEntry(:key, :value) in rounded.entries)
          key: parsePx(value),
      });
    });

    test('elevation: 8 light + 8 dark, same offset, blur and colour', () {
      final light = {
        for (final MapEntry(:key, :value) in elevation.entries)
          if (!(key as String).endsWith(darkTokenSuffix)) key: value as String,
      };
      final dark = {
        for (final MapEntry(:key, :value) in elevation.entries)
          if ((key as String).endsWith(darkTokenSuffix)) key: value as String,
      };
      expect(light, hasLength(8));
      expect(dark, hasLength(8));

      void check(
        Map<String, String> design,
        Map<String, List<BoxShadow>> tokens,
      ) {
        expect(tokens.keys, unorderedEquals(design.keys));
        for (final MapEntry(:key, :value) in design.entries) {
          final expected = parseBoxShadow(value);
          final actual = tokens[key]!;
          expect(actual, hasLength(expected.length), reason: key);
          for (var i = 0; i < expected.length; i++) {
            final css = expected[i];
            expect(actual[i].offset, Offset(css.x, css.y), reason: key);
            expect(actual[i].blurRadius, css.blur, reason: key);
            expect(actual[i].spreadRadius, 0, reason: key);
            expect(actual[i].color, css.color, reason: key);
          }
        }
      }

      check(light, lightElevationTokens);
      check(dark, darkElevationTokens);
    });

    test('focus-ring component values are the ones FocusRing uses', () {
      final ring = (design['components'] as YamlMap)['focus-ring'] as YamlMap;
      expect(ring['innerColor'], '{colors.surface}');
      expect(ring['outerColor'], '{colors.on-surface}');
      expect(parsePx(ring['innerWidth']), 2);
      expect(parsePx(ring['outerWidth']), 2);
      expect(ring['radius'], 'component radius + 4px');
    });
  });

  group('light and dark twins', () {
    test('colour keys are the same once -dark is removed', () {
      expect(
        darkColorTokens.keys.every((key) => key.endsWith(darkTokenSuffix)),
        isTrue,
      );
      expect(darkColorTokens.keys.map(_base).toSet(), lightColorTokens.keys);
    });

    test('elevation keys are the same once -dark is removed', () {
      expect(
        darkElevationTokens.keys.every((key) => key.endsWith(darkTokenSuffix)),
        isTrue,
      );
      expect(
        darkElevationTokens.keys.map(_base).toSet(),
        lightElevationTokens.keys,
      );
    });

    test('AppColors resolves every base key to the token of its mode', () {
      expect(_colorGetters.keys, unorderedEquals(lightColorTokens.keys));
      expect(AppColors.light.keys, orderedEquals(lightColorTokens.keys));
      expect(AppColors.dark.keys, orderedEquals(lightColorTokens.keys));
      for (final MapEntry(:key, value: getter) in _colorGetters.entries) {
        expect(getter(AppColors.light), lightColorTokens[key], reason: key);
        expect(AppColors.light[key], lightColorTokens[key], reason: key);
        expect(
          getter(AppColors.dark),
          darkColorTokens['$key$darkTokenSuffix'],
          reason: key,
        );
        expect(
          AppColors.dark[key],
          darkColorTokens['$key$darkTokenSuffix'],
          reason: key,
        );
      }
      expect(() => AppColors.light['missing'], throwsArgumentError);
    });

    test('AppElevation resolves every base key to the token of its mode', () {
      expect(
        _elevationGetters.keys,
        unorderedEquals(lightElevationTokens.keys),
      );
      for (final MapEntry(:key, value: getter) in _elevationGetters.entries) {
        expect(getter(AppElevation.light), lightElevationTokens[key]);
        expect(
          getter(AppElevation.dark),
          darkElevationTokens['$key$darkTokenSuffix'],
        );
      }
      expect(() => AppElevation.dark['missing'], throwsArgumentError);
    });

    test('lerp goes key by key and ends on the other mode', () {
      expect(AppColors.light.lerp(AppColors.dark, 0), AppColors.light);
      expect(AppColors.light.lerp(AppColors.dark, 1), AppColors.dark);
      expect(
        AppColors.light.lerp(AppColors.dark, 0.5).primary,
        Color.lerp(AppColors.light.primary, AppColors.dark.primary, 0.5),
      );
      // Layers missing on one side fade out instead of disappearing.
      expect(
        AppElevation.light.lerp(AppElevation.dark, 1).level3,
        AppElevation.dark.level3,
      );
      expect(AppElevation.light.lerp(AppElevation.dark, 0), AppElevation.light);
      expect(AppColors.light.lerp(null, 0.5), same(AppColors.light));
    });

    test('copyWith replaces only the given tokens', () {
      final copy = AppColors.light.copyWith(
        colors: {'primary': AppColors.dark.primary},
      );
      expect(copy.primary, AppColors.dark.primary);
      expect(copy.surface, AppColors.light.surface);
      expect(AppColors.light.copyWith(), same(AppColors.light));
      final shadows = AppElevation.light.copyWith(shadows: {'level-2': []});
      expect(shadows.level2, isEmpty);
      expect(shadows.level3, AppElevation.light.level3);
    });
  });
}
