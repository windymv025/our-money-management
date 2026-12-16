import 'package:intl/intl.dart';
import 'package:meta/meta.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';

/// The largest amount, in minor units, that the app accepts: 2^53 − 1, the
/// largest whole number a web `double` holds exactly.
const int maxMinorAmount = 9007199254740991;

/// The minus sign of formatted amounts (U+2212), wider than a hyphen.
const String minusSign = '−';

const String _noBreakSpace = ' ';

/// The app's own symbol for [currency]: `₫`, `US$`, `€`, or the code itself
/// for any other currency. The same in every language, so a dollar amount
/// never reads as a đồng amount. A gold code (AD-31) gives the short
/// Vietnamese name of its unit (`chỉ`, `lượng`, `g`); [formatMoney] uses the
/// language of the reader instead.
String currencySymbolOf(String currency) => switch (currency) {
  'VND' => '₫',
  'USD' => r'US$',
  'EUR' => '€',
  _ when currency.startsWith('XAU-') => switch (parseCurrencyCode(currency)) {
    Ok(value: GoldCurrencyCode(:final unit)) => _goldSymbol(unit, true),
    _ => currency,
  },
  _ => currency,
};

String _goldSymbol(GoldUnit unit, bool vietnamese) => switch (unit) {
  GoldUnit.chi => vietnamese ? 'chỉ' : 'chi',
  GoldUnit.luong => vietnamese ? 'lượng' : 'luong',
  GoldUnit.gram => 'g',
};

/// The `intl` locale of the digit grouping of [language]. Number symbols
/// are built into `intl`, so nothing needs to be initialized.
String _numberLocale(AppLanguage language) => switch (language) {
  AppLanguage.vi => 'vi',
  AppLanguage.en => 'en_US',
};

final Map<AppLanguage, NumberFormat> _numberFormats = {};

NumberFormat _numberFormatOf(AppLanguage language) =>
    _numberFormats[language] ??= NumberFormat.decimalPattern(
      _numberLocale(language),
    );

/// The cached number format of [language]; two calls give the same object.
@visibleForTesting
NumberFormat numberFormatOfForTest(AppLanguage language) =>
    _numberFormatOf(language);

int _powerOfTen(int digits) {
  var result = 1;
  for (var i = 0; i < digits; i++) {
    result *= 10;
  }
  return result;
}

/// The number of [money] as the user reads it in [language], without sign
/// or symbol: the absolute value, grouped by thousands, with as many
/// decimals as the currency has ([minorDigitsOf]).
///
/// - Vietnamese: `20.000`, `1.500,50`;
/// - English: `20,000`, `1,500.50`.
///
/// With [trimZeroFraction], a fraction of only zeros is left out (`1.500`
/// rather than `1.500,00`), as screen readers say it. Only whole numbers are
/// used, never a `double`.
String formatMoneyNumber(
  Money money,
  AppLanguage language, {
  bool trimZeroFraction = false,
}) {
  final digits = minorDigitsOf(money.currency);
  final format = _numberFormatOf(language);
  final unit = _powerOfTen(digits);
  final amount = money.minor.abs();
  final whole = format.format(amount ~/ unit);
  final fraction = amount % unit;
  if (digits == 0 || (trimZeroFraction && fraction == 0)) return whole;
  return '$whole${format.symbols.DECIMAL_SEP}'
      '${fraction.toString().padLeft(digits, '0')}';
}

