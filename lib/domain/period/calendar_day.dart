import 'package:meta/meta.dart';

/// A calendar day with no time and no time zone, such as the `occurred_on`
/// of a transaction (AD-9), written `YYYY-MM-DD`.
///
/// The day is the source of truth for grouping by day, week and period. It
/// is never derived from a moment in time, except by [CalendarDay.localDateOf]
/// when a transaction is created "now".
@immutable
final class CalendarDay implements Comparable<CalendarDay> {
  /// The day [day] of [month] of [year]. A month or day out of range rolls
  /// over as with `DateTime.utc`: `CalendarDay(2026, 2, 29)` is 2026-03-01.
  /// Use [tryParse] to check a day read from data.
  factory(int year, int month, int day) {
    final date = DateTime.utc(year, month, day);
    return CalendarDay._(date.year, date.month, date.day);
  }

  const new _(this.year, this.month, this.day);

  /// The day of the device's local calendar at [moment]. Only for a
  /// transaction created "now"; never to read the day back from
  /// `occurred_at`.
  factory localDateOf(DateTime moment) {
    final local = moment.toLocal();
    return CalendarDay._(local.year, local.month, local.day);
  }

  /// The day written in [text] as exactly `YYYY-MM-DD`, or `null` when
  /// [text] has another shape or names a day that does not exist (for
  /// example `2026-02-29` or `2026-13-01`).
  static CalendarDay? tryParse(String text) {
    final match = _isoFormat.firstMatch(text);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return CalendarDay._(year, month, day);
  }

  static final RegExp _isoFormat = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// The year, for example 2026.
  final int year;

  /// The month, 1 to 12.
  final int month;

  /// The day of the month, 1 to 31.
  final int day;

  /// The day as `YYYY-MM-DD`, the form stored in `occurred_on`.
  String get iso =>
      '${year.toString().padLeft(4, '0')}-${_two(month)}-${_two(day)}';

  /// The day of the week, `DateTime.monday` (1) to `DateTime.sunday` (7).
  int get weekday => utcMidnight.weekday;

  /// UTC midnight at the start of this day, to compute with `DateTime`
  /// without daylight saving time shifting the day.
  DateTime get utcMidnight => DateTime.utc(year, month, day);

  /// The day [days] days later, or earlier when [days] is negative.
  CalendarDay addDays(int days) => CalendarDay(year, month, day + days);

  /// Whether this day comes before [other].
  bool isBefore(CalendarDay other) => compareTo(other) < 0;

  /// Whether this day comes after [other].
  bool isAfter(CalendarDay other) => compareTo(other) > 0;

  @override
  int compareTo(CalendarDay other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      other is CalendarDay &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => iso;

  static String _two(int value) => value.toString().padLeft(2, '0');
}
