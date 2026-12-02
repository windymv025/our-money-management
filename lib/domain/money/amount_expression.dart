import 'package:meta/meta.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';

// The calculator of the amount field (FR-16): what each key of the numeric
// keypad does to the typed expression, and what the expression is worth.
//
// An expression is a string of `0-9`, `.` (the decimal mark, the same in
// every language), and the operators `+`, `−` (U+2212), `×` and `÷`. It
// never holds a thousands separator. Numbers are read in the currency's
// minor unit and worked out as exact fractions of whole numbers, never a
// `double`.

/// The decimal mark of an expression, whatever the language.
const String expressionDecimalMark = '.';

/// An operator of an amount expression.
enum AmountOperator {
  /// Addition.
  plus('+'),

  /// Subtraction, or a negative number at the start.
  minus(minusSign),

  /// Multiplication.
  times('×'),

  /// Division.
  divide('÷');

  new(this.symbol);

  /// The character of the operator in an expression.
  final String symbol;

  /// The operator whose [symbol] is [character], or `null`.
  static AmountOperator? fromSymbol(String character) {
    for (final operator in values) {
      if (operator.symbol == character) return operator;
    }
    return null;
  }
}

/// A key of the numeric keypad.
enum AmountKey {
  /// 0.
  digit0,

  /// 1.
  digit1,

  /// 2.
  digit2,

  /// 3.
  digit3,

  /// 4.
  digit4,

  /// 5.
  digit5,

  /// 6.
  digit6,

  /// 7.
  digit7,

  /// 8.
  digit8,

  /// 9.
  digit9,

  /// `000`.
  tripleZero,

  /// The decimal mark, for a currency with decimals.
  decimal,

  /// `+`.
  plus,

  /// `−`.
  minus,

  /// `×`.
  times,

  /// `÷`.
  divide,

  /// ⌫, removes the last character.
  backspace;

  /// The digit of a digit key (0 to 9), or `null` for any other key.
  int? get digit => index <= digit9.index ? index : null;

  /// The operator of an operator key, or `null` for any other key.
  AmountOperator? get operator => switch (this) {
    plus => AmountOperator.plus,
    minus => AmountOperator.minus,
    times => AmountOperator.times,
    divide => AmountOperator.divide,
    _ => null,
  };

  /// The key of [digit], 0 to 9.
  static AmountKey ofDigit(int digit) => values[digit];
}

/// The number being typed: the part of [expression] after its last
/// operator (all of it when there is none).
String _currentNumber(String expression) {
  for (var i = expression.length - 1; i >= 0; i--) {
    if (AmountOperator.fromSymbol(expression[i]) != null) {
      return expression.substring(i + 1);
    }
  }
  return expression;
}

/// [expression] after pressing [key], for a currency with [minorDigits]
/// decimals.
///
/// - A digit replaces a number that is just `0`, otherwise is added.
/// - `000` turns an empty number or `0` into `0`, otherwise adds `000`.
/// - The decimal mark does nothing for a currency without decimals or a
///   number that already has one, starts an empty number as `0.`, and is
///   added otherwise.
/// - An operator starts an empty expression (even `+ × ÷`, so the field can
///   say why that is wrong), replaces an operator that ends the expression
///   (as Money Manager does, so `5×−3` cannot be typed), and is added
///   otherwise.
/// - ⌫ removes the last character.
String pressAmountKey(
  String expression,
  AmountKey key, {
  required int minorDigits,
}) {
  final current = _currentNumber(expression);
  final before = expression.substring(0, expression.length - current.length);
  final digit = key.digit;
  if (digit != null) {
    return current == '0' ? '$before$digit' : '$expression$digit';
  }
  final operator = key.operator;
  if (operator != null) {
    if (expression.isEmpty) return operator.symbol;
    final last = expression[expression.length - 1];
    if (AmountOperator.fromSymbol(last) != null) {
      return '${expression.substring(0, expression.length - 1)}'
          '${operator.symbol}';
    }
    return '$expression${operator.symbol}';
  }
  return switch (key) {
    AmountKey.tripleZero =>
      current.isEmpty || current == '0' ? '${before}0' : '${expression}000',
    AmountKey.decimal =>
      minorDigits == 0 || current.contains(expressionDecimalMark)
          ? expression
          : current.isEmpty
          ? '${expression}0$expressionDecimalMark'
          : '$expression$expressionDecimalMark',
    AmountKey.backspace =>
      expression.isEmpty
          ? expression
          : expression.substring(0, expression.length - 1),
    _ => expression,
  };
}

