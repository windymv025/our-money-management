import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';

/// [keys] pressed in turn from [start], for a currency with [minorDigits]
/// decimals.
String press(List<AmountKey> keys, {String start = '', int minorDigits = 0}) {
  var expression = start;
  for (final key in keys) {
    expression = pressAmountKey(expression, key, minorDigits: minorDigits);
  }
  return expression;
}

/// The keys of [text]: digits, `.`, the operators, `K` for `000` and `<`
/// for ⌫.
List<AmountKey> keys(String text) => [
  for (final character in text.split(''))
    switch (character) {
      'K' => AmountKey.tripleZero,
      '.' => AmountKey.decimal,
      '+' => AmountKey.plus,
      '−' => AmountKey.minus,
      '×' => AmountKey.times,
      '÷' => AmountKey.divide,
      '<' => AmountKey.backspace,
      _ => AmountKey.ofDigit(int.parse(character)),
    },
];

Result<AmountValue, AmountExpressionError> vnd(
  String expression, {
  bool allowZero = false,
}) => evaluateAmountExpression(expression, 'VND', allowZero: allowZero);

Result<AmountValue, AmountExpressionError> ok(
  int minor, {
  bool rounded = false,
}) => Ok(AmountValue(Money(minor, 'VND'), rounded: rounded));

