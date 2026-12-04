import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/period/calendar_day.dart';

void main() {
  testWidgets('appToday: the day of the clock, the next one right after '
      'midnight', (tester) async {
    var now = DateTime(2026, 11, 24, 23, 58);
    final container = ProviderContainer(
      overrides: [appClockProvider.overrideWithValue(() => now)],
    );
    addTearDown(container.dispose);
    final days = <CalendarDay>[];
    container.listen(
      appTodayProvider,
      (_, day) => days.add(day),
      fireImmediately: true,
    );
    expect(days, [CalendarDay(2026, 11, 24)]);

    now = DateTime(2026, 11, 24, 23, 59, 59);
    await tester.pump(const Duration(minutes: 1, seconds: 59));
    expect(days, [CalendarDay(2026, 11, 24)]);

    now = DateTime(2026, 11, 25);
    await tester.pump(const Duration(seconds: 1));
    expect(days, [CalendarDay(2026, 11, 24), CalendarDay(2026, 11, 25)]);
  });
}
