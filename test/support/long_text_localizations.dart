import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

/// How much longer every string is: 40% (DESIGN "Co giãn chữ", NFR-11).
const double longTextFactor = 0.4;

/// [text] made [longTextFactor] longer by repeating its own characters, so
/// it keeps its words, its spaces and its diacritics.
String lengthened(String text) {
  if (text.isEmpty) return text;
  final extra = (text.length * longTextFactor).ceil();
  final filler = StringBuffer();
  while (filler.length < extra) {
    filler.write(' $text');
  }
  return '$text${filler.toString().substring(0, extra)}';
}

/// [AppLocalizations] whose every string is [longTextFactor] longer than in
/// the ARB file of its locale, for the layout tests.
///
/// Strings with placeholders (plural included) are the real ones, built by
/// the generated class, then lengthened, so their placeholders still work.
/// The others are read from `lib/l10n/app_<locale>.arb` by name: the
/// generated getters are named after the ARB keys.
class LongTextLocalizations implements AppLocalizations {
  /// Creates the strings of [locale].
  new(Locale locale)
    : _base = lookupAppLocalizations(locale),
      _messages = _readArb(locale.languageCode);

  final AppLocalizations _base;
  final Map<String, String> _messages;

  /// The delegate to use instead of [AppLocalizations.delegate].
  static const LocalizationsDelegate<AppLocalizations> delegate =
      _LongTextDelegate();