void main() {
  group('pressAmountKey', () {
    test('UJ-2: 3 5 0 000 + 4 2 000', () {
      expect(press(keys('350K+42K')), '350000+42000');
    });

    test('a digit replaces a lone 0, otherwise is added', () {
      expect(press(keys('05')), '5');
      expect(press(keys('00')), '0');
      expect(press(keys('50')), '50');
      expect(press(keys('5+05')), '5+5');
    });

    test('000 on an empty number or 0 gives 0, otherwise adds 000', () {
      expect(press(keys('K')), '0');
      expect(press(keys('0K')), '0');
      expect(press(keys('5K')), '5000');
      expect(press(keys('5+K')), '5+0');
      expect(press(keys('5+KK')), '5+0');
    });

    test('the decimal mark', () {
      // Nothing for a currency without decimals.
      expect(press(keys('15.5')), '155');
      // Starts an empty number as 0., once per number.
      expect(press(keys('.5'), minorDigits: 2), '0.5');
      expect(press(keys('15.5.'), minorDigits: 2), '15.5');
      expect(press(keys('15.5×2'), minorDigits: 2), '15.5×2');
      expect(press(keys('1.5+.2'), minorDigits: 2), '1.5+0.2');
      // 0. is not a lone 0.
      expect(press(keys('.05'), minorDigits: 2), '0.05');
    });

    test('an operator starts an empty expression, even + × ÷', () {
      expect(press(keys('×')), '×');
      expect(press(keys('×5')), '×5');
      expect(press(keys('−')), '−');
      expect(press(keys('+')), '+');
    });

    test('an operator replaces the one before it (Money Manager)', () {
      expect(press(keys('5000+×')), '5000×');
      expect(press(keys('5×−3')), '5−3');
      expect(press(keys('−+')), '+');
    });

    test('⌫ removes the last character, nothing when empty', () {
      expect(press(keys('350+<')), '350');
      expect(press(keys('350<<<<')), '');
      expect(press(keys('<')), '');
    });
  });

  group('evaluateAmountExpression', () {
    test('adds: 350000+42000 is 392000', () {
      expect(vnd('350000+42000'), ok(392000));
    });

    test('× and ÷ before + and −, from left to right', () {
      expect(vnd('1000+2000×3'), ok(7000));
      expect(vnd('9000÷3−1000'), ok(2000));
      expect(vnd('100−20−30'), ok(50));
      expect(vnd('1200÷2÷3'), ok(200));
      expect(vnd('2×3+4×5'), ok(26));
    });

    test('a − at the start is a negative number', () {
      expect(vnd('−25000'), ok(-25000));
      expect(vnd('−5×3+2'), ok(-13));
      expect(vnd('−25000+5000'), ok(-20000));
    });

    test('rounds only the final result, half to even', () {
      expect(vnd('100000÷3'), ok(33333, rounded: true));
      expect(vnd('5÷2'), ok(2, rounded: true));
      expect(vnd('7÷2'), ok(4, rounded: true));
      expect(vnd('−5÷2'), ok(-2, rounded: true));
      expect(vnd('−7÷2'), ok(-4, rounded: true));
      // Exact: 1/3 × 3 is 1, not 0.333… × 3.
      expect(vnd('1÷3×3'), ok(1));
      expect(vnd('10÷4×2'), ok(5));
    });

    test('USD: decimals, × and ÷ in the minor unit', () {
      expect(
        evaluateAmountExpression('15.5×2', 'USD'),
        const Ok<AmountValue, AmountExpressionError>(
          AmountValue(Money(3100, 'USD')),
        ),
      );
      expect(
        evaluateAmountExpression('10÷3', 'USD'),
        const Ok<AmountValue, AmountExpressionError>(
          AmountValue(Money(333, 'USD'), rounded: true),
        ),
      );
      expect(
        evaluateAmountExpression('0.05+1.', 'USD'),
        const Ok<AmountValue, AmountExpressionError>(
          AmountValue(Money(105, 'USD')),
        ),
      );
      expect(
        evaluateAmountExpression('0.5×0.5', 'USD'),
        const Ok<AmountValue, AmountExpressionError>(
          AmountValue(Money(25, 'USD')),
        ),
      );
    });

    test('errors, in their order', () {
      expect(
        vnd(''),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.empty(),
        ),
      );
      expect(
        vnd('×5'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.startsWithOperator(AmountOperator.times),
        ),
      );
      expect(
        vnd('+'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.startsWithOperator(AmountOperator.plus),
        ),
      );
      expect(
        vnd('5000×'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.incomplete(AmountOperator.times),
        ),
      );
      expect(
        vnd('−'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.incomplete(AmountOperator.minus),
        ),
      );
      expect(
        evaluateAmountExpression('1.505', 'USD'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.tooManyFractionDigits(),
        ),
      );
      expect(
        vnd('1.5'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.tooManyFractionDigits(),
        ),
      );
      expect(
        vnd('500000÷0'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.divideByZero(),
        ),
      );
      expect(
        vnd('5÷000+1'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.divideByZero(),
        ),
      );
      expect(
        vnd('${maxMinorAmount + 1}'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.tooLarge(),
        ),
      );
      expect(
        vnd('$minusSign${maxMinorAmount + 1}'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.tooLarge(),
        ),
      );
      expect(
        vnd('5000−5000'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.zero(),
        ),
      );
      expect(
        vnd('1÷3'),
        const Err<AmountValue, AmountExpressionError>(
          AmountExpressionError.zero(),
        ),
      );
      for (final text in ['5×−3', '12a', '1 2', '.5', '5++3', '1,5']) {
        expect(
          vnd(text),
          const Err<AmountValue, AmountExpressionError>(
            AmountExpressionError.invalid(),
          ),
          reason: text,
        );
      }
    });

    test('the largest amount and zero when allowed', () {
      expect(vnd('$maxMinorAmount'), ok(maxMinorAmount));
      expect(vnd('$maxMinorAmount×2÷2'), ok(maxMinorAmount));
      expect(vnd('5000−5000', allowZero: true), ok(0));
      expect(vnd('0', allowZero: true), ok(0));
    });
  });

  group('amountExpressionOf', () {
    test('0 is empty, a negative amount starts with −', () {
      expect(amountExpressionOf(const Money(0, 'VND')), '');
      expect(amountExpressionOf(const Money(392000, 'VND')), '392000');
      expect(amountExpressionOf(const Money(-25000, 'VND')), '−25000');
    });

    test('every decimal of the currency', () {
      expect(amountExpressionOf(const Money(150050, 'USD')), '1500.50');
      expect(amountExpressionOf(const Money(150000, 'USD')), '1500.00');
      expect(amountExpressionOf(const Money(5, 'EUR')), '0.05');
      expect(amountExpressionOf(const Money(-5, 'EUR')), '−0.05');
    });

    test('round trip through evaluateAmountExpression', () {
      for (final money in const [
        Money(392000, 'VND'),
        Money(-25000, 'VND'),
        Money(150050, 'USD'),
        Money(-5, 'EUR'),
        Money(maxMinorAmount, 'VND'),
        Money(-maxMinorAmount, 'USD'),
      ]) {
        expect(
          evaluateAmountExpression(amountExpressionOf(money), money.currency),
          Ok<AmountValue, AmountExpressionError>(AmountValue(money)),
          reason: '$money',
        );
      }
    });
  });

  test('keys know their digit and operator', () {
    expect(AmountKey.digit7.digit, 7);
    expect(AmountKey.plus.digit, isNull);
    expect(AmountKey.divide.operator, AmountOperator.divide);
    expect(AmountKey.digit0.operator, isNull);
    expect(AmountOperator.fromSymbol('−'), AmountOperator.minus);
    expect(AmountOperator.fromSymbol('-'), isNull);
  });
}
