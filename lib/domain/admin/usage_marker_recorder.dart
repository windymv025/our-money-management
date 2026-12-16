import 'dart:async';

import 'package:our_money/domain/admin/usage_marker.dart';
import 'package:our_money/domain/admin/usage_marker_ports.dart';

/// Writes the usage markers (Story 18.4, spine AD-34): once per Vietnam day
/// when the app comes to the foreground, and once per day when the user first
/// adds, edits or deletes a transaction. It carries no amount and no content,
/// takes no part in Analytics and never reads the ledger: a day of use is the
/// day the app was in the foreground or a write was made.
///
/// The decisions are the pure [shouldWriteUsageMarker] and
/// [shouldWriteRecordedMarker]. The day is read from the clock when the app
/// comes to the foreground or the write is made, so a write made offline at
/// 23:59 lands on that day even when it syncs later.
class UsageMarkerRecorder {
  /// Creates the recorder. [uid] and [enabled] are read at each event, so a
  /// sign-in or a Remote Config change applies at once.
  new({
    required this.store,
    required this.repository,
    required this.clock,
    required this.platform,
    required this.uid,
    required this.enabled,
  });

  /// What this device already wrote.
  final UsageMarkerStore store;

  /// Where the markers go.
  final UsageMarkerRepository repository;

  /// The time now.
  final DateTime Function() clock;

  /// The platform the app runs on.
  final UsagePlatform platform;

  /// The signed-in user, or `null`.
  final String? Function() uid;

  /// Whether Remote Config `usage_markers_enabled` is on.
  final bool Function() enabled;

  // One event at a time, so two quick events do not write twice.
  Future<void> _queue = Future.value();

  /// The app came to the foreground (or started, or the user signed in).
  Future<void> onForeground() => _enqueue(() async {
    final user = uid();
    if (user == null) return;
    final today = vietnamDay(clock());
    final state = await store.read(user);
    if (!shouldWriteUsageMarker(
      enabled: enabled(),
      signedIn: true,
      today: today,
      lastActiveDay: state.lastActiveDay,
    )) {
      return;
    }
    // Remembered before the write, so it is not repeated while it waits
    // offline: Firestore sends it when the device is online again.
    await store.write(user, state.afterActive(today));
    _fire(
      () => repository.writeActive(uid: user, day: today, platform: platform),
    );
  });

  /// A transaction was added, edited or deleted: the content-free "written"
  /// signal of the ledger writer.
  Future<void> onLedgerWritten() => _enqueue(() async {
    final user = uid();
    if (user == null) return;
    final today = vietnamDay(clock());
    final state = await store.read(user);
    if (!shouldWriteRecordedMarker(
      enabled: enabled(),
      signedIn: true,
      today: today,
      lastRecordedDay: state.lastRecordedDay,
      writesToday: state.writesOn(today),
    )) {
      return;
    }
    await store.write(user, state.afterRecorded(today));
    _fire(() => repository.writeRecorded(uid: user, day: today));
  });

  // Never fails: a marker that cannot be written is dropped.
  Future<void> _enqueue(Future<void> Function() action) {
    final next = _queue.then((_) async {
      try {
        await action();
      } on Object {
        // Ignored on purpose.
      }
    });
    _queue = next;
    return next;
  }

  /// Starts [write] without waiting: offline it completes only when the
  /// device is online again. A refusal or a failure never reaches the user; a
  /// marker is not worth an error.
  void _fire(Future<void> Function() write) {
    try {
      unawaited(write().catchError((Object _) {}));
    } on Object {
      // Ignored on purpose.
    }
  }
}
