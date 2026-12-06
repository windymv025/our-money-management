import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/theme/app_colors.dart';

import '../../support/theme_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

const String nbsp = ' ';

final AppLocalizations vi = lookupAppLocalizations(const Locale('vi'));
final AppLocalizations en = lookupAppLocalizations(const Locale('en'));

final AppColors colors = AppColors.defaultLight;

/// An [AmountInput] over an [AmountKeypad], both on [controller].
Future<void> _pump(
  WidgetTester tester,
  AmountInputController controller, {
  AppLanguage language = AppLanguage.vi,
  AmountTone tone = AmountTone.expense,
  VoidCallback? onSubmitted,
  VoidCallback? onTap,
}) async {
  setUpTestView(tester, size: const Size(360, 800));
  await tester.pumpWidget(
    themedApp(
      locale: Locale(language.code),
      home: Scaffold(
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: AmountInput(
                controller: controller,
                language: language,
                tone: tone,
                onSubmitted: onSubmitted,
                onTap: onTap,
              ),
            ),
            const Spacer(),
            AmountKeypad(controller: controller, language: language),
          ],
        ),
      ),
    ),
  );
}

/// Taps the keypad keys of [text]: digits, `K` for `000`, `.` for the
/// decimal mark, the operators and `<` for ⌫.
Future<void> _tapKeys(WidgetTester tester, String text) async {
  for (final character in text.split('')) {
    final key = switch (character) {
      'K' => AmountKey.tripleZero,
      '.' => AmountKey.decimal,
      '+' => AmountKey.plus,
      '−' => AmountKey.minus,
      '×' => AmountKey.times,
      '÷' => AmountKey.divide,
      '<' => AmountKey.backspace,
      _ => AmountKey.ofDigit(int.parse(character)),
    };
    await tester.tap(find.byKey(ValueKey('keypad-key-${key.name}')));
    await tester.pump();
  }
}

const Map<String, LogicalKeyboardKey> _hardwareKeys = {
  '0': LogicalKeyboardKey.digit0,
  '1': LogicalKeyboardKey.digit1,
  '2': LogicalKeyboardKey.digit2,
  '3': LogicalKeyboardKey.digit3,
  '4': LogicalKeyboardKey.digit4,
  '5': LogicalKeyboardKey.digit5,
  '6': LogicalKeyboardKey.digit6,
  '7': LogicalKeyboardKey.digit7,
  '8': LogicalKeyboardKey.digit8,
  '9': LogicalKeyboardKey.digit9,
  '+': LogicalKeyboardKey.numpadAdd,
  '-': LogicalKeyboardKey.minus,
  '*': LogicalKeyboardKey.numpadMultiply,
  '/': LogicalKeyboardKey.slash,
  'x': LogicalKeyboardKey.keyX,
  '.': LogicalKeyboardKey.period,
  ',': LogicalKeyboardKey.comma,
};

/// Types [text] on a hardware keyboard.
Future<void> _type(WidgetTester tester, String text) async {
  for (final character in text.split('')) {
    final key = _hardwareKeys[character]!;
    await tester.sendKeyDownEvent(key, character: character);
    await tester.sendKeyUpEvent(key);
  }
  await tester.pump();
}

/// The result line or error text under the expression, if any.
Text? _resultLine(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(
          of: find.byType(AmountInput),
          matching: find.byType(Text),
        ),
      )
      .where((text) => (text.data ?? '').startsWith('= '));
  return texts.isEmpty ? null : texts.single;
}

/// The plain text of the expression line.
String _expressionLine(WidgetTester tester) {
  final rich = tester
      .widgetList<RichText>(
        find.descendant(
          of: find.byType(AmountInput),
          matching: find.byType(RichText),
        ),
      )
      .elementAt(1);
  return rich.text
      .toPlainText(includePlaceholders: false)
      .replaceAll('\u200B', '');
}

SemanticsData _fieldSemantics(WidgetTester tester) =>
    tester.getSemantics(find.byType(AmountInput)).getSemanticsData();

