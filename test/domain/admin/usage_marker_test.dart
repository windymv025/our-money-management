import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/admin/usage_marker.dart';

void main() {
  group('vietnamDay', () {
    test('changes day at 00:00 in Vietnam, whatever zone the device is in', () {
      // 16:59:59 UTC is 23:59:59 in Vietnam; one second later it is the next
      // day.
      expect(vietnamDay(DateTime.utc(2026, 12, 15, 16, 59, 59)), '2026-12-15');
      expect(vietnamDay(DateTime.utc(2026, 12, 15, 17)), '2026-12-16');
    });

    test('is the same instant on any device zone', () {
      final instant = DateTime.utc(2026, 12, 15, 20, 30);
      // The same moment written in a zone 5 hours behind and 9 ahead.
      final behind = instant.subtract(const Duration(hours: 5));
      expect(vietnamDay(instant), '2026-12-16');
      expect(vietnamDay(instant.toLocal()), '2026-12-16');
      expect(
        vietnamDay(behind.add(const Duration(hours: 5))),
        vietnamDay(instant),
      );
    });

    test('crosses a month and a year', () {
      expect(vietnamDay(DateTime.utc(2026, 12, 31, 17)), '2027-01-01');
      expect(vietnamDay(DateTime.utc(2026, 2, 28, 20)), '2026-03-01');
    });

    test('names the month and the day number', () {
      expect(usageMonthOf('2026-12-16'), '2026-12');
      expect(usageDayNumberOf('2026-12-06'), 6);
      expect(usageDayNumberOf('2026-12-31'), 31);
    });
  });

  group('shouldWriteUsageMarker', () {
    bool decide({
      bool enabled = true,
      bool signedIn = true,
      String today = '2026-12-16',
      String? last,
    }) => shouldWriteUsageMarker(
      enabled: enabled,
      signedIn: signedIn,
      today: today,
      lastActiveDay: last,
    );

    test('writes on a new day with the flag on and a user', () {
      expect(decide(), isTrue);
      expect(decide(last: '2026-12-15'), isTrue);
    });

    test('does not write twice on the same day', () {
      expect(decide(last: '2026-12-16'), isFalse);
    });

    test('does not write with the flag off or nobody signed in', () {
      expect(decide(enabled: false), isFalse);
      expect(decide(signedIn: false), isFalse);
    });
  });

  group('shouldWriteRecordedMarker', () {
    bool decide({
      bool enabled = true,
      bool signedIn = true,
      String? last,
      int writes = 0,
    }) => shouldWriteRecordedMarker(
      enabled: enabled,
      signedIn: signedIn,
      today: '2026-12-16',
      lastRecordedDay: last,
      writesToday: writes,
    );

    test('writes the first time of the day', () {
      expect(decide(), isTrue);
      expect(decide(last: '2026-12-15', writes: 1), isTrue);
    });

    test('does not write again on the same day', () {
      expect(decide(last: '2026-12-16'), isFalse);
    });

    test('never makes more than two marker writes a day', () {
      expect(maxUsageMarkerWritesPerDay, 2);
      expect(decide(writes: 1), isTrue);
      expect(decide(writes: 2), isFalse);
    });

    test('does not write with the flag off or nobody signed in', () {
      expect(decide(enabled: false), isFalse);
      expect(decide(signedIn: false), isFalse);
    });
  });

  group('UsageMarkerState', () {
    test('counts the writes of one day and starts again on the next', () {
      var state = UsageMarkerState.empty.afterActive('2026-12-16');
      expect(state.writesOn('2026-12-16'), 1);
      state = state.afterRecorded('2026-12-16');
      expect(state.writesOn('2026-12-16'), 2);
      expect(state.lastActiveDay, '2026-12-16');
      expect(state.lastRecordedDay, '2026-12-16');
      expect(state.writesOn('2026-12-17'), 0);
      state = state.afterActive('2026-12-17');
      expect(state.writesOn('2026-12-17'), 1);
      expect(state.lastRecordedDay, '2026-12-16');
    });
  });
}
