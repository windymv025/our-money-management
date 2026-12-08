import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';

DateTime _day(int year, int month, int day) => DateTime.utc(year, month, day);

void main() {
  periodLabelTests();

  group('currentPeriod', () {
    test('periods from day 1 are calendar months', () {
      final period = currentPeriod(
        startDay: 1,
        today: DateTime(2026, 11, 24, 10, 16),
      );
      expect(period.start, _day(2026, 11, 1));
      expect(period.end, _day(2026, 11, 30));
      expect(period.dayNumber, 24);
      expect(period.dayCount, 30);
    });

    test('on the start day, a new period begins', () {
      final period = currentPeriod(startDay: 5, today: DateTime(2026, 11, 5));
      expect(period.start, _day(2026, 11, 5));
      expect(period.end, _day(2026, 12, 4));
      expect(period.dayNumber, 1);
      expect(period.dayCount, 30);
    });

    test('after the start day, the period began this month', () {
      final period = currentPeriod(startDay: 5, today: DateTime(2026, 11, 24));
      expect(period.start, _day(2026, 11, 5));
      expect(period.end, _day(2026, 12, 4));
      expect(period.dayNumber, 20);
      expect(period.dayCount, 30);
    });

    test('before the start day, the period began last month', () {
      final period = currentPeriod(startDay: 5, today: DateTime(2026, 11, 4));
      expect(period.start, _day(2026, 10, 5));
      expect(period.end, _day(2026, 11, 4));
      expect(period.dayNumber, 31);
      expect(period.dayCount, 31);
    });

    test('a period across the new year, from either side', () {
      final inDecember = currentPeriod(
        startDay: 25,
        today: DateTime(2026, 12, 31),
      );
      expect(inDecember.start, _day(2026, 12, 25));
      expect(inDecember.end, _day(2027, 1, 24));
      expect(inDecember.dayNumber, 7);
      expect(inDecember.dayCount, 31);

      final inJanuary = currentPeriod(
        startDay: 25,
        today: DateTime(2027, 1, 3),
      );
      expect(inJanuary, inDecember.copyWithDay(10));
    });

    test('a January day before the start day goes back to December', () {
      final period = currentPeriod(startDay: 10, today: DateTime(2027, 1, 9));
      expect(period.start, _day(2026, 12, 10));
      expect(period.end, _day(2027, 1, 9));
      expect(period.dayNumber, 31);
    });

    test('February has 28 days, 29 in a leap year', () {
      final common = currentPeriod(startDay: 1, today: DateTime(2027, 2, 28));
      expect(common.end, _day(2027, 2, 28));
      expect(common.dayCount, 28);
      expect(common.dayNumber, 28);

      final leap = currentPeriod(startDay: 1, today: DateTime(2028, 2, 29));
      expect(leap.end, _day(2028, 2, 29));
      expect(leap.dayCount, 29);
      expect(leap.dayNumber, 29);
    });

    test('a period from day 28 through February', () {
      final period = currentPeriod(startDay: 28, today: DateTime(2027, 3, 2));
      expect(period.start, _day(2027, 2, 28));
      expect(period.end, _day(2027, 3, 27));
      expect(period.dayNumber, 3);
      expect(period.dayCount, 28);
    });

    test('only the calendar date of today counts, not its time', () {
      final morning = currentPeriod(startDay: 5, today: DateTime(2026, 11, 5));
      final night = currentPeriod(
        startDay: 5,
        today: DateTime(2026, 11, 5, 23, 59, 59),
      );
      final utc = currentPeriod(
        startDay: 5,
        today: DateTime.utc(2026, 11, 5, 23, 59),
      );
      expect(night, morning);
      expect(utc, morning);
    });

    test('every start day gives a period that holds today', () {
      final today = DateTime(2026, 3, 15);
      for (var startDay = 1; startDay <= 28; startDay++) {
        final period = currentPeriod(startDay: startDay, today: today);
        final day = _day(2026, 3, 15);
        expect(period.start.day, startDay, reason: '$startDay');
        expect(period.start.isAfter(day), isFalse, reason: '$startDay');
        expect(period.end.isBefore(day), isFalse, reason: '$startDay');
        expect(
          period.end.difference(period.start).inDays + 1,
          period.dayCount,
          reason: '$startDay',
        );
        expect(period.dayNumber, inInclusiveRange(1, period.dayCount));
      }
    });
  });

  test('a period reads as its days in logs', () {
    final period = currentPeriod(startDay: 5, today: DateTime(2026, 11, 24));
    expect(period.toString(), 'Period(2026-11-05 – 2026-12-04, day 20/30)');
  });

  group('periodOf', () {
    test('a day before the start day is in the period of last month', () {
      final period = periodOf(CalendarDay(2026, 11, 4), startDay: 5);
      expect(period.start, _day(2026, 10, 5));
      expect(period.end, _day(2026, 11, 4));
      expect(period.dayNumber, 31);
    });

    test('is the same as currentPeriod for that day', () {
      expect(
        periodOf(CalendarDay(2026, 11, 24), startDay: 5),
        currentPeriod(startDay: 5, today: DateTime(2026, 11, 24)),
      );
    });
  });

  group('Period.contains', () {
    final period = periodOf(CalendarDay(2026, 11, 4), startDay: 5);

    test('holds its first and last days and the days between', () {
      expect(period.contains(CalendarDay(2026, 10, 5)), isTrue);
      expect(period.contains(CalendarDay(2026, 10, 31)), isTrue);
      expect(period.contains(CalendarDay(2026, 11, 4)), isTrue);
    });

    test('does not hold the days around it', () {
      expect(period.contains(CalendarDay(2026, 10, 4)), isFalse);
      expect(period.contains(CalendarDay(2026, 11, 5)), isFalse);
    });
  });

  group('weekStartOf', () {
    final sunday = CalendarDay(2026, 11, 29);

    test('weeks start on Monday by default', () {
      expect(defaultWeekStartDay, DateTime.monday);
      expect(weekStartOf(sunday), CalendarDay(2026, 11, 23));
      expect(weekStartOf(CalendarDay(2026, 11, 23)), CalendarDay(2026, 11, 23));
    });

    test('a week from Sunday', () {
      expect(
        weekStartOf(sunday, weekStartDay: DateTime.sunday),
        CalendarDay(2026, 11, 29),
      );
      expect(
        weekStartOf(CalendarDay(2026, 11, 28), weekStartDay: DateTime.sunday),
        CalendarDay(2026, 11, 22),
      );
    });

    test('the days a week can start on: Monday to Sunday, in order', () {
      expect(weekStartDays, [1, 2, 3, 4, 5, 6, 7]);
      expect(weekStartDays.first, DateTime.monday);
      expect(weekStartDays.last, DateTime.sunday);
      expect(() => weekStartDays.add(8), throwsUnsupportedError);
      for (final day in weekStartDays) {
        expect(isWeekStartDay(day), isTrue);
      }
      for (final day in [0, 8, -1, 100]) {
        expect(isWeekStartDay(day), isFalse);
      }
    });

    test('a week across the new year', () {
      expect(weekStartOf(CalendarDay(2027, 1, 1)), CalendarDay(2026, 12, 28));
    });

    test('every day of a week has the same start', () {
      for (var start = DateTime.monday; start <= DateTime.sunday; start++) {
        final first = weekStartOf(sunday, weekStartDay: start);
        expect(first.weekday, start);
        for (var offset = 0; offset < DateTime.daysPerWeek; offset++) {
          expect(
            weekStartOf(first.addDays(offset), weekStartDay: start),
            first,
          );
        }
      }
    });
  });
}

