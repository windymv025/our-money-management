import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/domain/reminders/reminder_settings_repository.dart';

/// [ReminderSettingsRepository] in memory: the default of the app before
/// `bootstrap` overrides it, and for tests.
final class MemoryReminderSettingsRepository
    implements ReminderSettingsRepository {
  /// Creates an empty repository.
  new();

  final Map<String, ReminderSettings> _byKey = {};
  final StreamController<String> _changes = StreamController.broadcast(
    sync: true,
  );

  /// Every [save] call, in order.
  final List<({String uid, String deviceId, ReminderSettings settings})> saves =
      [];

  /// When set, [save] fails with it and keeps nothing.
  Failure? failSaves;

  static String _key(String uid, String deviceId) => '$uid/$deviceId';

  /// Stores [settings] without counting as a [save].
  void seed(String uid, String deviceId, ReminderSettings settings) {
    final key = _key(uid, deviceId);
    _byKey[key] = settings;
    _changes.add(key);
  }

  @override
  Stream<ReminderSettings> watch(String uid, String deviceId) async* {
    final key = _key(uid, deviceId);
    yield _byKey[key] ?? ReminderSettings.off;
    await for (final changed in _changes.stream) {
      if (changed == key) yield _byKey[key] ?? ReminderSettings.off;
    }
  }

  @override
  Future<Result<void, Failure>> save(
    String uid,
    String deviceId,
    ReminderSettings settings,
  ) async {
    saves.add((uid: uid, deviceId: deviceId, settings: settings));
    final failure = failSaves;
    if (failure != null) return Err(failure);
    seed(uid, deviceId, settings);
    return const Ok(null);
  }

  /// How many times [clearPushToken] was called.
  int tokenClears = 0;

  @override
  Future<Result<void, Failure>> clearPushToken(
    String uid,
    String deviceId,
  ) async {
    tokenClears++;
    final current = _byKey[_key(uid, deviceId)];
    if (current != null) {
      seed(
        uid,
        deviceId,
        ReminderSettings(enabled: current.enabled, time: current.time),
      );
    }
    return const Ok(null);
  }
}

/// [DeviceIdStore] in memory: one fixed ID, for tests and as the default.
final class MemoryDeviceIdStore implements DeviceIdStore {
  /// Creates a store holding [id].
  const new([this.id = '01900000-0000-7000-8000-000000000001']);

  /// The ID of this device.
  final String id;

  @override
  Future<String> read() async => id;
}