/// What a valid expression is worth: [money], and whether the exact value
/// had to be [rounded] to the minor unit.
@immutable
final class AmountValue {
  /// Creates the value [money], [rounded] or not.
  const new(this.money, {this.rounded = false});

  /// The amount, in the currency of the expression.
  final Money money;

  /// Whether the exact value had more decimals than the currency and was
  /// rounded half to even.
  final bool rounded;

  @override
  bool operator ==(Object other) =>
      other is AmountValue && other.money == money && other.rounded == rounded;

  @override
  int get hashCode => Object.hash(money, rounded);

  @override
  String toString() => 'AmountValue($money${rounded ? ', rounded' : ''})';
}

/// Why an expression is not an amount.
@immutable
sealed class AmountExpressionError {
  const new();

  /// Nothing is typed.
  const factory empty() = EmptyAmountExpression;

  /// The expression starts with [operator] (`+`, `×` or `÷`).
  const factory startsWithOperator(AmountOperator operator) =
      AmountStartsWithOperator;

  /// The expression ends with [operator].
  const factory incomplete(AmountOperator operator) =
      IncompleteAmountExpression;

  /// A number has more decimals than the currency.
  const factory tooManyFractionDigits() = AmountTooManyFractionDigits;

  /// A number is divided by zero.
  const factory divideByZero() = AmountDivideByZero;

  /// The result is beyond [maxMinorAmount] minor units, either way.
  const factory tooLarge() = AmountTooLarge;

  /// The result is zero and zero is not allowed.
  const factory zero() = ZeroAmount;

  /// Anything else that is not an expression.
  const factory invalid() = InvalidAmountExpression;
}

/// See [AmountExpressionError.empty].
final class EmptyAmountExpression extends AmountExpressionError {
  /// Creates the error.
  const new();

  @override
  bool operator ==(Object other) => other is EmptyAmountExpression;

  @override
  int get hashCode => (EmptyAmountExpression).hashCode;

  @override
  String toString() => 'AmountExpressionError.empty';
}

/// See [AmountExpressionError.startsWithOperator].
final class AmountStartsWithOperator extends AmountExpressionError {
  /// Creates the error for [operator].
  const new(this.operator);

  /// The operator at the start.
  final AmountOperator operator;

  @override
  bool operator ==(Object other) =>
      other is AmountStartsWithOperator && other.operator == operator;

  @override
  int get hashCode => Object.hash(AmountStartsWithOperator, operator);

  @override
  String toString() =>
      'AmountExpressionError.startsWithOperator(${operator.symbol})';
}

/// See [AmountExpressionError.incomplete].
final class IncompleteAmountExpression extends AmountExpressionError {
  /// Creates the error for [operator].
  const new(this.operator);

  /// The operator at the end.
  final AmountOperator operator;

  @override
  bool operator ==(Object other) =>
      other is IncompleteAmountExpression && other.operator == operator;

  @override
  int get hashCode => Object.hash(IncompleteAmountExpression, operator);

  @override
  String toString() => 'AmountExpressionError.incomplete(${operator.symbol})';
}

/// See [AmountExpressionError.tooManyFractionDigits].
final class AmountTooManyFractionDigits extends AmountExpressionError {
  /// Creates the error.
  const new();

  @override
  bool operator ==(Object other) => other is AmountTooManyFractionDigits;

  @override
  int get hashCode => (AmountTooManyFractionDigits).hashCode;

  @override
  String toString() => 'AmountExpressionError.tooManyFractionDigits';
}

