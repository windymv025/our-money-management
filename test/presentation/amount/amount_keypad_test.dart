import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/theme_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppColors colors = AppColors.defaultLight;

Finder _key(AmountKey key) => find.byKey(ValueKey('keypad-key-${key.name}'));

/// The keypad of [controller] at the bottom of a [size] view.
Future<void> _pump(
  WidgetTester tester,
  AmountInputController controller, {
  AppLanguage language = AppLanguage.vi,
  Size size = const Size(360, 640),
  double textScale = 1,
}) async {
  setUpTestView(tester, size: size, textScale: textScale);
  await tester.pumpWidget(
    themedApp(
      locale: Locale(language.code),
      home: Scaffold(
        body: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [AmountKeypad(controller: controller, language: language)],
        ),
      ),
    ),
  );
}

void main() {
  test('the rows of the keypad', () {
    String glyphs(List<List<AmountKey>> rows) =>
        rows.map((row) => row.map((key) => key.name).join(' ')).join(' / ');
    expect(
      glyphs(keypadRows(hasDecimals: false)),
      'digit7 digit8 digit9 divide / digit4 digit5 digit6 times / '
      'digit1 digit2 digit3 minus / tripleZero digit0 backspace plus',
    );
    expect(keypadRows(hasDecimals: true).last.first, AmountKey.decimal);
    for (final row in keypadRows(hasDecimals: false)) {
      expect(row, hasLength(keypadColumns));
    }
  });

  testWidgets('every key has its label, in Vietnamese and English', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final (language, group, labels) in [
      (
        AppLanguage.vi,
        'Bàn phím số',
        {
          AmountKey.plus: 'cộng',
          AmountKey.minus: 'trừ',
          AmountKey.times: 'nhân',
          AmountKey.divide: 'chia',
          AmountKey.tripleZero: 'ba số không',
          AmountKey.backspace: 'xoá',
          AmountKey.digit7: '7',
          AmountKey.digit0: '0',
        },
      ),
      (
        AppLanguage.en,
        'Numeric keypad',
        {
          AmountKey.plus: 'plus',
          AmountKey.minus: 'minus',
          AmountKey.times: 'times',
          AmountKey.divide: 'divide',
          AmountKey.tripleZero: 'triple zero',
          AmountKey.backspace: 'delete',
          AmountKey.digit7: '7',
        },
      ),
    ]) {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller, language: language);
      expect(find.bySemanticsLabel(group), findsOneWidget);
      for (final MapEntry(:key, :value) in labels.entries) {
        final data = tester.getSemantics(_key(key)).getSemanticsData();
        expect(data.label, value, reason: '$language $key');
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
      }
      final delete = tester
          .getSemantics(_key(AmountKey.backspace))
          .getSemanticsData();
      expect(delete.hasAction(SemanticsAction.longPress), isTrue);
      expect(
        delete.customSemanticsActionIds,
        isNotEmpty,
        reason: 'the long press hint',
      );
    }
    handle.dispose();
  });

  testWidgets('the delete key hints that a long press clears all', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final controller = AmountInputController(currency: 'VND');
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    final node = tester.getSemantics(_key(AmountKey.backspace));
    final hint = node
        .getSemanticsData()
        .customSemanticsActionIds!
        .map(CustomSemanticsAction.getAction)
        .single;
    expect(hint?.hint, 'xoá hết');
    expect(hint?.action, SemanticsAction.longPress);
    handle.dispose();
  });

  testWidgets('semantics taps press the key', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = AmountInputController(currency: 'VND');
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    tester.semantics.tap(find.semantics.byLabel('ba số không'));
    tester.semantics.tap(find.semantics.byLabel('5'));
    tester.semantics.tap(find.semantics.byLabel('cộng'));
    await tester.pump();
    expect(controller.expression, '5+');
    tester.semantics.longPress(find.semantics.byLabel('xoá'));
    await tester.pump();
    expect(controller.expression, '');
    handle.dispose();
  });

  testWidgets('USD: the decimal key replaces 000, by language', (tester) async {
    final handle = tester.ensureSemantics();
    for (final (language, mark, label) in [
      (AppLanguage.vi, ',', 'dấu phẩy'),
      (AppLanguage.en, '.', 'point'),
    ]) {
      final controller = AmountInputController(currency: 'USD');
      addTearDown(controller.dispose);
      await _pump(tester, controller, language: language);
      expect(_key(AmountKey.tripleZero), findsNothing);
      expect(
        find.descendant(of: _key(AmountKey.decimal), matching: find.text(mark)),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(_key(AmountKey.decimal)).getSemanticsData().label,
        label,
      );
    }
    handle.dispose();
  });

  testWidgets('key colours: digits and operators, at rest and pressed', (
    tester,
  ) async {
    final controller = AmountInputController(currency: 'VND');
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    Color background(AmountKey key) => tester
        .widget<Material>(
          find.descendant(of: _key(key), matching: find.byType(Material)),
        )
        .color!;
    Color glyph(AmountKey key) => tester
        .widget<Text>(
          find.descendant(of: _key(key), matching: find.byType(Text)),
        )
        .style!
        .color!;
    // Number keys are white and raised; operator keys tonal.
    expect(background(AmountKey.digit5), colors.surfaceContainerLowest);
    expect(glyph(AmountKey.digit5), colors.onSurface);
    final tonal = Color.alphaBlend(
      colors.primary.withValues(alpha: ButtonTonalTokens.backgroundOpacity),
      colors.surfaceContainerLowest,
    );
    expect(background(AmountKey.plus), tonal);
    expect(glyph(AmountKey.plus), colors.primary);

    final digit = await tester.startGesture(
      tester.getCenter(_key(AmountKey.digit5)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(background(AmountKey.digit5), colors.surfaceContainerHigh);
    await digit.up();
    await tester.pump();
    final operator = await tester.startGesture(
      tester.getCenter(_key(AmountKey.plus)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      background(AmountKey.plus),
      Color.alphaBlend(
        colors.primary.withValues(alpha: ButtonTonalTokens.stateLayerOpacity),
        tonal,
      ),
    );
    await operator.up();
    await tester.pumpAndSettle();
    expect(controller.expression, '5+');
  });

  for (final textScale in [1.0, 2.0]) {
    testWidgets('at ${textScale * 100}%: keys ≥ 48 high, equal in a row, '
        'glyphs capped at 1.5× and never cut', (tester) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(
        tester,
        controller,
        size: const Size(320, 640),
        textScale: textScale,
      );
      expect(tester.takeException(), isNull);
      for (final row in keypadRows(hasDecimals: false)) {
        final heights = {
          for (final key in row) tester.getSize(_key(key)).height,
        };
        expect(heights, hasLength(1), reason: '$row');
        expect(heights.single, greaterThanOrEqualTo(keypadKeyMinHeight));
      }
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.byType(AmountKeypad),
          matching: find.byType(Text),
        ),
      )) {
        expect(
          text.textScaler!.scale(10) / 10,
          lessThanOrEqualTo(keypadGlyphMaxScale),
        );
      }
      // Every glyph paragraph fits inside its key, on one line.
      for (final key in AmountKey.values.where(
        (key) => key != AmountKey.backspace && key != AmountKey.decimal,
      )) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: _key(key), matching: find.byType(RichText)),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        final keyRect = tester.getRect(_key(key));
        final glyphRect = tester.getRect(
          find.descendant(of: _key(key), matching: find.byType(RichText)),
        );
        expect(
          keyRect.contains(glyphRect.topLeft) &&
              keyRect.contains(glyphRect.bottomRight - const Offset(1, 1)),
          isTrue,
          reason: '$key',
        );
        expect(
          paragraph.getMaxIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(glyphRect.width + 0.5),
        );
      }
      if (textScale == 2) {
        final glyph = tester.getSize(
          find.descendant(
            of: _key(AmountKey.digit5),
            matching: find.byType(RichText),
          ),
        );
        // headline-sm line height 24 × 1.5.
        expect(glyph.height, 24 * keypadGlyphMaxScale);
        // The row is as high as its operator key (headline-md, line 28).
        expect(
          tester.getSize(_key(AmountKey.digit5)).height,
          typographyTokens['headline-md']!.lineHeight * keypadGlyphMaxScale +
              2 * AppSpacing.spaceSm,
        );
      }
    });
  }

  testWidgets('tapping a key keeps the focus where it is', (tester) async {
    final controller = AmountInputController(currency: 'VND');
    addTearDown(controller.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    setUpTestView(tester);
    await tester.pumpWidget(
      themedApp(
        home: Scaffold(
          body: Column(
            children: [
              Focus(focusNode: focus, autofocus: true, child: const Text('x')),
              const Spacer(),
              AmountKeypad(controller: controller, language: AppLanguage.vi),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    await tester.tap(_key(AmountKey.digit5));
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    expect(controller.expression, '5');
  });

  for (final currency in ['VND', 'USD']) {
    testWidgets('keypad $currency golden', (tester) async {
      final controller = AmountInputController(currency: currency);
      addTearDown(controller.dispose);
      await _pump(tester, controller, size: const Size(360, 280));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/'
          'amount_keypad_${currency.toLowerCase()}.png',
        ),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  }
}
