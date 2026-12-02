import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/period/calendar_day.dart';

void main() {
  group('CalendarDay.tryParse', () {
    test('reads a YYYY-MM-DD day', () {
      final day = CalendarDay.tryParse('2026-11-30');
      expect(day, CalendarDay(2026, 11, 30));
      expect(day?.year, 2026);
      expect(day?.month, 11);
      expect(day?.day, 30);
    });

    test('accepts February 29 in a leap year', () {
      expect(CalendarDay.tryParse('2028-02-29'), CalendarDay(2028, 2, 29));
    });

    test('returns null for a day that does not exist or another shape', () {
      for (final text in [
        '2026-02-29',
        '2026-2-1',
        '2026-13-01',
        '2026-00-10',
        '2026-04-31',
        '2026-11-00',
        '26-11-30',
        '2026-11-30T00:00:00Z',
        ' 2026-11-30',
        '2026/11/30',
        '',
      ]) {
        expect(CalendarDay.tryParse(text), isNull, reason: text);
      }
    });
  });

  test('a day reads as YYYY-MM-DD', () {
    expect(CalendarDay(2026, 3, 7).iso, '2026-03-07');
    expect(CalendarDay(2026, 3, 7).toString(), '2026-03-07');
    expect(CalendarDay(987, 1, 1).iso, '0987-01-01');
  });

  test('a day out of range rolls over', () {
    expect(CalendarDay(2026, 2, 29), CalendarDay(2026, 3, 1));
    expect(CalendarDay(2026, 13, 1), CalendarDay(2027, 1, 1));
  });

  test('localDateOf takes the day of the local calendar', () {
    final moment = DateTime.utc(2026, 11, 29, 20);
    final local = moment.toLocal();
    expect(
      CalendarDay.localDateOf(moment),
      CalendarDay(local.year, local.month, local.day),
    );
    expect(
      CalendarDay.localDateOf(DateTime(2026, 11, 30, 23, 59)),
      CalendarDay(2026, 11, 30),
    );
    // Given in UTC, the moment must still be read on the local calendar.
    expect(
      CalendarDay.localDateOf(DateTime(2026, 11, 30, 0, 30).toUtc()),
      CalendarDay(2026, 11, 30),
    );
  });

  test('weekday', () {
    expect(CalendarDay(2026, 11, 29).weekday, DateTime.sunday);
    expect(CalendarDay(2026, 11, 30).weekday, DateTime.monday);
  });

  test('addDays crosses months and years', () {
    expect(CalendarDay(2026, 11, 30).addDays(1), CalendarDay(2026, 12, 1));
    expect(CalendarDay(2027, 1, 1).addDays(-1), CalendarDay(2026, 12, 31));
    expect(CalendarDay(2028, 2, 28).addDays(1), CalendarDay(2028, 2, 29));
    expect(CalendarDay(2026, 3, 1).addDays(0), CalendarDay(2026, 3, 1));
  });

  test('utcMidnight', () {
    expect(CalendarDay(2026, 11, 30).utcMidnight, DateTime.utc(2026, 11, 30));
  });

  test('days compare and sort by date', () {
    final days = [
      CalendarDay(2026, 12, 1),
      CalendarDay(2025, 12, 31),
      CalendarDay(2026, 11, 30),
      CalendarDay(2026, 2, 15),
    ]..sort();
    expect(days.map((day) => day.iso), [
      '2025-12-31',
      '2026-02-15',
      '2026-11-30',
      '2026-12-01',
    ]);
    expect(CalendarDay(2026, 1, 1).isBefore(CalendarDay(2026, 1, 2)), isTrue);
    expect(CalendarDay(2026, 1, 2).isAfter(CalendarDay(2026, 1, 1)), isTrue);
    expect(CalendarDay(2026, 1, 1).isAfter(CalendarDay(2026, 1, 1)), isFalse);
    expect(CalendarDay(2026, 1, 1).hashCode, CalendarDay(2026, 1, 1).hashCode);
  });
}
