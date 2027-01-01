import 'package:flutter/foundation.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';

/// The decimal mark the user types and sees in [language]: `,` in
/// Vietnamese, `.` in English (FR-45).
String decimalMarkOf(AppLanguage language) => switch (language) {
  AppLanguage.vi => ',',
  AppLanguage.en => '.',
};

/// The key a typed [character] stands for in [language], or `null` when it
/// stands for none and is skipped: digits; `+`; `-` and `−`; `*`, `x`, `X`
/// and `×`; `/` and `÷`; the decimal mark of [language] ([decimalMarkOf]).
///
/// The other mark, spaces and any other character are skipped, so a
/// thousands separator never changes a VND amount: `20.000` and `20,000`
/// are both 20000 (FR-45).
AmountKey? amountKeyForCharacter(String character, AppLanguage language) {
  if (character.length == 1) {
    final code = character.codeUnitAt(0) - 0x30;
    if (code >= 0 && code <= 9) return AmountKey.ofDigit(code);
  }
  if (character == decimalMarkOf(language)) return AmountKey.decimal;
  return switch (character) {
    '+' => AmountKey.plus,
    '-' || '−' => AmountKey.minus,
    '*' || 'x' || 'X' || '×' => AmountKey.times,
    '/' || '÷' => AmountKey.divide,
    _ => null,
  };
}

/// The state of an amount field and its numeric keypad: the typed
/// [expression] and what it is worth ([evaluation]) in [currency].
///
/// The keypad and the field share one controller; both only change the
/// expression through [press], [clear] and [replaceText].
class AmountInputController extends ChangeNotifier {
  /// Creates the controller for [currency], filled with [initial] when it
  /// is given (an amount being edited).
  new({required this._currency, this._allowZero = false, Money? initial})
    : _expression = initial == null ? '' : amountExpressionOf(initial) {
    _evaluate();
  }

  String _currency;
  bool _allowZero;
  String _expression;
  late Result<AmountValue, AmountExpressionError> _evaluation;

  /// The ISO 4217 code of the amount. Changing it keeps the expression and
  /// works it out again.
  String get currency => _currency;
  set currency(String value) {
    if (value == _currency) return;
    _currency = value;
    _changed();
  }

  /// Whether zero is a valid amount (the actual balance of a balance
  /// adjustment).
  bool get allowZero => _allowZero;
  set allowZero(bool value) {
    if (value == _allowZero) return;
    _allowZero = value;
    _changed();
  }

  /// The typed expression ([evaluateAmountExpression]).
  String get expression => _expression;

  /// What [expression] is worth, or why it is not an amount.
  Result<AmountValue, AmountExpressionError> get evaluation => _evaluation;

  /// Presses [key] ([pressAmountKey]).
  void press(AmountKey key) {
    _setExpression(
      pressAmountKey(_expression, key, minorDigits: minorDigitsOf(_currency)),
    );
  }

  /// Replaces the expression with [money], an amount in [currency].
  void setMoney(Money money) => _setExpression(amountExpressionOf(money));

  /// Empties the expression.
  void clear() => _setExpression('');

  /// Replaces the expression with [text] typed in [language], as if each
  /// character were pressed in turn ([amountKeyForCharacter]); characters
  /// that stand for no key are skipped. Used when a screen reader sets the
  /// text of the field.
  void replaceText(String text, AppLanguage language) {
    final minorDigits = minorDigitsOf(_currency);
    var expression = '';
    for (final rune in text.runes) {
      final key = amountKeyForCharacter(String.fromCharCode(rune), language);
      if (key != null) {
        expression = pressAmountKey(expression, key, minorDigits: minorDigits);
      }
    }
    _setExpression(expression);
  }

  void _setExpression(String value) {
    if (value == _expression) return;
    _expression = value;
    _changed();
  }

  void _evaluate() {
    _evaluation = evaluateAmountExpression(
      _expression,
      _currency,
      allowZero: _allowZero,
    );
  }

  void _changed() {
    _evaluate();
    notifyListeners();
  }
}
