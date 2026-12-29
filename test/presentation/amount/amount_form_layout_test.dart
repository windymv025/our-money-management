import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_form_layout.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/theme_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

const ValueKey<String> _save = ValueKey('amount-form-save');

/// A form in [AmountFormLayout]: the amount field, three more fields, the
/// Save button and the keypad unless [withKeypad] is false.
Future<AmountInputController> _pump(
  WidgetTester tester, {
  Size size = const Size(360, 800),
  double textScale = 1,
  AppLanguage language = AppLanguage.vi,
  bool withKeypad = true,
}) async {
  setUpTestView(tester, size: size, textScale: textScale);
  final controller = AmountInputController(currency: 'VND')
    ..replaceText('350000+42000', language);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    themedApp(
      locale: Locale(language.code),
      home: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context);
          return Scaffold(
            body: AmountFormLayout(
              fields: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AmountInput(
                    controller: controller,
                    language: language,
                    tone: AmountTone.expense,
                  ),
                  for (final label in [
                    l10n.categoryFormEditTitle,
                    l10n.fundFormEditTitle,
                    l10n.amountInputLabel,
                  ])
                    ListTile(title: Text(label)),
                ],
              ),
              saveButton: FilledButton(
                key: _save,
                onPressed: () {},
                child: Text(l10n.commonSave),
              ),
              keypad: withKeypad
                  ? AmountKeypad(controller: controller, language: language)
                  : null,
            ),
          );
        },
      ),
    ),
  );
  return controller;
}

Finder get _keypad => find.byType(AmountKeypad);

/// Whether [finder] scrolls with the fields.
bool _scrolls(Finder finder) => find
    .ancestor(of: finder, matching: find.byType(SingleChildScrollView))
    .evaluate()
    .isNotEmpty;

void main() {
  testWidgets('portrait 100%: fields scroll, Save bar right above the '
      'keypad at the bottom', (tester) async {
    await _pump(tester);
    expect(tester.takeException(), isNull);
    final keypad = tester.getRect(_keypad);
    final save = tester.getRect(find.byKey(_save));
    expect(keypad.bottom, 800);
    expect(save.bottom, lessThan(keypad.top));
    expect(keypad.top - save.bottom, lessThan(AppSpacing.spaceSm + 2));
    expect(_scrolls(_keypad), isFalse);
    expect(_scrolls(find.byType(AmountInput)), isTrue);
  });

  testWidgets('without a keypad, the Save bar sits at the bottom', (
    tester,
  ) async {
    await _pump(tester, withKeypad: false);
    expect(_keypad, findsNothing);
    expect(tester.getRect(find.byKey(_save)).bottom, 800 - AppSpacing.spaceSm);
  });

  testWidgets('portrait 200%: fields and keypad scroll together above the '
      'Save bar', (tester) async {
    await _pump(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    expect(_scrolls(_keypad), isTrue);
    expect(tester.getRect(find.byKey(_save)).bottom, 800 - AppSpacing.spaceSm);
    // The keypad can be scrolled into view, above the Save bar.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('keypad-key-plus')),
      200,
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('keypad-key-plus'))).bottom,
      lessThanOrEqualTo(tester.getRect(find.byKey(_save)).top),
    );
  });

  testWidgets('175% is the step to the scrolling keypad', (tester) async {
    await _pump(tester, textScale: 1.7);
    expect(_scrolls(_keypad), isFalse);
    await _pump(tester, textScale: amountLargeTextScale);
    expect(_scrolls(_keypad), isTrue);
  });

  for (final size in const [Size(800, 360), Size(640, 360)]) {
    testWidgets('landscape ${size.width.toInt()}×${size.height.toInt()} '
        '200%: keypad on the right, Save bar across', (tester) async {
      await _pump(tester, size: size, textScale: 2);
      expect(tester.takeException(), isNull);
      final keypad = tester.getRect(_keypad);
      final field = tester.getRect(find.byType(AmountInput));
      expect(keypad.right, size.width);
      expect(keypad.width, size.width * amountKeypadSideShare);
      expect(field.right, lessThanOrEqualTo(keypad.left));
      final save = tester.getRect(find.byKey(_save));
      expect(save.bottom, size.height - AppSpacing.spaceSm);
      expect(save.top, greaterThanOrEqualTo(keypad.bottom));
      expect(_scrolls(_keypad), isTrue);
    });
  }

  testWidgets('landscape: the keypad keeps clear of a side system bar', (
    tester,
  ) async {
    const inset = 48.0;
    // After _pump, which sets a view without system bars.
    await _pump(tester, size: const Size(800, 360));
    tester.view
      ..padding = const FakeViewPadding(right: inset)
      ..viewPadding = const FakeViewPadding(right: inset);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(_keypad).right, 800 - inset);
    expect(
      tester.getRect(find.byKey(const ValueKey('keypad-key-plus'))).right,
      lessThanOrEqualTo(800 - inset),
    );
  });

  testWidgets('a wide landscape window caps the keypad width', (tester) async {
    await _pump(tester, size: const Size(1200, 600));
    expect(tester.getSize(_keypad).width, amountKeypadSideWidth);
  });

  testWidgets('no overflow in either language, from 320×640 to 200%', (
    tester,
  ) async {
    for (final language in AppLanguage.values) {
      for (final (size, scale) in const [
        (Size(320, 640), 1.0),
        (Size(320, 640), 2.0),
        (Size(360, 800), 1.0),
        (Size(360, 800), 2.0),
        (Size(800, 360), 2.0),
        (Size(640, 360), 2.0),
      ]) {
        await _pump(tester, size: size, textScale: scale, language: language);
        expect(
          tester.takeException(),
          isNull,
          reason: '$language $size $scale',
        );
        for (final key in [
          'keypad-key-digit7',
          'keypad-key-tripleZero',
          'keypad-key-backspace',
        ]) {
          expect(
            tester.getSize(find.byKey(ValueKey(key))).height,
            greaterThanOrEqualTo(keypadKeyMinHeight),
          );
        }
      }
    }
  });

  for (final (name, size, scale) in const [
    ('portrait', Size(360, 800), 1.0),
    ('200', Size(360, 800), 2.0),
    ('landscape', Size(800, 360), 1.0),
  ]) {
    testWidgets('amount form layout $name golden', (tester) async {
      await _pump(tester, size: size, textScale: scale);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/amount_form_layout_$name.png',
        ),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  }
}
