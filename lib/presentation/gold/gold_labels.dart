import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

// Texts of gold units, gold types and gold quantities (Story 16.2).

/// The name of [unit] in a unit choice: "Chỉ", "Lượng (cây)", "Gram".
String goldUnitName(AppLocalizations l10n, GoldUnit unit) => switch (unit) {
  GoldUnit.chi => l10n.goldUnitChi,
  GoldUnit.luong => l10n.goldUnitLuong,
  GoldUnit.gram => l10n.goldUnitGram,
};

/// [unit] as a screen reader says it after a quantity: "chỉ", "lượng", "gam".
String goldUnitSpoken(AppLocalizations l10n, GoldUnit unit) => switch (unit) {
  GoldUnit.chi => l10n.goldUnitSpokenChi,
  GoldUnit.luong => l10n.goldUnitSpokenLuong,
  GoldUnit.gram => l10n.goldUnitSpokenGram,
};

/// A gold [quantity] as a screen reader says it: "12,5 chỉ" (the unit by
/// name, never the code of the gold type).
String spokenGoldQuantity(
  AppLocalizations l10n,
  AppLanguage language,
  Money quantity,
) {
  final unit = goldUnitOfCode(quantity.currency);
  final number = formatMoneyNumber(
    Money(quantity.minor.abs(), quantity.currency),
    language,
    trimZeroFraction: true,
  );
  final text = unit == null ? number : '$number ${goldUnitSpoken(l10n, unit)}';
  return quantity.minor < 0 ? l10n.amountSpokenNegative(text) : text;
}

/// A gold [quantity] as a short line reads: the digits without trailing
/// zeros and the unit, such as "1,25 lượng" or "46,88 g".
String goldQuantityLine(Money quantity, AppLanguage language) {
  final unit = goldUnitOfCode(quantity.currency);
  final digits = goldQuantityText(quantity, language);
  final number = digits.isEmpty ? '0' : digits;
  return unit == null ? number : '$number ${goldUnitSymbol(unit, language)}';
}

/// The line under the quantity of an income or expense in gold: the gold
/// type and the value at the price stored with the transaction, such as
/// "SJC miếng · ≈ 17.040.000 ₫"; the type alone, or `null`, when there is
/// nothing to show.
String? goldTransactionLine(
  AppLocalizations l10n,
  AppLanguage language,
  Transaction transaction,
  GoldType? type,
  String? mainCurrency,
) {
  final rate = switch (transaction) {
    Income(:final fxToMain) || Expense(:final fxToMain) => fxToMain,
    _ => null,
  };
  final amount = transaction.amount;
  final value = rate == null || mainCurrency == null
      ? null
      : switch (convertMoney(
          Money(amount.minor.abs(), amount.currency),
          rate: rate,
          toCurrency: mainCurrency,
        )) {
          Ok(:final value) => value,
          _ => null,
        };
  final parts = [
    ?type?.label,
    if (value != null) l10n.goldRowValue(formatMoney(value, language)),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// The name of [type] in a list: its label, with "(riêng)" for a private
/// one.
String goldTypeName(AppLocalizations l10n, GoldType type) =>
    type.visibility is PrivateGoldType
    ? l10n.goldPickerPrivateSuffix(type.label)
    : type.label;

/// What a gold [quantity] is worth in [mainCurrency] at the price of [type];
/// `null` when there is no type or no usable price.
Money? goldValueOf(Money quantity, GoldType? type, String mainCurrency) {
  if (type == null) return null;
  return switch (valueOfGold(quantity, type, mainCurrency)) {
    Ok(:final value) => value,
    _ => null,
  };
}

/// What a gold [quantity] is worth in [mainCurrency] at the price of [type],
/// as "≈ 106.500.000 ₫"; `null` when there is no type or no usable price.
String? goldValueText(
  AppLocalizations l10n,
  AppLanguage language,
  Money quantity,
  GoldType? type,
  String mainCurrency,
) {
  final value = goldValueOf(quantity, type, mainCurrency);
  return value == null ? null : l10n.goldRowValue(formatMoney(value, language));
}