extension on Period {
  /// The same period with [dayNumber] as today.
  Period copyWithDay(int dayNumber) =>
      Period(start: start, end: end, dayNumber: dayNumber, dayCount: dayCount);
}

void periodLabelTests() {
  group('periodLabelOf', () {
    test('is YYYY-MM of the month that holds the first day', () {
      expect(
        periodLabelOf(currentPeriod(startDay: 1, today: DateTime(2026, 12, 8))),
        '2026-12',
      );
      // A period from day 5 that holds 3 December began on 5 November.
      expect(
        periodLabelOf(currentPeriod(startDay: 5, today: DateTime(2026, 12, 3))),
        '2026-11',
      );
      expect(
        periodLabelOf(currentPeriod(startDay: 5, today: DateTime(2026, 12, 5))),
        '2026-12',
      );
      expect(
        periodLabelOf(currentPeriod(startDay: 28, today: DateTime(2027, 1, 2))),
        '2026-12',
      );
    });

    test('pads the month to two digits', () {
      expect(
        periodLabelOf(currentPeriod(startDay: 1, today: DateTime(2026, 3, 9))),
        '2026-03',
      );
    });
  });

  group('isPeriodLabel', () {
    test('is true for YYYY-MM only', () {
      expect(isPeriodLabel('2026-12'), isTrue);
      expect(isPeriodLabel('2026-00'), isFalse);
      expect(isPeriodLabel('2026-13'), isFalse);
      expect(isPeriodLabel('2026-1'), isFalse);
      expect(isPeriodLabel('2026-12-01'), isFalse);
    });
  });
}
