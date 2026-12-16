import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ads/native_ad_rules.dart';

void main() {
  group('bookAdSlots', () {
    List<int> slots(int n, {int every = 8, int max = 3}) =>
        bookAdSlots(n, everyDays: every, maxPerPeriod: max);

    test('no card below the first slot', () {
      expect(slots(0), isEmpty);
      expect(slots(7), isEmpty);
    });

    test('a card needs a block after it', () {
      expect(slots(8), isEmpty);
      expect(slots(9), [8]);
      expect(slots(15), [8]);
      expect(slots(16), [8]);
      expect(slots(17), [8, 16]);
    });

    test('at most max cards', () {
      expect(slots(24), [8, 16]);
      expect(slots(25), [8, 16, 24]);
      expect(slots(40), [8, 16, 24]);
      expect(slots(40, max: 2), [8, 16]);
      expect(slots(40, max: 0), isEmpty);
    });

    test('follows the configured spacing', () {
      expect(slots(4, every: 1), [1, 2, 3]);
      expect(slots(40, every: 1, max: 10), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
      expect(slots(40, every: 60), isEmpty);
      expect(slots(61, every: 60), [60]);
    });
  });

  group('nativeAdVisible', () {
    final hiddenAt = DateTime.utc(2026, 12, 16, 8);
    bool visibleAfter(Duration elapsed, {int hours = 24}) => nativeAdVisible(
      dismissedAt: hiddenAt,
      now: hiddenAt.add(elapsed),
      dismissHours: hours,
    );

    test('visible when never hidden', () {
      expect(
        nativeAdVisible(dismissedAt: null, now: hiddenAt, dismissHours: 24),
        isTrue,
      );
    });

    test('hidden until the hours pass', () {
      expect(visibleAfter(Duration.zero), isFalse);
      expect(visibleAfter(const Duration(hours: 23, minutes: 59)), isFalse);
      expect(visibleAfter(const Duration(hours: 24)), isTrue);
    });

    test('a changed setting applies to the stored time', () {
      expect(visibleAfter(const Duration(hours: 2), hours: 1), isTrue);
      expect(visibleAfter(const Duration(hours: 2), hours: 48), isFalse);
    });

    test('a time in the future does not hide for good', () {
      expect(visibleAfter(const Duration(hours: -3)), isTrue);
    });
  });
}
