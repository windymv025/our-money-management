import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/theme_harness.dart';

const Key _specimen = Key('theme-specimen');

/// Operating systems with their own theme goldens.
///
/// Text anti-aliasing differs between the Windows (local, gate) and Linux
/// (CI) test renderers: about 4% of the pixels of these text-heavy goldens,
/// over the 2% a shared tolerance may reach. So each OS keeps its own set;
/// after an intended UI change run `flutter test --update-goldens` on both
/// (on Windows, Linux runs in WSL with Flutter 3.50.1).
const Set<String> goldenPlatforms = {'linux', 'windows'};

/// A sample of the theme: the colour palette, the 13 typography tokens with
/// the Vietnamese diacritic samples, and the theme buttons at rest and with
/// the focus ring.
class _ThemeSpecimen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final samples = typographyTokens.keys.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            for (final key in colors.keys)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors[key],
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: const SizedBox.square(dimension: 28),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        for (final (index, name) in samples.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
            child: Text(
              diacriticSamples[index % diacriticSamples.length],
              style: AppTypography.byToken[name],
            ),
          ),
        const SizedBox(height: AppSpacing.spaceLg),
        Wrap(
          spacing: AppSpacing.spaceLg,
          runSpacing: AppSpacing.spaceLg,
          children: [
            FilledButton(onPressed: () {}, child: const Text('Lưu')),
            TextButton(onPressed: () {}, child: const Text('Huỷ')),
            FilledButton(
              autofocus: true,
              onPressed: () {},
              child: const Text('Lưu'),
            ),
            // Only one widget can hold focus; this one starts in the
            // focused state so both theme rings show.
            TextButton(
              statesController: WidgetStatesController({WidgetState.focused}),
              onPressed: () {},
              child: const Text('Huỷ'),
            ),
          ],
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
      child: _ThemeSpecimen(key: _specimen),
    ),
  ),
);

void main() {
  setUp(() {
    // Keyboard mode, so the focused buttons show their ring.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      final name = 'theme_${brightness.name}_${(scale * 100).round()}';
      testWidgets('$name golden', (tester) async {
        // Measure the specimen on a tall view, then shrink the view to it.
        setUpTestView(
          tester,
          size: const Size(360, 4000),
          brightness: brightness,
          textScale: scale,
        );
        await tester.pumpWidget(themedApp(home: _page()));
        await tester.pumpAndSettle();
        final height =
            tester.getSize(find.byKey(_specimen)).height +
            2 * AppSpacing.margin;
        tester.view.physicalSize = Size(360, height.ceilToDouble());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
        );
      }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
    }
  }
}
