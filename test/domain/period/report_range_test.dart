import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/period/report_range.dart';

DayRange _range(int y1, int m1, int d1, int y2, int m2, int d2) =>
    DayRange(CalendarDay(y1, m1, d1), CalendarDay(y2, m2, d2));

final CalendarDay _nov24 = CalendarDay(2026, 11, 24);

DayRange _of(
  ReportRangeKind kind,
  CalendarDay anchor, {
  int startDay = 5,
  int weekStartDay = DateTime.monday,
}) =>
    reportRangeOf(kind, anchor, startDay: startDay, weekStartDay: weekStartDay);

DayRange _shift(
  DayRange range,
  ReportRangeKind kind,
  int step, {
  int startDay = 5,
  int weekStartDay = DateTime.monday,
}) => shiftReportRange(
  range,
  kind,
  step,
  startDay: startDay,
  weekStartDay: weekStartDay,
);

void main() {
  group('DayRange', () {
    test('dayCount counts both ends, across a month and a year', () {
      expect(_range(2026, 11, 10, 2026, 11, 12).dayCount, 3);
      expect(_range(2026, 11, 24, 2026, 11, 24).dayCount, 1);
      expect(_range(2026, 12, 30, 2027, 1, 2).dayCount, 4);
      expect(_range(2026, 1, 5, 2027, 1, 4).dayCount, 365);
    });
  });

  group('reportRangeOf', () {
    test('a week runs 7 days from the first day of the week', () {
      expect(
        _of(ReportRangeKind.week, _nov24),
        _range(2026, 11, 23, 2026, 11, 29),
      );
      expect(
        _of(ReportRangeKind.week, _nov24, weekStartDay: DateTime.sunday),
        _range(2026, 11, 22, 2026, 11, 28),
      );
      // On the first day of the week itself.
      expect(
        _of(
          ReportRangeKind.week,
          CalendarDay(2026, 11, 22),
          weekStartDay: DateTime.sunday,
        ),
        _range(2026, 11, 22, 2026, 11, 28),
      );
    });

    test('a period from day 5 and from day 25', () {
      expect(
        _of(ReportRangeKind.period, _nov24),
        _range(2026, 11, 5, 2026, 12, 4),
      );
      expect(
        _of(ReportRangeKind.period, _nov24, startDay: 25),
        _range(2026, 10, 25, 2026, 11, 24),
      );
    });

    test("a year is 12 periods from January's period", () {
      expect(_of(ReportRangeKind.year, _nov24), _range(2026, 1, 5, 2027, 1, 4));
      // 2 January 2026 is in the period from 5 December 2025: year 2025.
      expect(
        _of(ReportRangeKind.year, CalendarDay(2026, 1, 2)),
        _range(2025, 1, 5, 2026, 1, 4),
      );
      expect(
        _of(ReportRangeKind.year, _nov24, startDay: 1),
        _range(2026, 1, 1, 2026, 12, 31),
      );
    });

    test('a custom range has no rule from a day', () {
      expect(() => _of(ReportRangeKind.custom, _nov24), throwsArgumentError);
    });
  });

  group('shiftReportRange', () {
    test('weeks move 7 days, across a year', () {
      final week = _of(ReportRangeKind.week, _nov24);
      expect(
        _shift(week, ReportRangeKind.week, 1),
        _range(2026, 11, 30, 2026, 12, 6),
      );
      expect(
        _shift(week, ReportRangeKind.week, -1),
        _range(2026, 11, 16, 2026, 11, 22),
      );
      final lastWeek = _of(ReportRangeKind.week, CalendarDay(2026, 12, 30));
      expect(
        _shift(lastWeek, ReportRangeKind.week, 1),
        _range(2027, 1, 4, 2027, 1, 10),
      );
    });

    test('weeks from Sunday stay on Sundays', () {
      final week = _of(
        ReportRangeKind.week,
        _nov24,
        weekStartDay: DateTime.sunday,
      );
      final next = _shift(
        week,
        ReportRangeKind.week,
        1,
        weekStartDay: DateTime.sunday,
      );
      expect(next, _range(2026, 11, 29, 2026, 12, 5));
      expect(next.first.weekday, DateTime.sunday);
    });

    test('periods move one period, across a year, from day 25 too', () {
      final period = _of(ReportRangeKind.period, _nov24);
      expect(
        _shift(period, ReportRangeKind.period, -1),
        _range(2026, 10, 5, 2026, 11, 4),
      );
      final december = _range(2026, 12, 5, 2027, 1, 4);
      expect(
        _shift(december, ReportRangeKind.period, 1),
        _range(2027, 1, 5, 2027, 2, 4),
      );
      final from25 = _of(ReportRangeKind.period, _nov24, startDay: 25);
      expect(
        _shift(from25, ReportRangeKind.period, 1, startDay: 25),
        _range(2026, 11, 25, 2026, 12, 24),
      );
      expect(
        _shift(from25, ReportRangeKind.period, -2, startDay: 25),
        _range(2026, 8, 25, 2026, 9, 24),
      );
    });

    test('years move one year', () {
      final year = _of(ReportRangeKind.year, _nov24);
      expect(
        _shift(year, ReportRangeKind.year, 1),
        _range(2027, 1, 5, 2028, 1, 4),
      );
      expect(
        _shift(year, ReportRangeKind.year, -1),
        _range(2025, 1, 5, 2026, 1, 4),
      );
    });

    test('a custom range moves by its own number of days', () {
      final custom = _range(2026, 11, 10, 2026, 11, 12);
      expect(
        _shift(custom, ReportRangeKind.custom, 1),
        _range(2026, 11, 13, 2026, 11, 15),
      );
      expect(
        _shift(custom, ReportRangeKind.custom, -1),
        _range(2026, 11, 7, 2026, 11, 9),
      );
      final acrossYear = _range(2026, 12, 30, 2027, 1, 2);
      expect(
        _shift(acrossYear, ReportRangeKind.custom, 1),
        _range(2027, 1, 3, 2027, 1, 6),
      );
    });
  });

  group('calendarWeeks', () {
    test('the period 05/11 – 04/12 from Monday: 5 weeks from 02/11', () {
      final weeks = calendarWeeks(
        _range(2026, 11, 5, 2026, 12, 4),
        weekStartDay: DateTime.monday,
      );
      expect(weeks, hasLength(5));
      expect(weeks.first.first, CalendarDay(2026, 11, 2));
      expect(weeks.last.last, CalendarDay(2026, 12, 6));
      for (final week in weeks) {
        expect(week, hasLength(7));
        expect(week.first.weekday, DateTime.monday);
      }
      // Day after day, no gap.
      final days = [for (final week in weeks) ...week];
      for (var i = 1; i < days.length; i++) {
        expect(days[i], days[i - 1].addDays(1));
      }
    });

    test('weeks from Sunday start on the Sunday before', () {
      final weeks = calendarWeeks(
        _range(2026, 11, 5, 2026, 12, 4),
        weekStartDay: DateTime.sunday,
      );
      expect(weeks.first.first, CalendarDay(2026, 11, 1));
      expect(weeks.last.last, CalendarDay(2026, 12, 5));
      expect(weeks, hasLength(5));
      expect(weeks.first.first.weekday, DateTime.sunday);
    });

    test('a week is one row; a year about 53', () {
      expect(
        calendarWeeks(
          _range(2026, 11, 23, 2026, 11, 29),
          weekStartDay: DateTime.monday,
        ),
        hasLength(1),
      );
      expect(
        calendarWeeks(
          _range(2026, 1, 5, 2027, 1, 4),
          weekStartDay: DateTime.monday,
        ),
        hasLength(53),
      );
    });
  });

  group('weeksIn', () {
    test('the period 05/11 – 04/12 from Monday: 5 weeks, the first and '
        'the last cut at the period, oldest first', () {
      expect(
        weeksIn(
          _range(2026, 11, 5, 2026, 12, 4),
          weekStartDay: DateTime.monday,
        ),
        [
          _range(2026, 11, 5, 2026, 11, 8),
          _range(2026, 11, 9, 2026, 11, 15),
          _range(2026, 11, 16, 2026, 11, 22),
          _range(2026, 11, 23, 2026, 11, 29),
          _range(2026, 11, 30, 2026, 12, 4),
        ],
      );
    });

    test('from Sunday: 05/11 – 07/11, then 08/11 – 14/11', () {
      final weeks = weeksIn(
        _range(2026, 11, 5, 2026, 12, 4),
        weekStartDay: DateTime.sunday,
      );
      expect(weeks.first, _range(2026, 11, 5, 2026, 11, 7));
      expect(weeks[1], _range(2026, 11, 8, 2026, 11, 14));
      expect(weeks.last, _range(2026, 11, 29, 2026, 12, 4));
      expect(weeks, hasLength(5));
    });

    test('a week is itself; a year about 53 weeks with no gap', () {
      expect(
        weeksIn(
          _range(2026, 11, 23, 2026, 11, 29),
          weekStartDay: DateTime.monday,
        ),
        [_range(2026, 11, 23, 2026, 11, 29)],
      );
      final year = _range(2026, 1, 5, 2027, 1, 4);
      final weeks = weeksIn(year, weekStartDay: DateTime.monday);
      expect(weeks, hasLength(53));
      expect(weeks.first.first, year.first);
      expect(weeks.last.last, year.last);
      for (var i = 1; i < weeks.length; i++) {
        expect(weeks[i].first, weeks[i - 1].last.addDays(1));
      }
      expect(weeks.fold(0, (sum, week) => sum + week.dayCount), year.dayCount);
    });

    test('a single day is one week of one day', () {
      expect(
        weeksIn(
          _range(2026, 11, 24, 2026, 11, 24),
          weekStartDay: DateTime.monday,
        ),
        [_range(2026, 11, 24, 2026, 11, 24)],
      );
    });
  });

  group('periodsIn', () {
    test('a year from day 5: its 12 periods, 05/01 – 04/02 first', () {
      final periods = periodsIn(_range(2026, 1, 5, 2027, 1, 4), startDay: 5);
      expect(periods, hasLength(12));
      expect(periods.first, _range(2026, 1, 5, 2026, 2, 4));
      expect(periods[10], _range(2026, 11, 5, 2026, 12, 4));
      expect(periods.last, _range(2026, 12, 5, 2027, 1, 4));
    });

    test('a custom range: its periods, cut at its ends', () {
      expect(periodsIn(_range(2026, 11, 20, 2026, 12, 10), startDay: 5), [
        _range(2026, 11, 20, 2026, 12, 4),
        _range(2026, 12, 5, 2026, 12, 10),
      ]);
    });
  });

  group('exactKindOf', () {
    ReportRangeKind kindOf(DayRange range, {int weekStartDay = 1}) =>
        exactKindOf(range, startDay: 5, weekStartDay: weekStartDay);

    test('a whole week of the household, a whole period, or custom', () {
      expect(kindOf(_range(2026, 11, 16, 2026, 11, 22)), ReportRangeKind.week);
      expect(
        kindOf(
          _range(2026, 11, 15, 2026, 11, 21),
          weekStartDay: DateTime.sunday,
        ),
        ReportRangeKind.week,
      );
      expect(kindOf(_range(2026, 11, 5, 2026, 12, 4)), ReportRangeKind.period);
      // A week cut at the period, and 7 days not from Monday.
      expect(kindOf(_range(2026, 11, 5, 2026, 11, 8)), ReportRangeKind.custom);
      expect(
        kindOf(_range(2026, 11, 17, 2026, 11, 23)),
        ReportRangeKind.custom,
      );
      // A calendar month is not a period from day 5.
      expect(kindOf(_range(2026, 11, 1, 2026, 11, 30)), ReportRangeKind.custom);
    });
  });
}
