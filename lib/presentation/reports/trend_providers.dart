import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/create_household.dart'
    show defaultPeriodStartDay;
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/reports/period_trend.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'trend_providers.g.dart';

/// The period the Xu hướng tab ends with in this session, as a day it holds
/// (`null` for the period of today). Only a day is kept, never the bounds of
/// the period: they follow the household's period start day. Back to today's
/// period when another household opens; never stored. Apart from the range
/// of the Báo cáo tab.
@Riverpod(keepAlive: true)
class TrendPeriodChoice extends _$TrendPeriodChoice {
  @override
  CalendarDay? build() {
    ref.watch(
      currentHouseholdProvider.select((household) => household.value?.id),
    );
    return null;
  }

  /// Ends the trend with the period [step] periods after the one shown
  /// (before it when [step] is negative).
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

/// The top-level category the Xu hướng tab is filtered to in this session, or
/// `null` for the income and the expense of everything. Set from a row of
/// the Báo cáo tab; back to `null` when another household opens.
@Riverpod(keepAlive: true)
class ReportsTrendCategory extends _$ReportsTrendCategory {
  @override
  String? build() {
    ref.watch(
      currentHouseholdProvider.select((household) => household.value?.id),
    );
    return null;
  }

  /// Filters the trend to the category [id].
  // ignore: use_setters_to_change_properties
  void select(String id) => state = id;

  /// Removes the filter.
  void clear() => state = null;
}

/// What the Xu hướng tab shows: the [points] (oldest first, the last one,
/// [selected], is the period the user chose) in [currency], whether balance
/// adjustments are left out ([excludeAdjustments], the reports' switch), and
/// the [categoryId] the trend is filtered to with its [categoryKind] (which
/// of the income and the expense it has).
@immutable
final class TrendView {
  /// Creates the view.
  const new({
    required this.points,
    required this.currency,
    required this.excludeAdjustments,
    this.categoryId,
    this.categoryKind,
  });

  /// One point per period, oldest first.
  final List<TrendPoint> points;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// Whether balance adjustments are left out of every period.
  final bool excludeAdjustments;

  /// The category the trend is filtered to, or `null`.
  final String? categoryId;

  /// Income or expense for a filter on [categoryId]; `null` without one.
  final CategoryKind? categoryKind;

  /// The period the user chose: the last point.
  TrendPoint get selected => points.last;

  @override
  bool operator ==(Object other) =>
      other is TrendView &&
      other.currency == currency &&
      other.excludeAdjustments == excludeAdjustments &&
      other.categoryId == categoryId &&
      other.categoryKind == categoryKind &&
      _same(other.points, points);

  @override
  int get hashCode => Object.hash(
    currency,
    excludeAdjustments,
    categoryId,
    categoryKind,
    Object.hashAll(points),
  );

  @override
  String toString() => 'TrendView(${points.length} periods)';

  static bool _same(List<TrendPoint> a, List<TrendPoint> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The trend the Xu hướng tab shows; `null` while there is no household
/// shown. Follows the reports' switch "Loại Giao dịch điều chỉnh". Read only
/// from the household's single ledger, never its own query.
@riverpod
TrendView? trendView(Ref ref) {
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
  final anchor = ref.watch(trendPeriodChoiceProvider);
  final exclude = ref.watch(
    reportsSelectionProvider.select((choice) => choice.excludeAdjustments),
  );
  final scope = ref.watch(
    reportsSelectionProvider.select((choice) => choice.eventScope),
  );
  final categoryId = ref.watch(reportsTrendCategoryProvider);
  final snapshot = ref.watch(bookSnapshotProvider);
  final points = periodTrend(
    snapshot,
    anchor: anchor ?? today,
    startDay: household.startDay,
    mainCurrency: household.currency,
    excludeAdjustments: exclude,
    eventScope: scope,
    categoryId: categoryId,
  );
  CategoryKind? kind;
  if (categoryId != null) {
    kind =
        snapshot.category(categoryId)?.kind ??
        (points.any((point) => point.expense != 0)
            ? CategoryKind.expense
            : points.any((point) => point.income != 0)
            ? CategoryKind.income
            : CategoryKind.expense);
  }
  return TrendView(
    points: points,
    currency: household.currency,
    excludeAdjustments: exclude,
    categoryId: categoryId,
    categoryKind: kind,
  );
}