/// See [AmountExpressionError.divideByZero].
final class AmountDivideByZero extends AmountExpressionError {
  /// Creates the error.
  const new();

  @override
  bool operator ==(Object other) => other is AmountDivideByZero;

  @override
  int get hashCode => (AmountDivideByZero).hashCode;

  @override
  String toString() => 'AmountExpressionError.divideByZero';
}

/// See [AmountExpressionError.tooLarge].
final class AmountTooLarge extends AmountExpressionError {
  /// Creates the error.
  const new();

  @override
  bool operator ==(Object other) => other is AmountTooLarge;

  @override
  int get hashCode => (AmountTooLarge).hashCode;

  @override
  String toString() => 'AmountExpressionError.tooLarge';
}

/// See [AmountExpressionError.zero].
final class ZeroAmount extends AmountExpressionError {
  /// Creates the error.
  const new();

  @override
  bool operator ==(Object other) => other is ZeroAmount;

  @override
  int get hashCode => (ZeroAmount).hashCode;

  @override
  String toString() => 'AmountExpressionError.zero';
}

/// See [AmountExpressionError.invalid].
final class InvalidAmountExpression extends AmountExpressionError {
  /// Creates the error.
  const new();

  @override
  bool operator ==(Object other) => other is InvalidAmountExpression;

  @override
  int get hashCode => (InvalidAmountExpression).hashCode;

  @override
  String toString() => 'AmountExpressionError.invalid';
}

/// An exact value: [numerator] / [denominator] minor units, [denominator]
/// > 0.
@immutable
final class _Fraction {
  const new(this.numerator, this.denominator);

  final BigInt numerator;
  final BigInt denominator;

  _Fraction plus(_Fraction other) => _Fraction(
    numerator * other.denominator + other.numerator * denominator,
    denominator * other.denominator,
  ).reduced();

  _Fraction minus(_Fraction other) => _Fraction(
    numerator * other.denominator - other.numerator * denominator,
    denominator * other.denominator,
  ).reduced();

  _Fraction reduced() {
    final divisor = numerator.gcd(denominator);
    if (divisor <= BigInt.one) return this;
    return _Fraction(numerator ~/ divisor, denominator ~/ divisor);
  }
}

final RegExp _number = RegExp(r'^[0-9]+(\.[0-9]*)?$');

