import 'dart:async';

import 'package:our_money/domain/ledger/ledger_store.dart';

/// A lock shared by every app instance on this device (AD-21): on web, by
/// every tab (Web Locks); elsewhere, by this process.
abstract interface class DeviceLock {
  /// Runs [action] while holding the lock [name], and returns `true` once
  /// it finished. Returns `false` at once, without running [action], when
  /// the lock is held already (another tab, or an earlier run still going).
  ///
  /// An error of [action] is thrown again after the lock is released.
  Future<bool> tryRun(String name, Future<void> Function() action);
}

/// [DeviceLock] held only inside this process: the lock of platforms with
/// a single app instance, and of a browser without Web Locks.
final class InProcessDeviceLock implements DeviceLock {
  /// Creates a lock with nothing held.
  new();

  final Set<String> _held = {};

  @override
  Future<bool> tryRun(String name, Future<void> Function() action) async {
    if (!_held.add(name)) return false;
    try {
      await action();
    } finally {
      _held.remove(name);
    }
    return true;
  }
}

/// What [BackgroundTaskRunner.run] did with a task.
enum BackgroundTaskOutcome {
  /// The task ran to its end.
  ran,

  /// The lock was held elsewhere (another tab, or the previous run): the
  /// task did not run.
  skipped,

  /// The store was disposed before the server snapshots came: the task did
  /// not run.
  cancelled,

  /// The task ran and threw; the error went no further.
  failed,
}

/// Runs the background tasks of one household (recurring transactions,
/// pinning `pf:` transfers, uploads, clean-up; AD-21): only after the
/// channels a task needs delivered a snapshot from the server, and under a
/// [DeviceLock] per task, so a task never runs on partial data nor twice
/// at once on one device.
final class BackgroundTaskRunner {
  /// Creates the runner of household `householdId`, waiting on `store`
  /// and locking with `lock`.
  new({required this._store, required this._lock, required this._householdId});

  final LedgerStore _store;
  final DeviceLock _lock;
  final String _householdId;

  /// The device lock name of task [name]: `ourmoney.{hid}.{name}`.
  String lockName(String name) => 'ourmoney.$_householdId.$name';

  /// Waits until every channel in [needs] has a snapshot from the server,
  /// then runs [task] under the lock of [name]. Never throws.
  Future<BackgroundTaskOutcome> run(
    String name, {
    required Set<LedgerChannel> needs,
    required Future<void> Function() task,
  }) async {
    final synced = await _store.serverSynced(needs);
    if (!synced || _store.isDisposed) return BackgroundTaskOutcome.cancelled;
    try {
      final ran = await _lock.tryRun(lockName(name), task);
      return ran ? BackgroundTaskOutcome.ran : BackgroundTaskOutcome.skipped;
    } on Object {
      return BackgroundTaskOutcome.failed;
    }
  }
}
