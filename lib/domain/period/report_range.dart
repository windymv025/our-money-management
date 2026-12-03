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

/// The weeks of [range], weeks starting on [weekStartDay], oldest first:
/// the first and the last are cut at the ends of [range], so they may have
/// fewer than 7 days (the book's "Tuần" view, FR-25). A range of one week
/// is that week alone.
List<DayRange> weeksIn(DayRange range, {required int weekStartDay}) =>
    _split(range, (day) => _weekOf(day, weekStartDay).last);

/// The periods (Kỳ) of [range], periods starting on day [startDay], oldest
/// first: the first and the last are cut at the ends of [range] (the
/// book's "Tháng" view shows the 12 whole periods of a year).
List<DayRange> periodsIn(DayRange range, {required int startDay}) =>
    _split(range, (day) => periodRangeOf(day, startDay: startDay).last);

/// The kind of range [range] is exactly: a whole week of the household
/// ([ReportRangeKind.week]), a whole period ([ReportRangeKind.period]), or
/// otherwise [ReportRangeKind.custom] (a week cut at the end of a period,
/// for example).
ReportRangeKind exactKindOf(
  DayRange range, {
  required int startDay,
  required int weekStartDay,
}) {
  if (range == _weekOf(range.first, weekStartDay)) return ReportRangeKind.week;
  if (range == periodRangeOf(range.first, startDay: startDay)) {
    return ReportRangeKind.period;
  }
  return ReportRangeKind.custom;
}

/// [range] cut into parts, oldest first: each from a day to the [lastOf]
/// that day, or the last day of [range] when that comes first.
List<DayRange> _split(
  DayRange range,
  CalendarDay Function(CalendarDay day) lastOf,
) {
  final parts = <DayRange>[];
  var start = range.first;
  while (!start.isAfter(range.last)) {
    final end = lastOf(start);
    final last = end.isAfter(range.last) ? range.last : end;
    parts.add(DayRange(start, last));
    start = last.addDays(1);
  }
  return List.unmodifiable(parts);
}
