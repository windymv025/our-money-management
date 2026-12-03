// The ranges a report or the book can show (FR-24, UX-DR188): a week, a
// period (Kỳ), a year of 12 periods, or days the user chose. Computed from
// the household's settings every time, never stored (AD-11).

import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/period/period.dart';

/// The kind of range a report shows ("Khoảng báo cáo").
enum ReportRangeKind {
  /// Seven days from the household's first day of the week.
  week,

  /// One period (Kỳ), from the household's period start day: "Tháng (Kỳ)".
  period,

  /// Twelve periods, from January's period ([yearRange]).
  year,

  /// Any days the user chose.
  custom,
}

/// The range of [kind] that holds [anchor], when periods start on day
/// [startDay] (1 to 28) and weeks on [weekStartDay] (`DateTime.monday` to
/// `DateTime.sunday`).
///
/// A [ReportRangeKind.custom] range has no rule to find it from a day:
/// it throws an [ArgumentError].
DayRange reportRangeOf(
  ReportRangeKind kind,
  CalendarDay anchor, {
  required int startDay,
  required int weekStartDay,
}) => switch (kind) {
  ReportRangeKind.week => _weekOf(anchor, weekStartDay),
  ReportRangeKind.period => periodRangeOf(anchor, startDay: startDay),
  ReportRangeKind.year => yearRange(
    yearOf(anchor, startDay: startDay),
    startDay: startDay,
  ),
  ReportRangeKind.custom => throw ArgumentError.value(
    kind,
    'kind',
    'a custom range has no rule from a day',
  ),
};

/// The range [step] ranges of [kind] after [range] (before it when [step]
/// is negative): a week, a period or a year later; a custom range moves by
/// its own number of days ([DayRange.dayCount]).
DayRange shiftReportRange(
  DayRange range,
  ReportRangeKind kind,
  int step, {
  required int startDay,
  required int weekStartDay,
}) => switch (kind) {
  ReportRangeKind.week => _weekOf(
    range.first.addDays(DateTime.daysPerWeek * step),
    weekStartDay,
  ),
  ReportRangeKind.period => shiftPeriod(range, step, startDay: startDay),
  ReportRangeKind.year => yearRange(
    yearOf(range.first, startDay: startDay) + step,
    startDay: startDay,
  ),
  ReportRangeKind.custom => DayRange(
    range.first.addDays(range.dayCount * step),
    range.last.addDays(range.dayCount * step),
  ),
};

/// The weeks of a calendar of [range], weeks starting on [weekStartDay]:
/// from the week that holds its first day to the week that holds its last
/// day, each a list of 7 days. Days of those weeks outside [range] are in
/// it too (the calendar shows them dimmed).
List<List<CalendarDay>> calendarWeeks(
  DayRange range, {
  required int weekStartDay,
}) {
  final weeks = <List<CalendarDay>>[];
  for (
    var start = weekStartOf(range.first, weekStartDay: weekStartDay);
    !start.isAfter(range.last);
    start = start.addDays(DateTime.daysPerWeek)
  ) {
    weeks.add(
      List.unmodifiable([
        for (var day = 0; day < DateTime.daysPerWeek; day++) start.addDays(day),
      ]),
    );
  }
  return List.unmodifiable(weeks);
}

DayRange _weekOf(CalendarDay day, int weekStartDay) {
  final start = weekStartOf(day, weekStartDay: weekStartDay);
  return DayRange(start, start.addDays(DateTime.daysPerWeek - 1));
}