  /// [delegate] with the Material, Cupertino and widgets delegates.
  static const List<LocalizationsDelegate<Object?>> delegates = [
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  static final Map<String, Map<String, String>> _cache = {};

  static Map<String, String> _readArb(String languageCode) =>
      _cache.putIfAbsent(languageCode, () {
        final json = jsonDecode(
          File('lib/l10n/app_$languageCode.arb').readAsStringSync(),
        ) as Map<String, Object?>;
        return {
          for (final MapEntry(:key, :value) in json.entries)
            if (!key.startsWith('@') && value is String) key: value,
        };
      });

  static final RegExp _symbolName = RegExp(r'^Symbol\("(.+)"\)$');

  @override
  String get localeName => _base.localeName;

  @override
  String navTabPosition(String label, int index, int count) =>
      lengthened(_base.navTabPosition(label, index, count));

  @override
  String segmentedControlSelectedSpoken(String name, int index, int count) =>
      lengthened(_base.segmentedControlSelectedSpoken(name, index, count));

  @override
  String segmentedControlItemSpoken(String name, int index, int count) =>
      lengthened(_base.segmentedControlItemSpoken(name, index, count));

  @override
  String recordEventNamed(String name) =>
      lengthened(_base.recordEventNamed(name));

  @override
  String recordEventDeletedName(String name) =>
      lengthened(_base.recordEventDeletedName(name));

  @override
  String eventChipSpoken(String name) =>
      lengthened(_base.eventChipSpoken(name));

  @override
  String eventChipSpokenDeleted(String name) =>
      lengthened(_base.eventChipSpokenDeleted(name));

  @override
  String eventChipOpen(String name) => lengthened(_base.eventChipOpen(name));

  @override
  String reportsEventScopeMenu(String value) =>
      lengthened(_base.reportsEventScopeMenu(value));

  @override
  String reportsEventsLeftOutNote(int count) =>
      lengthened(_base.reportsEventsLeftOutNote(count));

  @override
  String reportsEventOnlyNote(String name) =>
      lengthened(_base.reportsEventOnlyNote(name));

  @override
  String eventsCostsPlannedRow(String amount) =>
      lengthened(_base.eventsCostsPlannedRow(amount));

  @override
  String eventsCostsPlannedSpoken(String name, String amount) =>
      lengthened(_base.eventsCostsPlannedSpoken(name, amount));

  @override
  String eventsCostsRecordPlannedLabel(String name) =>
      lengthened(_base.eventsCostsRecordPlannedLabel(name));

  @override
  String pendingSyncCount(int count) =>
      lengthened(_base.pendingSyncCount(count));

  @override
  String homePendingSyncCount(int count) =>
      lengthened(_base.homePendingSyncCount(count));

  @override
  String signOutPendingTitle(int count) =>
      lengthened(_base.signOutPendingTitle(count));

  @override
  String signOutSyncing(int count) => lengthened(_base.signOutSyncing(count));

  @override
  String transactionDeletedBody(int days) =>
      lengthened(_base.transactionDeletedBody(days));

  @override
  String netWorthSummary(String trend, String today, String change) =>
      lengthened(_base.netWorthSummary(trend, today, change));

  @override
  String netWorthRowSummary(String trend, String today, String change) =>
      lengthened(_base.netWorthRowSummary(trend, today, change));

  @override
  String netWorthPeriodRange(String start, String end) =>
      lengthened(_base.netWorthPeriodRange(start, end));

  @override
  String netWorthRowSpoken(
    String period,
    String net,
    String assets,
    String debt,
  ) => lengthened(_base.netWorthRowSpoken(period, net, assets, debt));

  @override
  String netWorthNeedsPeriods(int count) =>
      lengthened(_base.netWorthNeedsPeriods(count));

  @override
  String trashDaysLeft(int days) => lengthened(_base.trashDaysLeft(days));

  @override
  String trashRowSpoken(String transaction, int days) =>
      lengthened(_base.trashRowSpoken(transaction, days));

  @override
  String trashRestoreSpoken(String transaction) =>
      lengthened(_base.trashRestoreSpoken(transaction));

  @override
  String editHistoryHeading(String action, String name, String moment) =>
      lengthened(_base.editHistoryHeading(action, name, moment));

  @override
  String editHistoryHeadingNoName(String action, String moment) =>
      lengthened(_base.editHistoryHeadingNoName(action, moment));

  @override
  String editHistoryFeeEntry(String heading) =>
      lengthened(_base.editHistoryFeeEntry(heading));

  @override
  String editHistoryChange(String field, String before, String after) =>
      lengthened(_base.editHistoryChange(field, before, after));

  @override
  String editHistoryValue(String field, String value) =>
      lengthened(_base.editHistoryValue(field, value));

  @override
  String syncReviewCount(int count) => lengthened(_base.syncReviewCount(count));

  @override
  String syncReviewEditedAt(String moment) =>
      lengthened(_base.syncReviewEditedAt(moment));

  @override
  String syncReviewTransaction(
    String kind,
    String amount,
    String title,
    String day,
  ) => lengthened(_base.syncReviewTransaction(kind, amount, title, day));

  @override
  String syncReviewOthers(int count) =>
      lengthened(_base.syncReviewOthers(count));

  @override
  String syncIssueRefusedOne(String reason) =>
      lengthened(_base.syncIssueRefusedOne(reason));

  @override
  String signOutRejectedBody(int count) =>
      lengthened(_base.signOutRejectedBody(count));

  @override
  String householdExitRejectedBody(int count) =>
      lengthened(_base.householdExitRejectedBody(count));

  @override
  String settingsTextSizeValue(int percent) =>
      lengthened(_base.settingsTextSizeValue(percent));

  @override
  String settingsPreviewSample(String amount, String date) =>
      lengthened(_base.settingsPreviewSample(amount, date));

  @override
  String updateRequiredVersions(String current, String minimum) =>
      lengthened(_base.updateRequiredVersions(current, minimum));

  @override
  String createHouseholdNameTooLong(int max) =>
      lengthened(_base.createHouseholdNameTooLong(max));

  @override
  String createHouseholdPeriodDay(int day) =>
      lengthened(_base.createHouseholdPeriodDay(day));

  @override
  String householdSwitcherLabel(String name) =>
      lengthened(_base.householdSwitcherLabel(name));

  @override
  String roleChipLabel(String role) => lengthened(_base.roleChipLabel(role));

  @override
  String homePeriodEyebrow(String range, int day, int count) =>
      lengthened(_base.homePeriodEyebrow(range, day, count));

  @override
  String scopeNoteSentence(String transfers, String privateFunds) =>
      lengthened(_base.scopeNoteSentence(transfers, privateFunds));

  @override
  String summaryStripSpokenPeriod(
    String income,
    String expense,
    String remaining,
  ) => lengthened(_base.summaryStripSpokenPeriod(income, expense, remaining));

  @override
  String summaryStripSpoken(String income, String expense, String remaining) =>
      lengthened(_base.summaryStripSpoken(income, expense, remaining));

  @override
  String summaryStripResultsSpoken(
    int count,
    String income,
    String expense,
    String remaining,
  ) => lengthened(
    _base.summaryStripResultsSpoken(count, income, expense, remaining),
  );

  @override
  String summaryStripKindSelected(String kind) =>
      lengthened(_base.summaryStripKindSelected(kind));

  @override
  String homePeriodRange(String start, String end) =>
      lengthened(_base.homePeriodRange(start, end));

  @override
  String homePeriodDay(int day, int count) =>
      lengthened(_base.homePeriodDay(day, count));

  @override
  String membersYou(String name) => lengthened(_base.membersYou(name));

  @override
  String inviteCreatedTitle(String role) =>
      lengthened(_base.inviteCreatedTitle(role));

  @override
  String inviteSingleUse(int days) => lengthened(_base.inviteSingleUse(days));

  @override
  String inviteShareMessage(
    String household,
    String role,
    String link,
    String code,
    int days,
  ) => lengthened(_base.inviteShareMessage(household, role, link, code, days));

  @override
  String inviteShareMessageNoLink(
    String household,
    String role,
    String code,
    int days,
  ) => lengthened(_base.inviteShareMessageNoLink(household, role, code, days));

  @override
  String inviteRemainingDays(int days) =>
      lengthened(_base.inviteRemainingDays(days));

  @override
  String inviteRemainingHours(int hours) =>
      lengthened(_base.inviteRemainingHours(hours));

  @override
  String privateFundOwnerLabel(String fund) =>
      lengthened(_base.privateFundOwnerLabel(fund));

  @override
  String accountSectionHidden(int count) =>
      lengthened(_base.accountSectionHidden(count));

  @override
  String categoryAddChildLabel(String category) =>
      lengthened(_base.categoryAddChildLabel(category));

  @override
  String categoryUnhideLabel(String category) =>
      lengthened(_base.categoryUnhideLabel(category));

  @override
  String accountDebitCardLine(String account) =>
      lengthened(_base.accountDebitCardLine(account));

  @override
  String accountGroupActions(String group) =>
      lengthened(_base.accountGroupActions(group));

  @override
  String accountGroupNameTooLong(int max) =>
      lengthened(_base.accountGroupNameTooLong(max));

  @override
  String accountGroupDeleteTitle(String group) =>
      lengthened(_base.accountGroupDeleteTitle(group));

  @override
  String reorderMoveUpLabel(String item) =>
      lengthened(_base.reorderMoveUpLabel(item));

  @override
  String reorderMoveDownLabel(String item) =>
      lengthened(_base.reorderMoveDownLabel(item));

  @override
  String reorderDragHandle(String item) =>
      lengthened(_base.reorderDragHandle(item));

  @override
  String accountMoveToGroupTitle(String account) =>
      lengthened(_base.accountMoveToGroupTitle(account));

  @override
  String accountUnhideLabel(String account) =>
      lengthened(_base.accountUnhideLabel(account));

  @override
  String accountFormNameTooLong(int max) =>
      lengthened(_base.accountFormNameTooLong(max));

  @override
  String accountFormNewGroup(String group) =>
      lengthened(_base.accountFormNewGroup(group));

  @override
  String amountSpokenIncome(String amount) =>
      lengthened(_base.amountSpokenIncome(amount));

  @override
  String amountSpokenIncomeReversal(String amount) =>
      lengthened(_base.amountSpokenIncomeReversal(amount));

  @override
  String amountSpokenExpense(String amount) =>
      lengthened(_base.amountSpokenExpense(amount));

  @override
  String amountSpokenRefund(String amount) =>
      lengthened(_base.amountSpokenRefund(amount));

  @override
  String amountSpokenTransfer(String amount) =>
      lengthened(_base.amountSpokenTransfer(amount));

  @override
  String amountSpokenNegative(String amount) =>
      lengthened(_base.amountSpokenNegative(amount));

  @override
  String moneySpokenVnd(String number) =>
      lengthened(_base.moneySpokenVnd(number));

  @override
  String moneySpokenUsd(String number) =>
      lengthened(_base.moneySpokenUsd(number));

  @override
  String moneySpokenEur(String number) =>
      lengthened(_base.moneySpokenEur(number));

  @override
  String moneySpokenOther(String number, String currency) =>
      lengthened(_base.moneySpokenOther(number, currency));

  @override
  String amountResultSpoken(String amount) =>
      lengthened(_base.amountResultSpoken(amount));

  @override
  String amountErrorIncomplete(String operator) =>
      lengthened(_base.amountErrorIncomplete(operator));

  @override
  String amountErrorStartsWith(String operator) =>
      lengthened(_base.amountErrorStartsWith(operator));

  @override
  String amountErrorTooManyDecimals(String currency, int count) =>
      lengthened(_base.amountErrorTooManyDecimals(currency, count));

  @override
  String recordFieldSemantics(String label, String value) =>
      lengthened(_base.recordFieldSemantics(label, value));

  @override
  String recordSaveAmount(String amount) =>
      lengthened(_base.recordSaveAmount(amount));

  @override
  String recordSaveSpoken(String amount) =>
      lengthened(_base.recordSaveSpoken(amount));

  @override
  String recordFromTemplateTitle(String name) =>
      lengthened(_base.recordFromTemplateTitle(name));

  @override
  String recordNoteSuggestionCount(int count) =>
      lengthened(_base.recordNoteSuggestionCount(count));

  @override
  String recurringSchedule(int interval, String unit, String date) =>
      lengthened(_base.recurringSchedule(interval, unit, date));

  @override
  String recurringRowSpoken(String title, String detail, String schedule) =>
      lengthened(_base.recurringRowSpoken(title, detail, schedule));

  @override
  String templateChipSpoken(String name, String detail) =>
      lengthened(_base.templateChipSpoken(name, detail));

  @override
  String templateDetailAmountAccount(String amount, String account) =>
      lengthened(_base.templateDetailAmountAccount(amount, account));

  @override
  String templateDetailTransfer(String from, String to) =>
      lengthened(_base.templateDetailTransfer(from, to));

  @override
  String recordSaved(String kind, String amount) =>
      lengthened(_base.recordSaved(kind, amount));

  @override
  String recordSavedSpoken(String amount) =>
      lengthened(_base.recordSavedSpoken(amount));

  @override
  String recordSavedOfflineSpoken(String amount) =>
      lengthened(_base.recordSavedOfflineSpoken(amount));

  @override
  String recordDateToday(String time) =>
      lengthened(_base.recordDateToday(time));

  @override
  String recordDateYesterday(String time) =>
      lengthened(_base.recordDateYesterday(time));

  @override
  String recordDateTomorrow(String time) =>
      lengthened(_base.recordDateTomorrow(time));

  @override
  String recordDateOther(String day, String time) =>
      lengthened(_base.recordDateOther(day, time));

  @override
  String recordTagsCount(int count) => lengthened(_base.recordTagsCount(count));

  @override
  String recordTagRemove(String tag) => lengthened(_base.recordTagRemove(tag));

  @override
  String recordCategoryOnly(String category) =>
      lengthened(_base.recordCategoryOnly(category));

  @override
  String recordCategoryBack(String category) =>
      lengthened(_base.recordCategoryBack(category));

  @override
  String recordFeeSummary(String amount, String category) =>
      lengthened(_base.recordFeeSummary(amount, category));

  @override
  String recordFeeSummaryAmount(String amount) =>
      lengthened(_base.recordFeeSummaryAmount(amount));

  @override
  String recordFeeCaption(String account) =>
      lengthened(_base.recordFeeCaption(account));

  @override
  String bookWeekday(String weekday) => lengthened(_base.bookWeekday(weekday));

  @override
  String bookDayHeading(String weekday, String day) =>
      lengthened(_base.bookDayHeading(weekday, day));

  @override
  String bookDayToday(String day) => lengthened(_base.bookDayToday(day));

  @override
  String bookDaySpokenToday(String day) =>
      lengthened(_base.bookDaySpokenToday(day));

  @override
  String get bookDayTodayLabel => lengthened(_base.bookDayTodayLabel);

  @override
  String bookDayRecordAction(String date) =>
      lengthened(_base.bookDayRecordAction(date));

  @override
  String bookDayTotalsSpoken(String income, String expense) =>
      lengthened(_base.bookDayTotalsSpoken(income, expense));

  @override
  String bookRowFee(String amount) => lengthened(_base.bookRowFee(amount));

  @override
  String bookTransferSides(String from, String to) =>
      lengthened(_base.bookTransferSides(from, to));

  @override
  String bookTransferSidesSpoken(String from, String to) =>
      lengthened(_base.bookTransferSidesSpoken(from, to));

  @override
  String bookFeeSpoken(String amount) =>
      lengthened(_base.bookFeeSpoken(amount));

  @override
  String bookPrivateFundOf(String name) =>
      lengthened(_base.bookPrivateFundOf(name));

  @override
  String bookPrivateFundOfSpoken(String name) =>
      lengthened(_base.bookPrivateFundOfSpoken(name));

  @override
  String recordMemberFundSpoken(String name) =>
      lengthened(_base.recordMemberFundSpoken(name));

  @override
  String transactionDetailPrivateFundReason(String name) =>
      lengthened(_base.transactionDetailPrivateFundReason(name));

  @override
  String bookTableCaption(String range) =>
      lengthened(_base.bookTableCaption(range));

  @override
  String bookRangeCaptionPeriod(int day) =>
      lengthened(_base.bookRangeCaptionPeriod(day));

  @override
  String bookRangeCaptionYear(String year) =>
      lengthened(_base.bookRangeCaptionYear(year));

  @override
  String bookRangeButtonSpoken(String kind, String range) =>
      lengthened(_base.bookRangeButtonSpoken(kind, range));

  @override
  String bookRangePrevious(String kind) =>
      lengthened(_base.bookRangePrevious(kind));

  @override
  String bookRangeNext(String kind) => lengthened(_base.bookRangeNext(kind));

  @override
  String bookWeekdayShort(String weekday) =>
      lengthened(_base.bookWeekdayShort(weekday));

  @override
  String bookCalendarDate(String day, String month) =>
      lengthened(_base.bookCalendarDate(day, month));

  @override
  String bookCalendarDaySpoken(String day, String totals) =>
      lengthened(_base.bookCalendarDaySpoken(day, totals));

  @override
  String bookCalendarDayEmptySpoken(String day) =>
      lengthened(_base.bookCalendarDayEmptySpoken(day));

  @override
  String bookCalendarTodaySpoken(String label) =>
      lengthened(_base.bookCalendarTodaySpoken(label));

  @override
  String bookCalendarOpenDay(String date) =>
      lengthened(_base.bookCalendarOpenDay(date));

  @override
  String bookCalendarWeekHeading(String range) =>
      lengthened(_base.bookCalendarWeekHeading(range));

  @override
  String bookRangeSpoken(String kind, String range) =>
      lengthened(_base.bookRangeSpoken(kind, range));

  @override
  String bookSpokenRangeSameMonth(String first, String last, String month) =>
      lengthened(_base.bookSpokenRangeSameMonth(first, last, month));

  @override
  String bookSpokenRange(String first, String last) =>
      lengthened(_base.bookSpokenRange(first, last));

  @override
  String bookPeriodRowSpoken(
    String kind,
    String range,
    String income,
    String expense,
    String remaining,
  ) => lengthened(
    _base.bookPeriodRowSpoken(kind, range, income, expense, remaining),
  );

  @override
  String bookSummaryAccountSpoken(String account, String amount) =>
      lengthened(_base.bookSummaryAccountSpoken(account, amount));

  @override
  String bookSummaryTotalSpoken(String amount) =>
      lengthened(_base.bookSummaryTotalSpoken(amount));

  @override
  String bookFilterChip(String field, String value) =>
      lengthened(_base.bookFilterChip(field, value));

  @override
  String bookFilterMore(String first, int count) =>
      lengthened(_base.bookFilterMore(first, count));

  @override
  String bookFilterAllOfType(String type) =>
      lengthened(_base.bookFilterAllOfType(type));

  @override
  String bookFilterClearField(String field) =>
      lengthened(_base.bookFilterClearField(field));

  @override
  String bookFilterMatchCount(int count) =>
      lengthened(_base.bookFilterMatchCount(count));

  @override
  String bookFilterButtonActive(int count) =>
      lengthened(_base.bookFilterButtonActive(count));

  @override
  String bookFilterButtonCount(int count) =>
      lengthened(_base.bookFilterButtonCount(count));

  @override
  String bookFilterRowLabel(String field, String value) =>
      lengthened(_base.bookFilterRowLabel(field, value));

  @override
  String bookAccountCardTitle(String account, String range) =>
      lengthened(_base.bookAccountCardTitle(account, range));

  @override
  String bookAccountCount(int count) =>
      lengthened(_base.bookAccountCount(count));

  @override
  String bookAccountExpenseCount(int count, int fees) =>
      lengthened(_base.bookAccountExpenseCount(count, fees));

  @override
  String bookAccountTransferCount(int count) =>
      lengthened(_base.bookAccountTransferCount(count));

  @override
  String bookAccountTileSpoken(String label, String amount, String detail) =>
      lengthened(_base.bookAccountTileSpoken(label, amount, detail));

  @override
  String reportsTabSelectedSpoken(String name, int index, int count) =>
      lengthened(_base.reportsTabSelectedSpoken(name, index, count));

  @override
  String trendTitleCategory(String category) =>
      lengthened(_base.trendTitleCategory(category));

  @override
  String trendSummaryHighestExpense(String start, String end, String amount) =>
      lengthened(_base.trendSummaryHighestExpense(start, end, amount));

  @override
  String trendSummaryHighestIncome(String start, String end, String amount) =>
      lengthened(_base.trendSummaryHighestIncome(start, end, amount));

  @override
  String trendRowSpoken(
    String period,
    String income,
    String expense,
    String remaining,
  ) => lengthened(_base.trendRowSpoken(period, income, expense, remaining));

  @override
  String trendRemoveFilter(String category) =>
      lengthened(_base.trendRemoveFilter(category));

  @override
  String trendViewCategorySpoken(String category) =>
      lengthened(_base.trendViewCategorySpoken(category));

  @override
  String trendWindowRange(String start, String end) =>
      lengthened(_base.trendWindowRange(start, end));

  @override
  String reportsTabAvailableSpoken(String name, int index, int count) =>
      lengthened(_base.reportsTabAvailableSpoken(name, index, count));

  @override
  String budgetPeriodName(String label) =>
      lengthened(_base.budgetPeriodName(label));

  @override
  String budgetFormTitle(String category) =>
      lengthened(_base.budgetFormTitle(category));

  @override
  String budgetCopiedFrom(String amount) =>
      lengthened(_base.budgetCopiedFrom(amount));

  @override
  String budgetSave(String amount) => lengthened(_base.budgetSave(amount));

  @override
  String budgetSummaryOverOne(String name, String amount) =>
      lengthened(_base.budgetSummaryOverOne(name, amount));

  @override
  String budgetSummaryOverMany(int count, String names, String amount) =>
      lengthened(_base.budgetSummaryOverMany(count, names, amount));

  @override
  String budgetSpentOfLimit(String spent, String limit) =>
      lengthened(_base.budgetSpentOfLimit(spent, limit));

  @override
  String budgetLeft(String amount) => lengthened(_base.budgetLeft(amount));

  @override
  String budgetOver(String amount) => lengthened(_base.budgetOver(amount));

  @override
  String budgetBarSpoken(
    String name,
    String spent,
    String limit,
    String status,
  ) => lengthened(_base.budgetBarSpoken(name, spent, limit, status));

  @override
  String reportsDetailHeading(String tab) =>
      lengthened(_base.reportsDetailHeading(tab));

  @override
  String reportsChartTitle(String kind, String tab) =>
      lengthened(_base.reportsChartTitle(kind, tab));

  @override
  String reportsChartLargest(
    String kind,
    String name,
    String amount,
    int percent,
  ) => lengthened(_base.reportsChartLargest(kind, name, amount, percent));

  @override
  String reportsPercent(int percent) =>
      lengthened(_base.reportsPercent(percent));

  @override
  String reportsSubcategoryCount(int count) =>
      lengthened(_base.reportsSubcategoryCount(count));

  @override
  String reportsParentOnly(String category) =>
      lengthened(_base.reportsParentOnly(category));

  @override
  String reportsRowSpoken(String name, String amount) =>
      lengthened(_base.reportsRowSpoken(name, amount));

  @override
  String reportsSpokenMore(String text, String more) =>
      lengthened(_base.reportsSpokenMore(text, more));

  @override
  String reportsSubcategorySpoken(String name, String amount) =>
      lengthened(_base.reportsSubcategorySpoken(name, amount));

  @override
  String reportsFundCellSpoken(String label, String amount) =>
      lengthened(_base.reportsFundCellSpoken(label, amount));

  @override
  String reportsFundRowSpoken(
    String name,
    String income,
    String expense,
    String deposit,
    String withdrawal,
  ) => lengthened(
    _base.reportsFundRowSpoken(name, income, expense, deposit, withdrawal),
  );

  @override
  String transactionDetailBy(String name, String moment) =>
      lengthened(_base.transactionDetailBy(name, moment));

  @override
  String transactionDetailFee(String amount, String category) =>
      lengthened(_base.transactionDetailFee(amount, category));

  @override
  String accountDetailDayClosing(String amount) =>
      lengthened(_base.accountDetailDayClosing(amount));

  @override
  String accountDetailRowClosing(String amount) =>
      lengthened(_base.accountDetailRowClosing(amount));

  @override
  String accountDetailRowSpoken(
    String label,
    String inflow,
    String outflow,
    String closing,
  ) =>
      lengthened(_base.accountDetailRowSpoken(label, inflow, outflow, closing));

  @override
  String accountDetailRowSpokenNoBalance(
    String label,
    String inflow,
    String outflow,
  ) =>
      lengthened(_base.accountDetailRowSpokenNoBalance(label, inflow, outflow));

  @override
  String bookWeekdayNumber(String number) =>
      lengthened(_base.bookWeekdayNumber(number));

  @override
  String accountDetailMonthLabel(String month, String year) =>
      lengthened(_base.accountDetailMonthLabel(month, year));

  @override
  String accountDetailYearLabel(String year) =>
      lengthened(_base.accountDetailYearLabel(year));

  @override
  String balanceAdjustmentCurrent(String amount) =>
      lengthened(_base.balanceAdjustmentCurrent(amount));

  @override
  String balanceAdjustmentDifference(String amount) =>
      lengthened(_base.balanceAdjustmentDifference(amount));

  @override
  String balanceAdjustmentDifferenceUpSpoken(String amount) =>
      lengthened(_base.balanceAdjustmentDifferenceUpSpoken(amount));

  @override
  String balanceAdjustmentDifferenceDownSpoken(String amount) =>
      lengthened(_base.balanceAdjustmentDifferenceDownSpoken(amount));

  @override
  String accountDeleteTitle(String account) =>
      lengthened(_base.accountDeleteTitle(account));

  @override
  String accountDeleteBody(int count) =>
      lengthened(_base.accountDeleteBody(count));

  @override
  String accountDeleteLinkedCards(String cards) =>
      lengthened(_base.accountDeleteLinkedCards(cards));

  @override
  String accountDeleteDebitCardNote(String bank) =>
      lengthened(_base.accountDeleteDebitCardNote(bank));

  @override
  String accountDeleted(String account) =>
      lengthened(_base.accountDeleted(account));

  @override
  String accountRestored(String account) =>
      lengthened(_base.accountRestored(account));

  @override
  String accountToPrivateTitle(String account) =>
      lengthened(_base.accountToPrivateTitle(account));

  @override
  String accountToPrivateDone(String account) =>
      lengthened(_base.accountToPrivateDone(account));

  @override
  String deletedAccountsEntry(int count) =>
      lengthened(_base.deletedAccountsEntry(count));

  @override
  String deletedAccountsDeletedOn(String date) =>
      lengthened(_base.deletedAccountsDeletedOn(date));

  @override
  String deletedAccountsPurgeLabel(String account) =>
      lengthened(_base.deletedAccountsPurgeLabel(account));

  @override
  String deletedAccountsPurgeTitle(String account) =>
      lengthened(_base.deletedAccountsPurgeTitle(account));

  @override
  String deletedAccountsPurgeBody(int count) =>
      lengthened(_base.deletedAccountsPurgeBody(count));

  @override
  String deletedAccountsPurged(String account) =>
      lengthened(_base.deletedAccountsPurged(account));

  @override
  String deletedAccountsRestoreFirst(String bank) =>
      lengthened(_base.deletedAccountsRestoreFirst(bank));

  @override
  String deletedAccountsRestoreLabel(String account) =>
      lengthened(_base.deletedAccountsRestoreLabel(account));

  @override
  String categoryActions(String category) =>
      lengthened(_base.categoryActions(category));

  @override
  String categoryDeleteTitle(String category) =>
      lengthened(_base.categoryDeleteTitle(category));

  @override
  String categoryDeleteWithChildren(int count, String names) =>
      lengthened(_base.categoryDeleteWithChildren(count, names));

  @override
  String categoryDeleteScreenTitle(String category) =>
      lengthened(_base.categoryDeleteScreenTitle(category));

  @override
  String categoryDeleteTransactions(int count) =>
      lengthened(_base.categoryDeleteTransactions(count));

  @override
  String categoryDeleteChildrenNote(String names) =>
      lengthened(_base.categoryDeleteChildrenNote(names));

  @override
  String categoryDeleted(String category) =>
      lengthened(_base.categoryDeleted(category));

  @override
  String categoryDeletedMoved(String category, String target) =>
      lengthened(_base.categoryDeletedMoved(category, target));

  @override
  String categoryRestored(String category) =>
      lengthened(_base.categoryRestored(category));

  @override
  Object? noSuchMethod(Invocation invocation) {
    final name = _symbolName
        .firstMatch(invocation.memberName.toString())
        ?.group(1);
    final message = name == null ? null : _messages[name];
    if (!invocation.isGetter || message == null) {
      throw UnsupportedError(
        'LongTextLocalizations has no ${invocation.memberName}: add an '
        'override for each message with placeholders.',
      );
    }
    return lengthened(message);
  }
}

class _LongTextDelegate extends LocalizationsDelegate<AppLocalizations> {
  const new();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(LongTextLocalizations(locale));

  @override
  bool shouldReload(_LongTextDelegate old) => false;
}
