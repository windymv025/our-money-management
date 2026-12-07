import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/recurrence.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';

import '../../support/ledger_fixtures.dart';

List<String> _days(RecurringRule rule, CalendarDay through, {int? limit}) => [
  for (final d in occurrenceDays(rule, through, limit: limit)) d.iso,
];

void main() {
  group('occurrenceDays', () {
    test('every month from the 5th: one day per month up to the day given '
        '(included)', () {
      final rule = recurringRule('r', startOn: CalendarDay(2026, 1, 5));
      expect(_days(rule, CalendarDay(2026, 3, 10)), [
        '2026-01-05',
        '2026-02-05',
        '2026-03-05',
      ]);
      expect(_days(rule, CalendarDay(2026, 3, 5)).last, '2026-03-05');
      expect(_days(rule, CalendarDay(2026, 3, 4)).last, '2026-02-05');
      expect(_days(rule, CalendarDay(2026, 1, 4)), isEmpty);
    });

    test('the 31st falls on the last day of a shorter month, counted from '
        'the start day, never carried on', () {
      final rule = recurringRule('r', startOn: CalendarDay(2026, 1, 31));
      expect(_days(rule, CalendarDay(2026, 6, 30)), [
        '2026-01-31',
        '2026-02-28',
        '2026-03-31',
        '2026-04-30',
        '2026-05-31',
        '2026-06-30',
      ]);
    });

    test('the 29th and the 30th: February takes its last day', () {
      expect(
        _days(
          recurringRule('r', startOn: CalendarDay(2026, 1, 30)),
          CalendarDay(2026, 3, 31),
        ),
        ['2026-01-30', '2026-02-28', '2026-03-30'],
      );
      expect(
        _days(
          recurringRule('r', startOn: CalendarDay(2028, 1, 29)),
          CalendarDay(2028, 3, 31),
        ),
        ['2028-01-29', '2028-02-29', '2028-03-29'],
      );
    });

    test('29 February every year: 28 February in a year that is not a leap '
        'year, 29 February again in the next leap year', () {
      final rule = recurringRule(
        'r',
        unit: RecurrenceUnit.year,
        startOn: CalendarDay(2024, 2, 29),
      );
      expect(_days(rule, CalendarDay(2028, 12, 31)), [
        '2024-02-29',
        '2025-02-28',
        '2026-02-28',
        '2027-02-28',
        '2028-02-29',
      ]);
    });

    test('every 2 months and every 3 months cross the year', () {
      expect(
        _days(
          recurringRule('r', interval: 2, startOn: CalendarDay(2026, 11, 15)),
          CalendarDay(2027, 5, 15),
        ),
        ['2026-11-15', '2027-01-15', '2027-03-15', '2027-05-15'],
      );
      expect(
        _days(
          recurringRule('r', interval: 12, startOn: CalendarDay(2026, 3, 1)),
          CalendarDay(2028, 3, 1),
        ),
        ['2026-03-01', '2027-03-01', '2028-03-01'],
      );
    });

    test('days and weeks add whole days', () {
      expect(
        _days(
          recurringRule(
            'r',
            unit: RecurrenceUnit.day,
            interval: 10,
            startOn: CalendarDay(2026, 2, 20),
          ),
          CalendarDay(2026, 3, 22),
        ),
        ['2026-02-20', '2026-03-02', '2026-03-12', '2026-03-22'],
      );
      expect(
        _days(
          recurringRule(
            'r',
            unit: RecurrenceUnit.week,
            interval: 2,
            startOn: CalendarDay(2026, 12, 28),
          ),
          CalendarDay(2027, 1, 30),
        ),
        ['2026-12-28', '2027-01-11', '2027-01-25'],
      );
    });

    test('only days from effective_from on, and never before start_on', () {
      final edited = recurringRule(
        'r',
        startOn: CalendarDay(2026, 1, 5),
        effectiveFrom: CalendarDay(2026, 3, 6),
        version: 2,
      );
      expect(_days(edited, CalendarDay(2026, 5, 31)), [
        '2026-04-05',
        '2026-05-05',
      ]);
      // On the effective day itself.
      final on = recurringRule(
        'r',
        startOn: CalendarDay(2026, 1, 5),
        effectiveFrom: CalendarDay(2026, 3, 5),
      );
      expect(_days(on, CalendarDay(2026, 3, 31)), ['2026-03-05']);
      // An effective day before the start day.
      final early = recurringRule(
        'r',
        startOn: CalendarDay(2026, 3, 5),
        effectiveFrom: CalendarDay(2026, 1, 1),
      );
      expect(_days(early, CalendarDay(2026, 3, 31)), ['2026-03-05']);
    });

    test('a far effective day is reached without walking every day', () {
      final rule = recurringRule(
        'r',
        unit: RecurrenceUnit.day,
        startOn: CalendarDay(1990, 1, 1),
        effectiveFrom: CalendarDay(2026, 12, 1),
      );
      expect(_days(rule, CalendarDay(2026, 12, 3)), [
        '2026-12-01',
        '2026-12-02',
        '2026-12-03',
      ]);
      final monthly = recurringRule(
        'r',
        startOn: CalendarDay(2000, 1, 31),
        effectiveFrom: CalendarDay(2026, 2, 1),
      );
      expect(_days(monthly, CalendarDay(2026, 3, 31)), [
        '2026-02-28',
        '2026-03-31',
      ]);
    });

    test('limit stops after that many days', () {
      final rule = recurringRule(
        'r',
        unit: RecurrenceUnit.day,
        startOn: CalendarDay(2026, 1, 1),
      );
      expect(_days(rule, CalendarDay(2026, 12, 31), limit: 3), [
        '2026-01-01',
        '2026-01-02',
        '2026-01-03',
      ]);
      expect(
        occurrenceDays(
          rule,
          CalendarDay(2030, 1, 1),
          limit: maxOccurrencesPerRun,
        ).length,
        maxOccurrencesPerRun,
      );
    });
  });

  group('generationHorizon', () {
    test('on the exact day: today', () {
      final rule = recurringRule('r');
      expect(
        generationHorizon(rule, CalendarDay(2026, 3, 10), 1),
        CalendarDay(2026, 3, 10),
      );
    });

    test('from the first day of the period: the last day of the current '
        'period', () {
      final rule = recurringRule(
        'r',
        showMode: RecurrenceShowMode.fromPeriodStart,
      );
      expect(
        generationHorizon(rule, CalendarDay(2026, 3, 10), 1),
        CalendarDay(2026, 3, 31),
      );
      // A period that starts on the 15th.
      expect(
        generationHorizon(rule, CalendarDay(2026, 3, 10), 15),
        CalendarDay(2026, 3, 14),
      );
      expect(
        generationHorizon(rule, CalendarDay(2026, 3, 20), 15),
        CalendarDay(2026, 4, 14),
      );
      expect(
        generationHorizon(rule, CalendarDay(2026, 12, 20), 1),
        CalendarDay(2026, 12, 31),
      );
    });
  });
}
