import 'package:our_money/domain/admin/usage_marker.dart';

/// What this device remembers about the usage markers of each user (Story
/// 18.4): the days already written, so a marker is written once a day. Holds
/// days and counts only. Never throws.
abstract interface class UsageMarkerStore {
  /// The state of [uid]; [UsageMarkerState.empty] when nothing is stored.
  Future<UsageMarkerState> read(String uid);

  /// Stores [state] for [uid].
  Future<void> write(String uid, UsageMarkerState state);
}

/// Writes the usage markers to the backend (Story 18.4, AD-34): no amount, no
/// content. A write made offline completes when the device is online again.
abstract interface class UsageMarkerRepository {
  /// Writes `users/{uid}.last_active_on` = [day] and adds the day and
  /// [platform] to the month's `activity` document.
  Future<void> writeActive({
    required String uid,
    required String day,
    required UsagePlatform platform,
  });

  /// Adds [day] to `recorded_days` of the month's `activity` document.
  Future<void> writeRecorded({required String uid, required String day});
}

/// A [UsageMarkerStore] that keeps the state in memory only.
class MemoryUsageMarkerStore implements UsageMarkerStore {
  /// Creates an empty store.
  new();

  final Map<String, UsageMarkerState> _states = {};

  @override
  Future<UsageMarkerState> read(String uid) async =>
      _states[uid] ?? UsageMarkerState.empty;

  @override
  Future<void> write(String uid, UsageMarkerState state) async {
    _states[uid] = state;
  }
}

/// A [UsageMarkerRepository] that writes nothing: the default, until
/// `bootstrap` wires the Firestore one.
class NoUsageMarkerRepository implements UsageMarkerRepository {
  /// Creates the repository.
  const new();

  @override
  Future<void> writeActive({
    required String uid,
    required String day,
    required UsagePlatform platform,
  }) async {}

  @override
  Future<void> writeRecorded({
    required String uid,
    required String day,
  }) async {}
}
