import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/applock/app_lock.dart';

void main() {
  group('isValidPin', () {
    test('takes 4 to 6 digits', () {
      for (final pin in ['1234', '12345', '123456', '0000']) {
        expect(isValidPin(pin), isTrue, reason: pin);
      }
    });

    test('refuses other lengths and anything but digits', () {
      for (final pin in ['', '123', '1234567', '12a4', '12 34']) {
        expect(isValidPin(pin), isFalse, reason: pin);
      }
    });
  });

  group('shouldLockAfterAway', () {
    test('immediately locks on every return', () {
      expect(
        shouldLockAfterAway(AppLockTimeout.immediately, Duration.zero),
        isTrue,
      );
    });

    test('locks once the time away reaches the timeout', () {
      expect(
        shouldLockAfterAway(
          AppLockTimeout.fiveMinutes,
          const Duration(minutes: 4, seconds: 59),
        ),
        isFalse,
      );
      expect(
        shouldLockAfterAway(
          AppLockTimeout.fiveMinutes,
          const Duration(minutes: 5),
        ),
        isTrue,
      );
    });

    test('"only when leaving" never locks by time', () {
      expect(
        shouldLockAfterAway(
          AppLockTimeout.onlyWhenLeaving,
          const Duration(days: 30),
        ),
        isFalse,
      );
    });

    test('the choices grow from now to hours', () {
      final delays = [
        for (final t in AppLockTimeout.values)
          if (t.delay != null) t.delay!,
      ];
      expect([...delays]..sort(), delays);
    });
  });

  group('AppLockTimeout.fromCode', () {
    test('reads every code back', () {
      for (final timeout in AppLockTimeout.values) {
        expect(AppLockTimeout.fromCode(timeout.code), timeout);
      }
    });

    test('gives null for an unknown or missing code', () {
      expect(AppLockTimeout.fromCode('forever'), isNull);
      expect(AppLockTimeout.fromCode(null), isNull);
    });
  });

  group('AppLockConfig', () {
    AppLockConfig make(String pin, int seed) => AppLockConfig.forPin(
      pin,
      timeout: AppLockTimeout.oneHour,
      random: Random(seed),
    );

    test('accepts the PIN it was made for, and no other', () {
      final config = make('4821', 1);
      expect(config.accepts('4821'), isTrue);
      expect(config.accepts('4822'), isFalse);
      expect(config.accepts('482'), isFalse);
      expect(config.accepts(''), isFalse);
    });

    test('never holds the PIN itself', () {
      final config = make('4821', 1);
      expect(config.pinHash, isNot(contains('4821')));
      expect(config.salt, isNot(contains('4821')));
    });

    test('the same PIN hashes differently with another salt', () {
      expect(make('4821', 1).pinHash, isNot(make('4821', 2).pinHash));
    });

    test('hashPin is deterministic for a PIN and a salt', () {
      expect(hashPin('4821', 'abc'), hashPin('4821', 'abc'));
      expect(hashPin('4821', 'abc'), isNot(hashPin('4822', 'abc')));
      expect(hashPin('4821', 'abc'), hasLength(64));
    });

    test('copyWith keeps the PIN', () {
      final config = make(
        '4821',
        1,
      ).copyWith(timeout: AppLockTimeout.immediately, biometric: true);
      expect(config.timeout, AppLockTimeout.immediately);
      expect(config.biometric, isTrue);
      expect(config.accepts('4821'), isTrue);
    });
  });
}
