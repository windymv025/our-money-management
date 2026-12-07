// What a recurring rule shows in a list row (Story 8.1): what it is, its
// amount and account, and its schedule.

import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';

/// The name of account [id] when it is in [snapshot] and not deleted,
/// otherwise `null`.
String? _liveAccountName(LedgerSnapshot snapshot, String? id) {
  if (id == null) return null;
  final account = snapshot.account(id);
  if (account == null || account.deletedAt != null) return null;
  return account.name;
}

/// "Nguồn → Đích" of a transfer rule (only the side still there when the
/// other was deleted), or `null` when none is left.
String? _transferAccounts(
  AppLocalizations l10n,
  LedgerSnapshot snapshot,
  RecurringRule rule,
) {
  final from = _liveAccountName(snapshot, rule.accountId);
  final to = _liveAccountName(snapshot, rule.toAccountId);
  if (from != null && to != null) return l10n.templateDetailTransfer(from, to);
  return from ?? to;
}

/// The first line of the row of [rule]: its category for income and expense
/// ("Học phí"), "Nguồn → Đích" for a transfer.
String recurringTitle(
  AppLocalizations l10n,
  LedgerSnapshot snapshot,
  RecurringRule rule,
) {
  if (rule.kind == TransactionKind.transfer) {
    return _transferAccounts(l10n, snapshot, rule) ?? '';
  }
  final categoryId = rule.categoryId;
  final label = categoryId == null
      ? null
      : categoryLabel(
          snapshot,
          categoryId,
          deletedSuffix: l10n.categoryDeletedSuffix,
        );
  return label ?? l10n.bookMissingCategory;
}

/// The second line of the row of [rule]: "2.000.000 ₫ · Ví" (for a
/// transfer only the amount, the title already names the accounts).
String recurringDetail(
  AppLocalizations l10n,
  AppLanguage language,
  LedgerSnapshot snapshot,
  RecurringRule rule, {
  bool spoken = false,
}) {
  final amount = spoken
      ? spokenMoney(l10n, language, rule.amount)
      : formatMoney(rule.amount, language);
  if (rule.kind == TransactionKind.transfer) return amount;
  final account = _liveAccountName(snapshot, rule.accountId);
  return account == null
      ? amount
      : l10n.templateDetailAmountAccount(amount, account);
}

/// The schedule line of [rule]: "Mỗi 1 tháng, từ 05/01".
String recurringScheduleText(
  AppLocalizations l10n,
  AppLanguage language,
  RecurringRule rule,
) => l10n.recurringSchedule(
  rule.interval,
  rule.unit.wireName,
  formatDayMonth(rule.startOn.month, rule.startOn.day, language),
);

/// What a screen reader says for the row of [rule], in one sentence.
String recurringSpokenLabel(
  AppLocalizations l10n,
  AppLanguage language,
  LedgerSnapshot snapshot,
  RecurringRule rule,
) => l10n.recurringRowSpoken(
  recurringTitle(l10n, snapshot, rule),
  recurringDetail(l10n, language, snapshot, rule, spoken: true),
  recurringScheduleText(l10n, language, rule),
);

/// The unit chip label of [unit] ("Ngày", "Tuần", "Tháng", "Năm").
String recurrenceUnitLabel(AppLocalizations l10n, RecurrenceUnit unit) =>
    switch (unit) {
      RecurrenceUnit.day => l10n.recurringUnitDay,
      RecurrenceUnit.week => l10n.recurringUnitWeek,
      RecurrenceUnit.month => l10n.recurringUnitMonth,
      RecurrenceUnit.year => l10n.recurringUnitYear,
    };

/// The label of show mode [mode].
String recurrenceShowModeLabel(
  AppLocalizations l10n,
  RecurrenceShowMode mode,
) => switch (mode) {
  RecurrenceShowMode.onDay => l10n.recurringShowOnDay,
  RecurrenceShowMode.fromPeriodStart => l10n.recurringShowFromPeriodStart,
};