/// [money] as the user reads it in [language] (FR-45), whatever the main
/// currency of the household:
///
/// - Vietnamese: `20.000 ₫`, `1.500,50 US$`, `−50,00 US$` (a no-break space
///   before the symbol);
/// - English: `₫20,000`, `US$1,500.50`, `−US$50.00`.
///
/// The number comes from [formatMoneyNumber], the symbol from
/// [currencySymbolOf], and a negative amount starts with [minusSign]. Only
/// whole numbers are used, never a `double`.
String formatMoney(Money money, AppLanguage language) {
  final number = formatMoneyNumber(money, language);
  if (money.currency.startsWith('XAU-')) {
    final parsed = parseCurrencyCode(money.currency);
    if (parsed case Ok(value: GoldCurrencyCode(:final unit))) {
      // A quantity of gold reads `12,5 chỉ` in both languages.
      final text =
          '$number$_noBreakSpace'
          '${_goldSymbol(unit, language == AppLanguage.vi)}';
      return money.minor < 0 ? '$minusSign$text' : text;
    }
  }
  final symbol = currencySymbolOf(money.currency);
  final body = switch (language) {
    AppLanguage.vi => '$number$_noBreakSpace$symbol',
    // A bare currency code needs a space before the digits, as `intl` does:
    // `JPY 1,000.00`, never `JPY1,000.00`.
    AppLanguage.en =>
      symbol == money.currency
          ? '$symbol$_noBreakSpace$number'
          : '$symbol$number',
  };
  return money.minor < 0 ? '$minusSign$body' : body;
}

/// Why typed text is not an amount, so the amount field can tell the user
/// what to fix.
enum AmountInputError {
  /// Nothing but spaces was typed.
  empty,

  /// The text has a character or a mark where an amount cannot have one.
  invalid,

  /// The text has more decimals than the currency has.
  tooManyFractionDigits,

  /// The amount is larger than [maxMinorAmount] minor units.
  tooLarge,
}

final RegExp _spaces = RegExp(r'[\s   ]');
final RegExp _digitsAndMarks = RegExp(r'^[0-9.,]*$');
final RegExp _anyDigit = RegExp('[0-9]');
final RegExp _bothMarks = RegExp('[.,]');

/// Reads [text] typed in [language] as an amount of [currency].
///
/// - Spaces (no-break spaces too) are ignored; one `-` or `−` may start the
///   text for a negative amount.
/// - A currency without decimals (VND) takes both `.` and `,` as thousands
///   separators: `20.000`, `20,000` and `20 000` are all 20000.
/// - A currency with decimals takes `,` as the decimal mark in Vietnamese and
///   `.` in English, and the other mark as a thousands separator. More than
///   one decimal mark is [AmountInputError.invalid]; more decimals than the
///   currency has is [AmountInputError.tooManyFractionDigits].
/// - Nothing typed is [AmountInputError.empty], any other character
///   [AmountInputError.invalid], and more than [maxMinorAmount] minor units
///   [AmountInputError.tooLarge].
Result<Money, AmountInputError> parseMoneyInput(
  String text,
  String currency,
  AppLanguage language,
) {
  var rest = text.replaceAll(_spaces, '');
  if (rest.isEmpty) return const Err(AmountInputError.empty);
  final negative = rest.startsWith('-') || rest.startsWith(minusSign);
  if (negative) rest = rest.substring(1);
  if (!_digitsAndMarks.hasMatch(rest) || !rest.contains(_anyDigit)) {
    return const Err(AmountInputError.invalid);
  }
  final digits = minorDigitsOf(currency);
  final String wholePart;
  var fractionPart = '';
  if (digits == 0) {
    wholePart = rest.replaceAll(_bothMarks, '');
  } else {
    final decimalMark = language == AppLanguage.vi ? ',' : '.';
    final groupMark = language == AppLanguage.vi ? '.' : ',';
    final parts = rest.split(decimalMark);
    if (parts.length > 2) return const Err(AmountInputError.invalid);
    wholePart = parts.first.replaceAll(groupMark, '');
    if (parts.length == 2) {
      fractionPart = parts[1];
      if (fractionPart.contains(groupMark)) {
        return const Err(AmountInputError.invalid);
      }
      if (fractionPart.length > digits) {
        return const Err(AmountInputError.tooManyFractionDigits);
      }
    }
  }
  final minor = BigInt.parse(
    '${wholePart.isEmpty ? '0' : wholePart}'
    '${fractionPart.padRight(digits, '0')}',
  );
  if (minor > BigInt.from(maxMinorAmount)) {
    return const Err(AmountInputError.tooLarge);
  }
  final value = minor.toInt();
  return Ok(Money(negative ? -value : value, currency));
}
