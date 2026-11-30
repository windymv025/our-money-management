import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/sync/background_tasks.dart';

/// A [LedgerSource] the test feeds by hand.
final class _FakeSource implements LedgerSource {
  final StreamController<LedgerSourceState> _states =
      StreamController<LedgerSourceState>.broadcast();

  void syncAll() => _states.add(
    LedgerSourceState(serverSyncedChannels: LedgerChannel.values.toSet()),
  );

  @override
  Stream<LedgerSourceState> watch() => _states.stream;

  @override
  Future<void> close() => _states.close();
}

/// A [DeviceLock] that records the names it was asked for.
final class _RecordingLock implements DeviceLock {
  final InProcessDeviceLock _inner = InProcessDeviceLock();
  final List<String> names = [];

  @override
  Future<bool> tryRun(String name, Future<void> Function() action) {
    names.add(name);
    return _inner.tryRun(name, action);
  }
}

const Set<LedgerChannel> _needs = {
  LedgerChannel.sharedTransactions,
  LedgerChannel.privateTransactions,
};

void main() {
  late _FakeSource source;
  late LedgerStore store;
  late _RecordingLock lock;
  late BackgroundTaskRunner runner;

  setUp(() {
    source = _FakeSource();
    store = LedgerStore(source);
    lock = _RecordingLock();
    runner = BackgroundTaskRunner(store: store, lock: lock, householdId: 'h1');
  });

  tearDown(() => store.dispose());

  test(
    'waits for the server snapshots, then runs under ourmoney.{hid}.{name}',
    () async {
      var runs = 0;
      final outcome = runner.run(
        'recurring',
        needs: _needs,
        task: () async => runs++,
      );
      await pumpEventQueue();
      expect(runs, 0);
      expect(lock.names, isEmpty);

      source.syncAll();
      expect(await outcome, BackgroundTaskOutcome.ran);
      expect(runs, 1);
      expect(lock.names, ['ourmoney.h1.recurring']);
    },
  );

  test('a run while the same task still runs is skipped', () async {
    source.syncAll();
    await pumpEventQueue();
    final release = Completer<void>();
    var runs = 0;
    final first = runner.run(
      'pin',
      needs: _needs,
      task: () async {
        runs++;
        await release.future;
      },
    );
    await pumpEventQueue();
    final second = await runner.run(
      'pin',
      needs: _needs,
      task: () async => runs++,
    );
    expect(second, BackgroundTaskOutcome.skipped);
    // Another task has its own lock.
    expect(
      await runner.run('upload', needs: _needs, task: () async {}),
      BackgroundTaskOutcome.ran,
    );
    release.complete();
    expect(await first, BackgroundTaskOutcome.ran);
    expect(runs, 1);
    // Released: the next run goes.
    expect(
      await runner.run('pin', needs: _needs, task: () async {}),
      BackgroundTaskOutcome.ran,
    );
  });

  test(
    'is cancelled when the store is disposed before the snapshots',
    () async {
      var runs = 0;
      final outcome = runner.run(
        'recurring',
        needs: _needs,
        task: () async => runs++,
      );
      await store.dispose();
      expect(await outcome, BackgroundTaskOutcome.cancelled);
      expect(runs, 0);
    },
  );

  test('a task that throws is failed, and the lock is released', () async {
    source.syncAll();
    expect(
      await runner.run(
        'cleanup',
        needs: _needs,
        task: () async => throw StateError('boom'),
      ),
      BackgroundTaskOutcome.failed,
    );
    expect(
      await runner.run('cleanup', needs: _needs, task: () async {}),
      BackgroundTaskOutcome.ran,
    );
  });

  test('InProcessDeviceLock throws the error of the action again', () async {
    final lock = InProcessDeviceLock();
    await expectLater(
      lock.tryRun('x', () async => throw StateError('boom')),
      throwsStateError,
    );
    expect(await lock.tryRun('x', () async {}), isTrue);
  });
}
