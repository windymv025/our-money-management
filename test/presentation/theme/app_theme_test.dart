import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_elevation.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/design_md.dart';
import '../../support/theme_harness.dart';

Color _scaffoldBackground(WidgetTester tester) {
  final material = tester.widget<Material>(
    find
        .descendant(of: find.byType(Scaffold), matching: find.byType(Material))
        .first,
  );
  return material.color!;
}

Widget _buttons() => Scaffold(
  body: Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton(onPressed: () {}, child: const Text('A')),
        TextButton(onPressed: () {}, child: const Text('B')),
        OutlinedButton(onPressed: () {}, child: const Text('C')),
        ElevatedButton(onPressed: () {}, child: const Text('D')),
        IconButton(
          onPressed: () {},
          icon: const SizedBox.square(dimension: 24),
        ),
      ],
    ),
  ),
);

const List<Type> _themeButtons = [
  FilledButton,
  TextButton,
  OutlinedButton,
  ElevatedButton,
  IconButton,
];

void main() {
  group('OurMoneyApp follows the system brightness', () {
    testWidgets('light system: light theme on surface #FAF8FF', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(const ProviderScope(child: OurMoneyApp()));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(SplashScreen));
      expect(Theme.of(context).brightness, Brightness.light);
      expect(_scaffoldBackground(tester), parseHexColor('#FAF8FF'));
      expect(context.appColors.primary, parseHexColor('#0F766E'));
      expect(context.appColors, AppColors.light);
      expect(context.appElevation, AppElevation.light);
    });

    testWidgets('dark system: dark theme on surface-dark #061E1C', (
      tester,
    ) async {
      setUpTestView(tester, brightness: Brightness.dark);
      await tester.pumpWidget(const ProviderScope(child: OurMoneyApp()));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(SplashScreen));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(_scaffoldBackground(tester), parseHexColor('#061E1C'));
      expect(context.appColors.primary, parseHexColor('#4FD1C0'));
      expect(context.appColors, AppColors.dark);
      expect(context.appElevation, AppElevation.dark);
    });

    testWidgets('splash text uses the bundled Plus Jakarta Sans', (
      tester,
    ) async {
      setUpTestView(tester);
      await tester.pumpWidget(const ProviderScope(child: OurMoneyApp()));
      await tester.pumpAndSettle();

      final title = tester.renderObject<RenderParagraph>(find.text('OurMoney'));
      expect(title.text.style!.fontFamily, appFontFamily);
      expect(
        title.text.style!.fontSize,
        typographyTokens['headline-md']!.fontSize,
      );
    });
  });

  group('buildAppTheme', () {
    for (final brightness in Brightness.values) {
      test('maps the ColorScheme slots from the ${brightness.name} tokens', () {
        final theme = buildAppTheme(brightness);
        final colors = brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light;
        final scheme = theme.colorScheme;

        expect(theme.brightness, brightness);
        expect(scheme.brightness, brightness);
        expect(scheme.primary, colors.primary);
        expect(scheme.onPrimary, colors.onPrimary);
        expect(scheme.primaryContainer, colors.primaryContainer);
        expect(scheme.onPrimaryContainer, colors.onPrimaryContainer);
        expect(scheme.primaryFixed, colors.primaryFixed);
        expect(scheme.onPrimaryFixedVariant, colors.onPrimaryFixedVariant);
        expect(scheme.secondary, colors.secondary);
        expect(scheme.onSecondary, colors.onPrimary);
        expect(scheme.error, colors.error);
        expect(scheme.onError, colors.onError);
        expect(scheme.errorContainer, colors.errorContainer);
        expect(scheme.onErrorContainer, colors.onErrorContainer);
        expect(scheme.surface, colors.surface);
        expect(scheme.onSurface, colors.onSurface);
        expect(scheme.onSurfaceVariant, colors.onSurfaceVariant);
        expect(scheme.surfaceContainerLowest, colors.surfaceContainerLowest);
        expect(scheme.surfaceContainerLow, colors.surfaceContainerLow);
        expect(scheme.surfaceContainer, colors.surfaceContainer);
        expect(scheme.surfaceContainerHigh, colors.surfaceContainerHigh);
        expect(scheme.surfaceContainerHighest, colors.surfaceContainerHighest);
        expect(scheme.outline, colors.outline);
        expect(scheme.outlineVariant, colors.outlineVariant);
        expect(scheme.inverseSurface, colors.inverseSurface);
        expect(scheme.onInverseSurface, colors.inverseOnSurface);
        expect(scheme.scrim, colors.scrim);
        expect(scheme.shadow, colors.scrim);
        expect(scheme.surfaceTint, Colors.transparent);
        expect(theme.scaffoldBackgroundColor, colors.surface);
        expect(
          theme.bottomSheetTheme.modalBarrierColor,
          colors.scrim.withValues(alpha: scrimOpacity),
        );
      });
    }

    test('maps the TextTheme slots from the typography tokens', () {
      final textTheme = buildAppTheme(Brightness.light).textTheme;
      final expected = {
        textTheme.displayLarge: AppTypography.displayLg,
        textTheme.displayMedium: AppTypography.displayLgMobile,
        textTheme.headlineLarge: AppTypography.headlineLg,
        textTheme.headlineMedium: AppTypography.headlineMd,
        textTheme.headlineSmall: AppTypography.headlineSm,
        textTheme.titleLarge: AppTypography.headlineSm,
        textTheme.titleMedium: AppTypography.labelLg,
        textTheme.titleSmall: AppTypography.labelMd,
        textTheme.bodyLarge: AppTypography.bodyLg,
        textTheme.bodyMedium: AppTypography.bodyMd,
        textTheme.bodySmall: AppTypography.bodySm,
        textTheme.labelLarge: AppTypography.labelLg,
        textTheme.labelMedium: AppTypography.labelMd,
        textTheme.labelSmall: AppTypography.labelSm,
      };
      for (final MapEntry(key: actual, value: token) in expected.entries) {
        expect(actual!.fontFamily, appFontFamily);
        expect(actual.fontSize, token.fontSize);
        expect(actual.fontWeight, token.fontWeight);
        expect(actual.height, token.height);
        expect(actual.letterSpacing, token.letterSpacing);
      }
    });

    test('keeps a standard density and padded tap targets everywhere', () {
      for (final platform in TargetPlatform.values) {
        final theme = buildAppTheme(Brightness.light, platform: platform);
        expect(theme.visualDensity, VisualDensity.standard);
        expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
      }
    });
  });

  group('theme buttons', () {
    testWidgets('meet the 48x48 Android tap target guideline', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: _buttons()));

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      for (final type in _themeButtons) {
        final size = tester.getSize(find.byType(type));
        expect(size.width, greaterThanOrEqualTo(48), reason: '$type');
        expect(size.height, greaterThanOrEqualTo(48), reason: '$type');
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('stay at least 48x48 (and so 24x24) with a desktop pointer', (
      tester,
    ) async {
      setUpTestView(tester, size: const Size(1280, 800));
      await tester.pumpWidget(themedApp(home: _buttons()));

      for (final type in _themeButtons) {
        final size = tester.getSize(find.byType(type));
        expect(size.width, greaterThanOrEqualTo(48), reason: '$type');
        expect(size.height, greaterThanOrEqualTo(48), reason: '$type');
        expect(size.width, greaterThanOrEqualTo(24), reason: 'WCAG 2.5.8');
      }
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('use the DESIGN button radii and colours', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: _buttons()));

      Material materialOf(Type type) => tester.widget<Material>(
        find.descendant(of: find.byType(type), matching: find.byType(Material)),
      );
      final filled = materialOf(FilledButton);
      expect(
        filled.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
        ),
      );
      expect(filled.color, AppColors.light.primary);
      expect(tester.getSize(find.byType(FilledButton)).height, 48);
      final text = materialOf(TextButton);
      expect(
        text.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.full)),
        ),
      );
    });
  });
}
