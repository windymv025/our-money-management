// The days a recurring rule repeats on (Story 8.2): pure date arithmetic.

import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';

/// The most occurrences one rule generates in one run; the rest wait for the
/// next run.
const int maxOccurrencesPerRun = 1000;

/// The day of occurrence number [n] (0 is [RecurringRule.startOn]) of a
/// schedule that repeats every [interval] [unit]s from [startOn].
///
/// Days and weeks add whole days. Months and years count from the day of
/// [startOn] each time, never from the previous occurrence, and a month that
/// lacks that day takes its last day (the 31st becomes the 28th, 29th or
/// 30th; 29 February becomes 28 February in a year that is not a leap year).
CalendarDay occurrenceDay(
  CalendarDay startOn,
  int interval,
  RecurrenceUnit unit,
  int n,
) {
  switch (unit) {
    case RecurrenceUnit.day:
      return startOn.addDays(n * interval);
    case RecurrenceUnit.week:
      return startOn.addDays(n * interval * 7);
    case RecurrenceUnit.month:
    case RecurrenceUnit.year:
      final months = n * interval * (unit == RecurrenceUnit.year ? 12 : 1);
      final index = startOn.month - 1 + months;
      final year = startOn.year + index ~/ 12;
      final month = index % 12 + 1;
      final last = DateTime.utc(year, month + 1, 0).day;
      return CalendarDay(year, month, startOn.day < last ? startOn.day : last);
  }
}

/// The days [rule] repeats on, in order, from its effective day
/// ([RecurringRule.effectiveFrom], and never before [RecurringRule.startOn])
/// up to [through] included. Computed one by one, so a caller that stops
/// early stops the work. With [limit], only the first [limit] days.
Iterable<CalendarDay> occurrenceDays(
  RecurringRule rule,
  CalendarDay through, {
  int? limit,
}) sync* {
  final first = rule.effectiveFrom.isAfter(rule.startOn)
      ? rule.effectiveFrom
      : rule.startOn;
  var count = 0;
  for (var n = _firstIndex(rule, first); ; n++) {
    if (limit != null && count >= limit) return;
    final day = occurrenceDay(rule.startOn, rule.interval, rule.unit, n);
    if (day.isAfter(through)) return;
    if (day.isBefore(first)) continue;
    count++;
    yield day;
  }
}

/// An index at or just below the first occurrence on or after [first]: it
/// skips the days before [first] without visiting them.
int _firstIndex(RecurringRule rule, CalendarDay first) {
  final start = rule.startOn;
  final int estimate;
  switch (rule.unit) {
    case RecurrenceUnit.day:
      estimate =
          first.utcMidnight.difference(start.utcMidnight).inDays ~/
          rule.interval;
    case RecurrenceUnit.week:
      estimate =
          first.utcMidnight.difference(start.utcMidnight).inDays ~/
          (rule.interval * 7);
    case RecurrenceUnit.month:
      estimate =
          ((first.year - start.year) * 12 + first.month - start.month) ~/
          rule.interval;
    case RecurrenceUnit.year:
      estimate = (first.year - start.year) ~/ rule.interval;
  }
  // One step back keeps clamped month ends on the safe side.
  return estimate > 1 ? estimate - 1 : 0;
}

/// The last day [rule] generates up to when it runs on [today]: [today]
/// itself on the exact day, the last day of the period that holds [today]
/// (periods start on day [periodStartDay]) from the first day of the period.
CalendarDay generationHorizon(
  RecurringRule rule,
  CalendarDay today,
  int periodStartDay,
) {
  switch (rule.showMode) {
    case RecurrenceShowMode.onDay:
      return today;
    case RecurrenceShowMode.fromPeriodStart:
      final end = currentPeriod(
        startDay: periodStartDay,
        today: today.utcMidnight,
      ).end;
      return CalendarDay(end.year, end.month, end.day);
  }
}
