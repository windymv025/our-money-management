import 'package:meta/meta.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';

/// A range of calendar days, both ends included.
@immutable
final class DayRange {
  /// Creates the range from [first] to [last].
  const new(this.first, this.last);

  /// The first day.
  final CalendarDay first;

  /// The last day.
  final CalendarDay last;

  /// How many days the range has, both ends included.
  int get dayCount => last.utcMidnight.difference(first.utcMidnight).inDays + 1;

  /// Whether [day] is in the range.
  bool contains(CalendarDay day) =>
      day.compareTo(first) >= 0 && day.compareTo(last) <= 0;

  @override
  bool operator ==(Object other) =>
      other is DayRange && other.first == first && other.last == last;

  @override
  int get hashCode => Object.hash(first, last);

  @override
  String toString() => 'DayRange($first – $last)';
}

/// The period (Kỳ) that holds [day] when periods start on day [startDay]
/// (1 to 28) of each month ([periodOf]).
DayRange periodRangeOf(CalendarDay day, {required int startDay}) {
  final period = periodOf(day, startDay: startDay);
  return DayRange(_dayOf(period.start), _dayOf(period.end));
}

/// The period after (or, with [step] −1, before) [range], a period.
DayRange shiftPeriod(DayRange range, int step, {required int startDay}) {
  final start = range.first;
  return periodRangeOf(
    CalendarDay(start.year, start.month + step, startDay),
    startDay: startDay,
  );
}

/// Year [year] of the reports: from the start day of January's period of
/// [year] to the day before that day in the next year, so 12 periods; with
/// [startDay] 1 the calendar year.
DayRange yearRange(int year, {required int startDay}) => DayRange(
  CalendarDay(year, 1, startDay),
  CalendarDay(year + 1, 1, startDay).addDays(-1),
);

/// The year [day] belongs to ([yearRange]): the year of the first day of
/// its period, so a period belongs to one year only.
int yearOf(CalendarDay day, {required int startDay}) =>
    periodRangeOf(day, startDay: startDay).first.year;

CalendarDay _dayOf(DateTime midnight) =>
    CalendarDay(midnight.year, midnight.month, midnight.day);
