import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart'
    show appLocalizationsDelegates, fallbackLocale;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_stat_tile.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the `admin-stat-tile` block of DESIGN.md with the widget and its
/// tokens (Story 18.4, UX-DR477).
void main() {
  final tile =
      (readDesignFrontmatter()['components'] as YamlMap)['admin-stat-tile']
          as YamlMap;

  test('DESIGN.md block and the token class agree', () {
    expect(AdminStatTileTokens.minHeight, parsePx(tile['minHeight']));
    expect(tile['background'], '{colors.surface-container-low}');
    expect(tile['radius'], '{rounded.md}');
    expect(tile['padding'], '{spacing.space-md}');
    expect(tile['labelTypography'], '{typography.label-md}');
    expect(tile['labelColor'], '{colors.on-surface-variant}');
    expect(tile['valueTypography'], '{typography.headline-sm}');
    expect(tile['valueColor'], '{colors.on-surface}');
    expect(tile['captionTypography'], '{typography.body-sm}');
    expect(tile['captionColor'], '{colors.on-surface-variant}');
    expect(tile['numerals'], 'tabular-nums');
    expect(tile.containsKey('shadow'), isFalse);
  });

  Future<void> pump(
    WidgetTester tester, {
    String? caption,
    Brightness brightness = Brightness.light,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(brightness),
        locale: fallbackLocale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              child: AdminStatTile(
                key: const ValueKey('tile'),
                label: 'Người dùng',
                value: '1.234',
                caption: caption,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('the widget follows the block', (tester) async {
    await pump(tester, caption: '30 ngày');
    final context = tester.element(find.byKey(const ValueKey('tile')));
    final colors = context.appColors;

    final decoration =
        tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: find.byKey(const ValueKey('tile')),
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    expect(decoration.color, colors.surfaceContainerLow);
    expect(
      decoration.borderRadius,
      const BorderRadius.all(Radius.circular(AppRadius.md)),
    );
    expect(decoration.boxShadow, isNull);
    expect(
      tester.getSize(find.byKey(const ValueKey('tile'))).height,
      greaterThanOrEqualTo(AdminStatTileTokens.minHeight),
    );

    final label = tester.widget<Text>(find.text('Người dùng'));
    expect(label.style!.fontSize, AppTypography.labelMd.fontSize);
    expect(label.style!.fontWeight, AppTypography.labelMd.fontWeight);
    expect(label.style!.color, colors.onSurfaceVariant);

    final value = tester.widget<Text>(find.text('1.234'));
    expect(value.style!.fontSize, AppTypography.headlineSm.fontSize);
    expect(value.style!.color, colors.onSurface);
    expect(
      value.style!.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );

    final caption = tester.widget<Text>(find.text('30 ngày'));
    expect(caption.style!.fontSize, AppTypography.bodySm.fontSize);
    expect(caption.style!.color, colors.onSurfaceVariant);
  });

  testWidgets('the caption is optional', (tester) async {
    await pump(tester);

    expect(find.text('30 ngày'), findsNothing);
    expect(find.text('1.234'), findsOneWidget);
  });

  testWidgets('a screen reader reads one item: label, value, caption', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, caption: '30 ngày');

    final node = tester.getSemantics(find.byKey(const ValueKey('tile')));
    expect(node.label, 'Người dùng: 1.234, 30 ngày');
    semantics.dispose();
  });

  testWidgets('grows with 200% text instead of overflowing', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pump(tester, caption: '30 ngày');

    expect(tester.takeException(), isNull);
  });
}
