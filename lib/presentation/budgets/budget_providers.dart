import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/budgets/budget_progress.dart';
import 'package:our_money/domain/household/create_household.dart'
    show defaultPeriodStartDay;
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'budget_providers.g.dart';

/// The period the Ngân sách tab shows in this session, as a day it holds
/// (`null` for the period of today). Only a day is kept, never the bounds of
/// the period: they follow the household's period start day. Back to today's
/// period when another household opens; never stored.
@Riverpod(keepAlive: true)
class BudgetPeriodChoice extends _$BudgetPeriodChoice {
  @override
  CalendarDay? build() {
    ref.watch(
      currentHouseholdProvider.select((household) => household.value?.id),
    );
    return null;
  }

  /// Shows the period [step] periods after the one shown (before it when
  /// [step] is negative).
  void step(int step) {
    final startDay =
        ref.read(currentHouseholdProvider).value?.periodStartDay ??
        defaultPeriodStartDay;
    final today = ref.read(appTodayProvider);
    var period = periodOf(state ?? today, startDay: startDay);
    for (var i = 0; i < step.abs(); i++) {
      final edge = step < 0 ? period.start : period.end;
      final next = CalendarDay(edge.year, edge.month, edge.day + step.sign);
      period = periodOf(next, startDay: startDay);
    }
    // The middle day: still in the same period when the start day changes.
    final middle = CalendarDay(
      period.start.year,
      period.start.month,
      period.start.day + period.dayCount ~/ 2,
    );
    state = period.contains(today) ? null : middle;
  }
}

/// What the Ngân sách tab shows: the [period] of the session's choice
/// ([BudgetPeriodChoice]) with its [label], its days ([range]), the budgets
/// against the spend ([progress]) in [currency], and whether balance
/// adjustments are left out ([excludeAdjustments], the reports' switch).
@immutable
final class BudgetView {
  /// Creates the view.
  const new({
    required this.period,
    required this.label,
    required this.range,
    required this.currency,
    required this.progress,
    required this.excludeAdjustments,
  });

  /// The period shown.
  final Period period;

  /// The label of [period] (`YYYY-MM`).
  final String label;

  /// The days of [period].
  final DayRange range;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The budgets of the period against the spend.
  final BudgetProgress progress;

  /// Whether balance adjustments are left out of the spend.
  final bool excludeAdjustments;

  @override
  bool operator ==(Object other) =>
      other is BudgetView &&
      other.period == period &&
      other.label == label &&
      other.range == range &&
      other.currency == currency &&
      other.progress == progress &&
      other.excludeAdjustments == excludeAdjustments;

  @override
  int get hashCode =>
      Object.hash(period, label, range, currency, progress, excludeAdjustments);

  @override
  String toString() => 'BudgetView($label, $progress)';
}

/// The budgets against the spend for the period the Ngân sách tab shows;
/// `null` while there is no household shown. The spend follows the reports'
/// switch "Loại Giao dịch điều chỉnh". Read only from the household's single
/// ledger, never its own query.
@riverpod
BudgetView? budgetView(Ref ref) {
  final household = ref.watch(
    currentHouseholdProvider.select(
      (state) => state.isLoading || state.hasError || state.value == null
          ? null
          : (
              startDay: state.value!.periodStartDay,
              currency: state.value!.mainCurrency,
            ),
    ),
  );
  if (household == null) return null;
  final today = ref.watch(appTodayProvider);
  final anchor = ref.watch(budgetPeriodChoiceProvider);
  final period = periodOf(anchor ?? today, startDay: household.startDay);
  final range = DayRange(
    CalendarDay(period.start.year, period.start.month, period.start.day),
    CalendarDay(period.end.year, period.end.month, period.end.day),
  );
  final exclude = ref.watch(
    reportsSelectionProvider.select((choice) => choice.excludeAdjustments),
  );
  final scope = ref.watch(
    reportsSelectionProvider.select((choice) => choice.eventScope),
  );
  final label = periodLabelOf(period);
  return BudgetView(
    period: period,
    label: label,
    range: range,
    currency: household.currency,
    excludeAdjustments: exclude,
    progress: budgetProgress(
      ref.watch(bookSnapshotProvider),
      periodLabel: label,
      from: range.first,
      to: range.last,
      mainCurrency: household.currency,
      excludeAdjustments: exclude,
      eventScope: scope,
    ),
  );
}

/// The budgets against the spend for the range of the book, for its "Tổng
/// kết": only while that range is a period ([ReportRangeKind.period]);
/// `null` otherwise, while the book is not loaded and when no category has a
/// budget. Follows the reports' switch "Loại Giao dịch điều chỉnh".
@riverpod
BudgetProgress? bookBudgetProgress(Ref ref) {
  final view = ref.watch(
    bookViewProvider.select(
      (view) =>
          view == null || !view.loaded || view.kind != ReportRangeKind.period
          ? null
          : (period: view.period, range: view.range, currency: view.currency),
    ),
  );
  if (view == null) return null;
  final progress = budgetProgress(
    ref.watch(bookSnapshotProvider),
    periodLabel: periodLabelOf(view.period),
    from: view.range.first,
    to: view.range.last,
    mainCurrency: view.currency,
    excludeAdjustments: ref.watch(
      reportsSelectionProvider.select((choice) => choice.excludeAdjustments),
    ),
    eventScope: ref.watch(
      reportsSelectionProvider.select((choice) => choice.eventScope),
    ),
  );
  return progress.isEmpty ? null : progress;
}

/// The name of every category of the open household, by ID, for the rows of
/// the Ngân sách tab: `==` by value, so a change that renames no category
/// (a new transaction, an amount) notifies nobody.
@immutable
final class BudgetCategoryNames {
  /// Creates the table of [byId].
  new(Map<String, String> byId) : byId = Map.unmodifiable(byId);

  /// The category names, by category ID.
  final Map<String, String> byId;

  /// The name of category [id], or an empty text when it is unknown.
  String nameOf(String id) => byId[id] ?? '';

  @override
  bool operator ==(Object other) =>
      other is BudgetCategoryNames && mapEquals(other.byId, byId);

  @override
  int get hashCode => Object.hashAllUnordered(byId.keys);
}

/// The names of the categories of the open household.
@riverpod
BudgetCategoryNames budgetCategoryNames(Ref ref) => BudgetCategoryNames({
  for (final category in ref.watch(bookSnapshotProvider).categories)
    category.id: category.name,
});
