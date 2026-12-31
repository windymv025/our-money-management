import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_elevation.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

import '../../support/fake_auth_service.dart';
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
  ElevatedButton,
  IconButton,
];

void main() {
  group('OurMoneyApp follows the system brightness', () {
    testWidgets('light system: light deepBlue theme on its surface', (
      tester,
    ) async {
      setUpTestView(tester);
      await tester.pumpWidget(appWithAuth(FakeAuthService.signedIn()));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(DestinationPage));
      expect(Theme.of(context).brightness, Brightness.light);
      final scheme = colorSchemeFor(FlexScheme.deepBlue, Brightness.light);
      expect(_scaffoldBackground(tester), scheme.surface);
      expect(context.appColors.primary, scheme.primary);
      expect(context.appColors, AppColors.defaultLight);
      expect(context.appElevation, AppElevation.light);
    });

    testWidgets('dark system: dark deepBlue theme on its surface', (
      tester,
    ) async {
      setUpTestView(tester, brightness: Brightness.dark);
      await tester.pumpWidget(appWithAuth(FakeAuthService.signedIn()));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(DestinationPage));
      expect(Theme.of(context).brightness, Brightness.dark);
      final scheme = colorSchemeFor(FlexScheme.deepBlue, Brightness.dark);
      expect(_scaffoldBackground(tester), scheme.surface);
      expect(context.appColors.primary, scheme.primary);
      expect(context.appColors, AppColors.defaultDark);
      expect(context.appElevation, AppElevation.dark);
    });

    testWidgets('app text uses the bundled Inter', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(appWithAuth(FakeAuthService.signedIn()));
      await tester.pumpAndSettle();

      // The title of the empty book.
      final title = tester.renderObject<RenderParagraph>(
        find.text(lookupAppLocalizations(const Locale('vi')).emptyMoneyAccountsTitle),
      );
      expect(title.text.style!.fontFamily, appFontFamily);
      expect(title.text.style!.fontSize, typographyTokens['body-sm']!.fontSize);
    });
  });

  group('buildAppTheme', () {
    for (final brightness in Brightness.values) {
      test('maps the ColorScheme slots from the ${brightness.name} tokens', () {
        final theme = buildAppTheme(brightness);
        final colors = brightness == Brightness.dark
            ? AppColors.defaultDark
            : AppColors.defaultLight;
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
        expect(
          theme.dialogTheme.barrierColor,
          colors.scrim.withValues(alpha: scrimOpacity),
        );
        expect(theme.bottomSheetTheme.showDragHandle, isTrue);
        expect(theme.bottomSheetTheme.dragHandleColor, colors.outline);
        expect(theme.bottomSheetTheme.dragHandleSize, const Size(32, 4));
      });
    }

    testWidgets('lays out theme text and token text with the same leading', (
      tester,
    ) async {
      // Theme.of merges Material's text geometry (an `even` leading) into
      // the TextTheme; button labels take the token style as it is.
      setUpTestView(tester);
      late TextTheme textTheme;
      await tester.pumpWidget(
        themedApp(
          home: Builder(
            builder: (context) {
              textTheme = Theme.of(context).textTheme;
              return const SizedBox();
            },
          ),
        ),
      );
      for (final style in [
        textTheme.headlineMedium,
        textTheme.bodyLarge,
        textTheme.labelLarge,
      ]) {
        expect(style!.leadingDistribution, TextLeadingDistribution.even);
      }
      expect(
        AppTypography.headlineMd.leadingDistribution,
        TextLeadingDistribution.even,
      );
    });

    test('maps the TextTheme slots from the typography tokens', () {
      final textTheme = buildAppTheme(Brightness.light).textTheme;
      // A list, not a map keyed by style: slots that share a token have
      // equal styles and would collapse into one entry.
      final expected = [
        ('displayLarge', textTheme.displayLarge, AppTypography.displayLg),
        (
          'displayMedium',
          textTheme.displayMedium,
          AppTypography.displayLgMobile,
        ),
        ('headlineLarge', textTheme.headlineLarge, AppTypography.headlineLg),
        ('headlineMedium', textTheme.headlineMedium, AppTypography.headlineMd),
        ('headlineSmall', textTheme.headlineSmall, AppTypography.headlineSm),
        ('titleLarge', textTheme.titleLarge, AppTypography.headlineSm),
        ('titleMedium', textTheme.titleMedium, AppTypography.labelLg),
        ('titleSmall', textTheme.titleSmall, AppTypography.labelMd),
        ('bodyLarge', textTheme.bodyLarge, AppTypography.bodyLg),
        ('bodyMedium', textTheme.bodyMedium, AppTypography.bodyMd),
        ('bodySmall', textTheme.bodySmall, AppTypography.bodySm),
        ('labelLarge', textTheme.labelLarge, AppTypography.labelLg),
        ('labelMedium', textTheme.labelMedium, AppTypography.labelMd),
        ('labelSmall', textTheme.labelSmall, AppTypography.labelSm),
      ];
      for (final (slot, actual, token) in expected) {
        expect(actual!.fontFamily, appFontFamily, reason: slot);
        expect(actual.fontSize, token.fontSize, reason: slot);
        expect(actual.fontWeight, token.fontWeight, reason: slot);
        expect(actual.height, token.height, reason: slot);
        expect(actual.letterSpacing, token.letterSpacing, reason: slot);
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
      }
    }, variant: TargetPlatformVariant.desktop());

    for (final brightness in Brightness.values) {
      testWidgets(
        'use the DESIGN button radii, colours and label (${brightness.name})',
        (tester) async {
          setUpTestView(tester, brightness: brightness);
          await tester.pumpWidget(themedApp(home: _buttons()));
          final colors = brightness == Brightness.dark
              ? AppColors.defaultDark
              : AppColors.defaultLight;
          final theme = Theme.of(tester.element(find.byType(FilledButton)));

          RoundedRectangleBorder rounded(double radius, [BorderSide? side]) =>
              RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(radius)),
                side: side ?? BorderSide.none,
              );
          final expected = [
            (
              FilledButton,
              theme.filledButtonTheme.style!,
              rounded(AppRadius.md),
              colors.primary,
            ),
            (
              TextButton,
              theme.textButtonTheme.style!,
              rounded(AppRadius.md),
              Colors.transparent,
            ),
            (
              ElevatedButton,
              theme.elevatedButtonTheme.style!,
              rounded(AppRadius.md),
              colors.surfaceContainerLowest,
            ),
            (
              IconButton,
              theme.iconButtonTheme.style!,
              rounded(AppRadius.full),
              Colors.transparent,
            ),
          ];
          for (final (type, style, shape, color) in expected) {
            final material = tester.widget<Material>(
              find.descendant(
                of: find.byType(type),
                matching: find.byType(Material),
              ),
            );
            expect(material.shape, shape, reason: '$type');
            expect(material.color, color, reason: '$type');
            if (type != IconButton) {
              expect(
                material.textStyle!.fontSize,
                AppTypography.labelLg.fontSize,
                reason: '$type',
              );
              expect(
                material.textStyle!.fontWeight,
                AppTypography.labelLg.fontWeight,
                reason: '$type',
              );
              // Same leading as theme text (Theme.of merges an `even` one).
              expect(
                material.textStyle!.leadingDistribution,
                TextLeadingDistribution.even,
                reason: '$type',
              );
            }
            // The focus ring follows the button outline.
            final ring = style.backgroundBuilder!(
              tester.element(find.byType(type)),
              const {WidgetState.focused},
              null,
            );
            expect(
              (ring as FocusRing).borderRadius,
              shape.borderRadius,
              reason: '$type',
            );
          }
          expect(tester.getSize(find.byType(FilledButton)).height, 48);
        },
      );
    }

    test('pads button-text with space-sm-md on each side', () {
      final style = buildAppTheme(Brightness.light).textButtonTheme.style!;
      expect(
        style.padding!.resolve(const {}),
        const EdgeInsets.symmetric(horizontal: AppSpacing.spaceSmMd),
      );
    });
  });

  testWidgets('an icon and an icon button without a colour of their own are '
      'seen on a dark screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: Scaffold(
          body: Row(
            children: [
              const Icon(Symbols.close_rounded),
              IconButton(
                onPressed: () {},
                icon: const Icon(Symbols.chevron_left_rounded),
              ),
            ],
          ),
        ),
      ),
    );
    Color? colorOf(IconData icon) => tester
        .widget<RichText>(
          find.descendant(
            of: find.byIcon(icon),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!
        .color;
    expect(colorOf(Symbols.close_rounded), kDefaultIconLightColor);
    expect(
      colorOf(Symbols.chevron_left_rounded),
      AppColors.defaultDark.onSurfaceVariant,
    );
  });

  group('Calm Layers theme parts (UX-DR485)', () {
    for (final brightness in Brightness.values) {
      final dark = brightness == Brightness.dark;
      final colors = dark ? AppColors.defaultDark : AppColors.defaultLight;
      final elevation = dark ? AppElevation.dark : AppElevation.light;

      test('card is the white layer with a hairline, rounded.lg and level-1 '
          '(${brightness.name})', () {
        final card = buildAppTheme(brightness).cardTheme;
        expect(card.color, colors.surfaceContainerLowest);
        expect(card.surfaceTintColor, Colors.transparent);
        final shape = card.shape! as RoundedRectangleBorder;
        expect(
          shape.borderRadius,
          const BorderRadius.all(Radius.circular(AppRadius.lg)),
        );
        expect(shape.side.color, colors.outlineVariant);
        // Dark mode separates layers by tone, no shadow at rest.
        expect(card.elevation, dark ? 0 : greaterThan(0));
        if (!dark) {
          expect(card.shadowColor, elevation.level1.first.color);
        }
      });

      test('text field has a visible border, primary when focused, and is '
          'grey when it cannot be edited (${brightness.name})', () {
        final input = buildAppTheme(brightness).inputDecorationTheme;
        expect(input.filled, isTrue);
        expect(
          (input.fillColor! as WidgetStateColor).resolve(const {}),
          colors.surfaceContainerLowest,
        );
        expect(
          (input.fillColor! as WidgetStateColor).resolve({
            WidgetState.disabled,
          }),
          colors.surfaceContainer,
        );
        expect(input.enabledBorder!.borderSide.color, colors.outlineField);
        expect(input.border!.borderSide.color, colors.outlineField);
        expect(input.disabledBorder!.borderSide.color, colors.outlineVariant);
        final focused = input.focusedBorder! as OutlineInputBorder;
        expect(focused.borderSide.color, colors.primary);
        expect(focused.borderSide.width, 1.5);
        expect(
          focused.borderRadius,
          const BorderRadius.all(Radius.circular(AppRadius.md)),
        );
        expect(input.hintStyle!.color, colors.onSurfaceMuted);
        expect(input.helperStyle!.color, colors.onSurfaceMuted);
      });

      test('primary button has the level-2 shadow and stays filled when '
          'disabled (${brightness.name})', () {
        final style = buildAppTheme(brightness).filledButtonTheme.style!;
        expect(style.elevation!.resolve(const {}), 2);
        expect(
          style.shadowColor!.resolve(const {}),
          elevation.level2.first.color,
        );
        expect(
          style.backgroundColor!.resolve({WidgetState.disabled}),
          colors.primary.withValues(alpha: primaryButtonDisabledOpacity),
        );
      });

      test('dialog and sheet use rounded.xl (${brightness.name})', () {
        final theme = buildAppTheme(brightness);
        const xl = BorderRadius.all(Radius.circular(AppRadius.xl));
        expect(
          (theme.dialogTheme.shape! as RoundedRectangleBorder).borderRadius,
          xl,
        );
        expect(
          (theme.bottomSheetTheme.shape! as RoundedRectangleBorder)
              .borderRadius,
          const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        );
      });
    }
  });

  test('icons default to weight 300 and fill 0 (UX-DR28)', () {
    for (final brightness in Brightness.values) {
      final icons = buildAppTheme(brightness).iconTheme;
      expect(icons.weight, 300);
      expect(icons.fill, 0);
    }
  });
}
