@TestOn('browser')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/impl/device_lock/device_lock_web.dart';

/// The Web Locks lock in a real browser (`flutter test --platform chrome`).
void main() {
  test('the browser lock is Web Locks', () {
    expect(createDeviceLock(), isA<WebLocksDeviceLock>());
  });

  test(
    'a held name is busy until its action ends; other names are free',
    () async {
      final lock = createDeviceLock();
      final release = Completer<void>();
      var runs = 0;
      final first = lock.tryRun('ourmoney.h1.recurring', () async {
        runs++;
        await release.future;
      });
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(
        await lock.tryRun('ourmoney.h1.recurring', () async => runs++),
        isFalse,
      );
      expect(await lock.tryRun('ourmoney.h1.upload', () async {}), isTrue);

      release.complete();
      expect(await first, isTrue);
      expect(runs, 1);
      expect(await lock.tryRun('ourmoney.h1.recurring', () async {}), isTrue);
    },
  );

  test(
    'an error of the action comes back after the lock is released',
    () async {
      final lock = createDeviceLock();
      await expectLater(
        lock.tryRun(
          'ourmoney.h1.cleanup',
          () async => throw StateError('boom'),
        ),
        throwsStateError,
      );
      expect(await lock.tryRun('ourmoney.h1.cleanup', () async {}), isTrue);
    },
  );
}
