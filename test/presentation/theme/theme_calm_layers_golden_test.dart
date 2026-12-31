import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/hero_gradient.dart';

import '../../support/theme_harness.dart';
import 'theme_golden_test.dart' show goldenPlatforms;

const Key _sample = Key('calm-layers-sample');
const Key _picker = Key('hero-preview');

/// One sample page of Calm Layers: the screen, a group title, a white card
/// with a recessed text field and the three text tiers.
class _CalmLayersSample extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Tài khoản riêng của Lan',
          style: AppTypography.groupTitle.copyWith(color: colors.groupTitle),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Điều chỉnh số dư',
                  style: AppTypography.labelLg.copyWith(
                    color: colors.onSurface,
                  ),
                ),
                Text(
                  'Ở Ễ Ậ Ỗ Ữ Ỷ, chữ phụ',
                  style: AppTypography.bodyMd.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  'CHUYỂN KHOẢN NỘI BỘ • meta',
                  style: AppTypography.bodySm.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceSmMd),
                Text(
                  '−1.250.000 ₫',
                  style: AppTypography.currencyBody.copyWith(
                    color: colors.expenseText,
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceSmMd),
                const TextField(
                  decoration: InputDecoration(labelText: 'Ghi chú'),
                ),
                const SizedBox(height: AppSpacing.spaceSmMd),
                FilledButton(onPressed: () {}, child: const Text('Lưu')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Widget _page() => const Scaffold(
  body: Align(
    alignment: Alignment.topCenter,
    child: Padding(
      padding: EdgeInsets.all(AppSpacing.margin),
      child: _CalmLayersSample(key: _sample),
    ),
  ),
);

/// The hero swatches of the 11 colour themes in one mode.
class _HeroPreviews extends StatelessWidget {
  const new(this.brightness);

  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final theme = buildAppTheme(brightness);
    return Theme(
      data: theme,
      child: ColoredBox(
        color: theme.scaffoldBackgroundColor,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceMd),
          child: Wrap(
            spacing: AppSpacing.spaceSm,
            runSpacing: AppSpacing.spaceSm,
            children: [
              for (final colorTheme in colorThemes)
                HeroSwatch(scheme: colorTheme.scheme),
            ],
          ),
        ),
      ),
    );
  }
}

void main() {
  for (final (name, brightness, scale) in [
    ('theme_calm_layers_light', Brightness.light, 1.0),
    ('theme_calm_layers_dark', Brightness.dark, 1.0),
    ('theme_calm_layers_200', Brightness.light, 2.0),
  ]) {
    testWidgets('$name golden', (tester) async {
      setUpTestView(
        tester,
        size: const Size(360, 3000),
        brightness: brightness,
        textScale: scale,
      );
      await tester.pumpWidget(themedApp(home: _page()));
      await tester.pumpAndSettle();
      final height =
          tester.getSize(find.byKey(_sample)).height + 2 * AppSpacing.margin;
      tester.view.physicalSize = Size(360, height.ceilToDouble());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  }

  testWidgets('theme_picker_hero_preview golden', (tester) async {
    setUpTestView(tester, size: const Size(360, 240));
    await tester.pumpWidget(
      themedApp(
        home: Column(
          key: _picker,
          children: [
            for (final brightness in Brightness.values)
              Expanded(child: _HeroPreviews(brightness)),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byKey(_picker),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/theme_picker_hero_preview.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  test('the hero gradient mixes the light on-primary-fixed-variant', () {
    for (final colorTheme in colorThemes) {
      final base = heroBaseOf(colorTheme.scheme);
      final gradient = heroGradientOf(colorTheme.scheme);
      expect(gradient.colors[1], base);
      expect(
        gradient.colors.first,
        Color.lerp(base, heroMixWhite, heroStartWhiteShare),
      );
      expect(
        gradient.colors.last,
        Color.lerp(base, heroMixBlack, heroEndBlackShare),
      );
      expect(gradient.stops, [0, 0.45, 1]);
    }
  });
}
