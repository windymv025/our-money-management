import 'package:meta/meta.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// A period (Kỳ, FR-23): from its first day to its last day, both calendar
/// days, and where a given day falls in it.
///
/// Days are UTC midnights used as plain calendar days, so daylight saving
/// time never shifts them.
@immutable
final class Period {
  /// Creates a period.
  const new({
    required this.start,
    required this.end,
    required this.dayNumber,
    required this.dayCount,
  });

  /// The first day.
  final DateTime start;

  /// The last day.
  final DateTime end;

  /// Which day of the period "today" is, counting from 1.
  final int dayNumber;

  /// How many days the period has.
  final int dayCount;

  /// Whether [day] falls in this period, from [start] to [end] included.
  bool contains(CalendarDay day) {
    final midnight = day.utcMidnight;
    return !midnight.isBefore(start) && !midnight.isAfter(end);
  }

  @override
  bool operator ==(Object other) =>
      other is Period &&
      other.start == start &&
      other.end == end &&
      other.dayNumber == dayNumber &&
      other.dayCount == dayCount;

  @override
  int get hashCode => Object.hash(start, end, dayNumber, dayCount);

  @override
  String toString() =>
      'Period(${_day(start)} – ${_day(end)}, day $dayNumber/$dayCount)';

  static String _day(DateTime day) =>
      '${day.year}-${_two(day.month)}-${_two(day.day)}';

  static String _two(int value) => value.toString().padLeft(2, '0');
}

/// The period that holds [today] when periods start on day [startDay] (1 to
/// 28) of each month.
///
/// Only the calendar date of [today] counts (its year, month and day), not
/// its time or time zone. When [today] is on or after day [startDay] of its
/// month, the period runs from that day to the day before day [startDay] of
/// the next month; otherwise it began on day [startDay] of the month
/// before. Every month has day [startDay] because it is at most 28.
Period currentPeriod({required int startDay, required DateTime today}) {
  assert(startDay >= 1 && startDay <= 28, 'startDay must be 1 to 28');
  final day = DateTime.utc(today.year, today.month, today.day);
  final startMonth = today.day >= startDay ? today.month : today.month - 1;
  // DateTime.utc rolls month 0 and month 13 into the year before or after.
  final start = DateTime.utc(today.year, startMonth, startDay);
  final nextStart = DateTime.utc(start.year, start.month + 1, startDay);
  final end = DateTime.utc(nextStart.year, nextStart.month, nextStart.day - 1);
  return Period(
    start: start,
    end: end,
    dayNumber: _daysBetween(start, day) + 1,
    dayCount: _daysBetween(start, nextStart),
  );
}

/// Whole days from [from] to [to], both UTC midnights.
int _daysBetween(DateTime from, DateTime to) => to.difference(from).inDays;

/// The first day of the week when the household has not chosen one: Monday.
const int defaultWeekStartDay = DateTime.monday;

/// The days a week can start on, in the order the household settings offer
/// them: `DateTime.monday` (1) to `DateTime.sunday` (7).
final List<int> weekStartDays = List.unmodifiable([
  for (var day = DateTime.monday; day <= DateTime.sunday; day++) day,
]);

/// Whether [day] can be the first day of the week: `DateTime.monday` to
/// `DateTime.sunday`.
bool isWeekStartDay(int day) =>
    day >= DateTime.monday && day <= DateTime.sunday;

/// The period that holds [day] when periods start on day [startDay] (1 to
/// 28) of each month; [Period.dayNumber] is the place of [day] in it.
///
/// Group transactions by their `occurred_on` day only (AD-9), never by
/// `occurred_at`.
Period periodOf(CalendarDay day, {required int startDay}) =>
    currentPeriod(startDay: startDay, today: day.utcMidnight);

/// The first day of the week that holds [day], when weeks start on
/// [weekStartDay] (`DateTime.monday` to `DateTime.sunday`).
CalendarDay weekStartOf(
  CalendarDay day, {
  int weekStartDay = defaultWeekStartDay,
}) {
  assert(
    weekStartDay >= DateTime.monday && weekStartDay <= DateTime.sunday,
    'weekStartDay must be DateTime.monday to DateTime.sunday',
  );
  return day.addDays(-((day.weekday - weekStartDay) % DateTime.daysPerWeek));
}

/// The label of [period] (Story 10.1): `YYYY-MM` of the month that holds its
/// first day. Budgets are stored under it, so changing the period start day
/// moves the boundaries of a period but not the label of its budgets.
String periodLabelOf(Period period) {
  final start = period.start;
  return '${start.year.toString().padLeft(4, '0')}-'
      '${start.month.toString().padLeft(2, '0')}';
}

final RegExp _periodLabel = RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$');

/// Whether [label] has the shape of a period label: `YYYY-MM`.
bool isPeriodLabel(String label) => _periodLabel.hasMatch(label);
