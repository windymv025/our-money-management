import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';

/// [money] as a screen reader says it in [language]: the number
/// ([formatMoneyNumber], without a fraction of only zeros) and the name of
/// the currency ("392.000 đồng", "1,500.50 US dollars"; a currency without
/// a name keeps its code), with "âm" / "minus" first when it is negative.
String spokenMoney(AppLocalizations l10n, AppLanguage language, Money money) {
  final number = formatMoneyNumber(money, language, trimZeroFraction: true);
  final goldUnit = goldUnitOfCode(money.currency);
  final text = switch (money.currency) {
    _ when goldUnit != null => l10n.moneySpokenOther(
      number,
      goldUnitSpoken(l10n, goldUnit),
    ),
    'VND' => l10n.moneySpokenVnd(number),
    'USD' => l10n.moneySpokenUsd(number),
    'EUR' => l10n.moneySpokenEur(number),
    _ => l10n.moneySpokenOther(number, money.currency),
  };
  return money.minor < 0 ? l10n.amountSpokenNegative(text) : text;
}

/// The screen reader label of [money] shown with [tone], built from the
/// value (UX-DR303): "Thu X" (a negative income: "Giảm thu X"), "Chi X" (a
/// negative expense: "Hoàn tiền X"), "Chuyển khoản X", where X is the
/// absolute amount; a neutral amount is [spokenMoney] alone, so a negative
/// one says "âm".
///
/// For example `Money(392000, 'VND')` as an expense reads "Chi 392.000
/// đồng" in Vietnamese and "Expense 392,000 dong" in English.
String amountSpokenLabel(
  AppLocalizations l10n,
  AppLanguage language,
  Money money,
  AmountTone tone,
) {
  final absolute = spokenMoney(
    l10n,
    language,
    Money(money.minor.abs(), money.currency),
  );
  final negative = money.minor < 0;
  return switch (tone) {
    AmountTone.income =>
      negative
          ? l10n.amountSpokenIncomeReversal(absolute)
          : l10n.amountSpokenIncome(absolute),
    AmountTone.expense =>
      negative
          ? l10n.amountSpokenRefund(absolute)
          : l10n.amountSpokenExpense(absolute),
    AmountTone.transfer => l10n.amountSpokenTransfer(absolute),
    AmountTone.neutral => spokenMoney(l10n, language, money),
  };
}