/// Works out [expression] as an amount of [currency] (FR-16).
///
/// `×` and `÷` come before `+` and `−`, each from left to right, and a `−`
/// at the start makes the first number negative. The value is exact in the
/// minor unit of [currency]; only the final result is rounded to it, half to
/// even as `convertMoney` does (AD-10), and then [AmountValue.rounded] is
/// true.
///
/// The errors, checked in this order: nothing typed is
/// [AmountExpressionError.empty]; `+ × ÷` at the start is
/// [AmountExpressionError.startsWithOperator]; an operator at the end (`−`
/// alone too) is [AmountExpressionError.incomplete]; a number with more
/// decimals than [currency] is [AmountExpressionError.tooManyFractionDigits];
/// a division by a zero number is [AmountExpressionError.divideByZero]; a
/// result beyond [maxMinorAmount] is [AmountExpressionError.tooLarge]; a zero
/// result without [allowZero] is [AmountExpressionError.zero]; any other
/// text is [AmountExpressionError.invalid].
Result<AmountValue, AmountExpressionError> evaluateAmountExpression(
  String expression,
  String currency, {
  bool allowZero = false,
}) {
  if (expression.isEmpty) return const Err(AmountExpressionError.empty());
  final first = AmountOperator.fromSymbol(expression[0]);
  if (first != null && first != AmountOperator.minus) {
    return Err(AmountExpressionError.startsWithOperator(first));
  }
  final last = AmountOperator.fromSymbol(expression[expression.length - 1]);
  if (last != null) return Err(AmountExpressionError.incomplete(last));

  // Splits into numbers and the operators between them.
  final negative = first == AmountOperator.minus;
  final numbers = <String>[];
  final operators = <AmountOperator>[];
  final buffer = StringBuffer();
  for (var i = negative ? 1 : 0; i < expression.length; i++) {
    final operator = AmountOperator.fromSymbol(expression[i]);
    if (operator == null) {
      buffer.write(expression[i]);
      continue;
    }
    numbers.add(buffer.toString());
    buffer.clear();
    operators.add(operator);
  }
  numbers.add(buffer.toString());
  if (!numbers.every(_number.hasMatch)) {
    return const Err(AmountExpressionError.invalid());
  }

  final digits = minorDigitsOf(currency);
  final unit = BigInt.from(10).pow(digits);
  final minors = <BigInt>[];
  for (final number in numbers) {
    final parts = number.split(expressionDecimalMark);
    final fraction = parts.length == 2 ? parts[1] : '';
    if (fraction.length > digits) {
      return const Err(AmountExpressionError.tooManyFractionDigits());
    }
    minors.add(BigInt.parse('${parts[0]}${fraction.padRight(digits, '0')}'));
  }
  if (negative) minors[0] = -minors[0];

  // Sums the terms; each term is a run of × and ÷ from left to right.
  var total = _Fraction(BigInt.zero, BigInt.one);
  var term = _Fraction(minors[0], BigInt.one);
  var termOperator = AmountOperator.plus;
  for (var i = 0; i < operators.length; i++) {
    final operator = operators[i];
    final next = minors[i + 1];
    switch (operator) {
      case AmountOperator.times:
        // a/u × b/u major units = a·b/u minor units.
        term = _Fraction(
          term.numerator * next,
          term.denominator * unit,
        ).reduced();
      case AmountOperator.divide:
        // (a/u) ÷ (b/u) major units = a·u/b minor units.
        if (next == BigInt.zero) {
          return const Err(AmountExpressionError.divideByZero());
        }
        // Only the first number can be negative, so `next` is positive.
        term = _Fraction(
          term.numerator * unit,
          term.denominator * next,
        ).reduced();
      case AmountOperator.plus || AmountOperator.minus:
        total = termOperator == AmountOperator.plus
            ? total.plus(term)
            : total.minus(term);
        term = _Fraction(next, BigInt.one);
        termOperator = operator;
    }
  }
  total = termOperator == AmountOperator.plus
      ? total.plus(term)
      : total.minus(term);

  final result = _divideHalfEven(total.numerator, total.denominator);
  final rounded = total.numerator.remainder(total.denominator) != BigInt.zero;
  if (result.abs() > BigInt.from(maxMinorAmount)) {
    return const Err(AmountExpressionError.tooLarge());
  }
  if (result == BigInt.zero && !allowZero) {
    return const Err(AmountExpressionError.zero());
  }
  return Ok(AmountValue(Money(result.toInt(), currency), rounded: rounded));
}

/// [numerator] / [denominator] rounded half to even; [denominator] > 0.
BigInt _divideHalfEven(BigInt numerator, BigInt denominator) {
  // `~/` rounds toward zero; the remainder has the sign of the numerator.
  final quotient = numerator ~/ denominator;
  final twiceRemainder = numerator.remainder(denominator).abs() * BigInt.two;
  final roundAway =
      twiceRemainder > denominator ||
      (twiceRemainder == denominator && quotient.isOdd);
  if (!roundAway) return quotient;
  return numerator.isNegative ? quotient - BigInt.one : quotient + BigInt.one;
}

/// The expression that [money] is worth, to fill the amount field when a
/// saved amount is edited: `""` for 0, a `−` at the start for a negative
/// amount, and every decimal of the currency (`150050` USD is `1500.50`).
String amountExpressionOf(Money money) {
  if (money.minor == 0) return '';
  final digits = minorDigitsOf(money.currency);
  final text = money.minor.abs().toString().padLeft(digits + 1, '0');
  final whole = text.substring(0, text.length - digits);
  final number = digits == 0
      ? whole
      : '$whole$expressionDecimalMark${text.substring(whole.length)}';
  return money.minor < 0 ? '$minusSign$number' : number;
}