void main() {
  group('typing with the keypad', () {
    testWidgets('UJ-2: 350000+42000 = 392.000 ₫ in expense-text', (
      tester,
    ) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await _tapKeys(tester, '350K+42K');
      expect(controller.expression, '350000+42000');
      expect(_expressionLine(tester), '350000+42000$nbsp₫');
      final result = _resultLine(tester)!;
      expect(result.data, '= 392.000$nbsp₫');
      expect(result.style?.color, colors.expenseText);
      expect(
        controller.evaluation,
        const Ok<AmountValue, AmountExpressionError>(
          AmountValue(Money(392000, 'VND')),
        ),
      );
    });

    testWidgets('− first: = −25.000 ₫ in expense-text, on the income tab', (
      tester,
    ) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller, tone: AmountTone.income);
      await _tapKeys(tester, '−25K');
      final result = _resultLine(tester)!;
      expect(result.data, '= −25.000$nbsp₫');
      expect(result.style?.color, colors.expenseText);
      expect(
        controller.evaluation,
        const Ok<AmountValue, AmountExpressionError>(
          AmountValue(Money(-25000, 'VND')),
        ),
      );
    });

    testWidgets('the result follows the tone', (tester) async {
      for (final (tone, color) in [
        (AmountTone.income, colors.incomeText),
        (AmountTone.transfer, colors.transfer),
        (AmountTone.neutral, colors.onSurface),
      ]) {
        final controller = AmountInputController(currency: 'VND');
        addTearDown(controller.dispose);
        await _pump(tester, controller, tone: tone);
        await _tapKeys(tester, '5K');
        expect(_resultLine(tester)!.style?.color, color, reason: '$tone');
      }
    });

    testWidgets('empty: "0" hint, no result line and no error', (tester) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      expect(_expressionLine(tester), '0$nbsp₫');
      expect(_resultLine(tester), isNull);
      expect(find.byType(FieldError), findsNothing);
      expect(
        amountExpressionErrorMessage(
          vi,
          const AmountExpressionError.empty(),
          'VND',
        ),
        'Nhập số tiền',
      );
    });

    testWidgets('an operator after an operator replaces it', (tester) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await _tapKeys(tester, '5K+×');
      expect(controller.expression, '5000×');
      expect(
        find.text('Chưa xong — bỏ dấu × ở cuối hoặc gõ tiếp'),
        findsOneWidget,
      );
      expect(_resultLine(tester), isNull);
    });

    testWidgets('errors replace the result line', (tester) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      for (final (keys, message) in [
        ('×5', 'Không thể bắt đầu bằng ×'),
        ('500K÷0', 'Không chia được cho 0'),
        ('5K−5K', 'Số tiền phải khác 0'),
      ]) {
        controller.clear();
        await _tapKeys(tester, keys);
        expect(find.text(message), findsOneWidget, reason: keys);
        expect(_resultLine(tester), isNull);
      }
    });

    testWidgets('a rounded result says so and stays valid', (tester) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await _tapKeys(tester, '100K÷3');
      expect(_resultLine(tester)!.data, '= 33.333$nbsp₫ (đã làm tròn)');
      expect(controller.evaluation.isOk, isTrue);
    });

    testWidgets('USD: the decimal key in each language', (tester) async {
      for (final (language, shown, result) in [
        (AppLanguage.vi, '15,5×2$nbsp${r'US$'}', '= 31,00${nbsp}US\$'),
        (AppLanguage.en, '${r'US$'}15.5×2', r'= US$31.00'),
      ]) {
        final controller = AmountInputController(currency: 'USD');
        addTearDown(controller.dispose);
        await _pump(tester, controller, language: language);
        expect(
          find.byKey(const ValueKey('keypad-key-tripleZero')),
          findsNothing,
        );
        await _tapKeys(tester, '15.5×2');
        expect(controller.expression, '15.5×2');
        expect(_expressionLine(tester), shown);
        expect(_resultLine(tester)!.data, result);
      }
    });

    testWidgets('changing the currency keeps the expression', (tester) async {
      final controller = AmountInputController(currency: 'USD');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await _tapKeys(tester, '15.5');
      controller.currency = 'VND';
      await tester.pump();
      expect(controller.expression, '15.5');
      expect(find.text('₫ không có phần thập phân'), findsOneWidget);
      expect(
        amountExpressionErrorMessage(
          en,
          const AmountExpressionError.tooManyFractionDigits(),
          'VND',
        ),
        '₫ has no decimal places',
      );
      expect(
        find.byKey(const ValueKey('keypad-key-tripleZero')),
        findsOneWidget,
      );
    });

    testWidgets('a long press on ⌫ clears everything', (tester) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await _tapKeys(tester, '350K+42K<');
      expect(controller.expression, '350000+4200');
      await tester.longPress(
        find.byKey(const ValueKey('keypad-key-backspace')),
      );
      await tester.pump();
      expect(controller.expression, '');
    });

    testWidgets('the initial amount fills the field', (tester) async {
      final controller = AmountInputController(
        currency: 'USD',
        initial: const Money(150050, 'USD'),
      );
      addTearDown(controller.dispose);
      await _pump(tester, controller, language: AppLanguage.en);
      expect(controller.expression, '1500.50');
      expect(_resultLine(tester)!.data, r'= US$1,500.50');
    });
  });

  group('focus and the hardware keyboard', () {
    testWidgets('a tap gives focus and calls onTap; keys keep it', (
      tester,
    ) async {
      var taps = 0;
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller, onTap: () => taps++);
      await tester.tap(find.byType(AmountInput));
      await tester.pump();
      expect(taps, 1);
      bool focused() => Focus.of(
        tester.element(
          find.descendant(
            of: find.byType(AmountInput),
            matching: find.byType(GestureDetector),
          ),
        ),
      ).hasFocus;
      expect(focused(), isTrue);
      expect(tester.testTextInput.isVisible, isFalse);
      await _tapKeys(tester, '35');
      expect(focused(), isTrue);
      expect(tester.testTextInput.isVisible, isFalse);
      // The focused field draws its caret.
      final caret = find.descendant(
        of: find.byType(AmountInput),
        matching: find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == colors.primary,
        ),
      );
      expect(caret, findsOneWidget);
    });

    testWidgets('characters, Backspace and Enter', (tester) async {
      var submitted = 0;
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller, onSubmitted: () => submitted++);
      await tester.tap(find.byType(AmountInput));
      await tester.pump();
      await _type(tester, '350000*2');
      expect(controller.expression, '350000×2');
      controller.clear();
      await _type(tester, '100/4');
      expect(controller.expression, '100÷4');
      await _type(tester, 'x');
      expect(controller.expression, '100÷4×');
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(controller.expression, '100÷4');
      await _type(tester, '-5');
      expect(controller.expression, '100÷4−5');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(submitted, 1);
    });

    testWidgets('VND: dot and comma are thousands separators', (tester) async {
      for (final language in AppLanguage.values) {
        for (final text in ['20.000', '20,000']) {
          final controller = AmountInputController(currency: 'VND');
          addTearDown(controller.dispose);
          await _pump(tester, controller, language: language);
          await tester.tap(find.byType(AmountInput));
          await tester.pump();
          await _type(tester, text);
          expect(controller.expression, '20000', reason: '$language $text');
          expect(
            controller.evaluation,
            const Ok<AmountValue, AmountExpressionError>(
              AmountValue(Money(20000, 'VND')),
            ),
          );
        }
      }
    });

    testWidgets('USD in English: too many decimals', (tester) async {
      final controller = AmountInputController(currency: 'USD');
      addTearDown(controller.dispose);
      await _pump(tester, controller, language: AppLanguage.en);
      await tester.tap(find.byType(AmountInput));
      await tester.pump();
      await _type(tester, '1.505');
      expect(controller.expression, '1.505');
      expect(find.text(r'US$ allows 2 decimal places'), findsOneWidget);
      expect(
        amountExpressionErrorMessage(
          vi,
          const AmountExpressionError.tooManyFractionDigits(),
          'USD',
        ),
        r'US$ chỉ có 2 chữ số sau dấu phẩy',
      );
    });

    testWidgets('Vietnamese, USD: comma is the decimal mark, dot a separator', (
      tester,
    ) async {
      for (final (text, expression) in [('15,5', '15.5'), ('1.505', '1505')]) {
        final controller = AmountInputController(currency: 'USD');
        addTearDown(controller.dispose);
        await _pump(tester, controller);
        await tester.tap(find.byType(AmountInput));
        await tester.pump();
        await _type(tester, text);
        expect(controller.expression, expression, reason: text);
      }
    });

    testWidgets('the numpad decimal key is the decimal mark in Vietnamese', (
      tester,
    ) async {
      for (final (currency, expression) in [('USD', '15.5'), ('VND', '155')]) {
        final controller = AmountInputController(currency: currency);
        addTearDown(controller.dispose);
        await _pump(tester, controller);
        await tester.tap(find.byType(AmountInput));
        await tester.pump();
        await _type(tester, '15');
        await tester.sendKeyEvent(
          LogicalKeyboardKey.numpadDecimal,
          character: '.',
        );
        await _type(tester, '5');
        expect(controller.expression, expression, reason: currency);
      }
    });

    testWidgets('holding Enter submits once', (tester) async {
      var submitted = 0;
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller, onSubmitted: () => submitted++);
      await tester.tap(find.byType(AmountInput));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      expect(submitted, 1);
    });

    testWidgets('Tab and Ctrl chords pass through the field', (tester) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await tester.tap(find.byType(AmountInput));
      await tester.pump();
      await _type(tester, '12');
      final field = Focus.of(
        tester.element(
          find.descendant(
            of: find.byType(AmountInput),
            matching: find.byType(GestureDetector),
          ),
        ),
      );
      expect(field.hasFocus, isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit5, character: '5');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(controller.expression, '12');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(field.hasFocus, isFalse);
      expect(FocusManager.instance.primaryFocus, isNotNull);
      expect(FocusManager.instance.primaryFocus, isNot(field));
      expect(controller.expression, '12');
    });

    testWidgets('without focus, typing does nothing', (tester) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      await _type(tester, '12');
      expect(controller.expression, '');
    });
  });

  group('screen readers', () {
    testWidgets('label, kind and value, in Vietnamese and English', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final (language, label, value) in [
        (
          AppLanguage.vi,
          'Số tiền, Chi',
          '350000 cộng 42000, bằng 392.000 đồng',
        ),
        (
          AppLanguage.en,
          'Amount, expense',
          '350000 plus 42000, equals 392,000 dong',
        ),
      ]) {
        final controller = AmountInputController(currency: 'VND');
        addTearDown(controller.dispose);
        await _pump(tester, controller, language: language);
        await _tapKeys(tester, '350K+42K');
        final data = _fieldSemantics(tester);
        expect(data.label, label);
        expect(data.value, value);
        expect(data.flagsCollection.isTextField, isTrue);
        final locale = isA<LocaleStringAttribute>().having(
          (attribute) => attribute.locale,
          'locale',
          Locale(language.code),
        );
        expect(data.attributedLabel.attributes, [locale]);
        expect(data.attributedValue.attributes, [locale]);
        expect(data.hasAction(SemanticsAction.setText), isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
      }
      handle.dispose();
    });

    testWidgets('neutral has no kind; negative, rounded and errors', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller, tone: AmountTone.neutral);
      expect(_fieldSemantics(tester).label, 'Số tiền');
      expect(_fieldSemantics(tester).value, '');
      expect(_fieldSemantics(tester).attributedValue.attributes, isEmpty);
      await _tapKeys(tester, '−25K');
      expect(_fieldSemantics(tester).value, 'âm 25000, bằng âm 25.000 đồng');
      controller.clear();
      await _tapKeys(tester, '100K÷3');
      expect(
        _fieldSemantics(tester).value,
        '100000 chia 3, bằng 33.333 đồng, đã làm tròn',
      );
      controller.clear();
      await _tapKeys(tester, '350K+');
      expect(
        _fieldSemantics(tester).value,
        '350000 cộng, Chưa xong — bỏ dấu + ở cuối hoặc gõ tiếp',
      );
      controller.clear();
      await _tapKeys(tester, '−');
      expect(
        _fieldSemantics(tester).value,
        'âm, Chưa xong — bỏ dấu − ở cuối hoặc gõ tiếp',
      );
      handle.dispose();
    });

    testWidgets('setting the text types it; "Xoá hết" clears', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      final field = find.semantics.byLabel('Số tiền, Chi');
      tester.semantics.setText(field, '12 000 + 3');
      await tester.pump();
      expect(controller.expression, '12000+3');
      controller.currency = 'USD';
      tester.semantics.setText(field, '15,5');
      await tester.pump();
      expect(controller.expression, '15.5');
      controller.currency = 'VND';
      tester.semantics.customAction(
        field,
        CustomSemanticsAction(label: vi.amountClearAll),
      );
      await tester.pump();
      expect(controller.expression, '');
      handle.dispose();
    });

    testWidgets('an error is announced 1 second after the last change', (
      tester,
    ) async {
      final controller = AmountInputController(currency: 'VND');
      addTearDown(controller.dispose);
      await _pump(tester, controller);
      tester.takeAnnouncements();
      await _tapKeys(tester, '350K+');
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeAnnouncements(), isEmpty);
      // Another key restarts the wait.
      await _tapKeys(tester, '×');
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeAnnouncements(), isEmpty);
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeAnnouncements(), [
        isAccessibilityAnnouncement('Chưa xong — bỏ dấu × ở cuối hoặc gõ tiếp'),
      ]);
      // A valid amount is never announced.
      await _tapKeys(tester, '2');
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeAnnouncements(), isEmpty);
    });
  });

  group('spokenAmountExpression', () {
    test('numbers as typed, operators in words', () {
      expect(
        spokenAmountExpression(en, '15.5×2÷4−1', AppLanguage.en),
        '15.5 times 2 divide 4 minus 1',
      );
      expect(
        spokenAmountExpression(vi, '15.5×2', AppLanguage.vi),
        '15,5 nhân 2',
      );
      expect(spokenAmountExpression(vi, '', AppLanguage.vi), '');
    });
  });

  testWidgets('amount-input states golden', (tester) async {
    setUpTestView(tester, size: const Size(360, 720));
    final controllers = [
      for (final expression in [
        '',
        '350000+42000',
        '−25000',
        '350000+',
        '100000÷3',
      ])
        AmountInputController(currency: 'VND')
          ..replaceText(expression, AppLanguage.vi),
    ];
    for (final controller in controllers) {
      addTearDown(controller.dispose);
    }
    await tester.pumpWidget(
      themedApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, controller) in controllers.indexed) ...[
                  if (index > 0) const SizedBox(height: 12),
                  AmountInput(
                    controller: controller,
                    language: AppLanguage.vi,
                    tone: AmountTone.expense,
                    autofocus: index == 1,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/amount_input_states.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
