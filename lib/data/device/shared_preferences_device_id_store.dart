import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/reminders/reminder_settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The key of the device ID on the device.
const String deviceIdKey = 'ourmoney.device_id';

/// [DeviceIdStore] in `shared_preferences`: a UUID v7 made at the first read.
///
/// Never throws: when the device cannot store, the ID lasts for this run.
final class SharedPreferencesDeviceIdStore implements DeviceIdStore {
  /// Creates the store; [preferences] defaults to a `SharedPreferencesAsync`,
  /// created at the first use, and [makeId] to [newId].
  new({
    SharedPreferencesAsync Function()? preferences,
    String Function()? makeId,
  }) : _create = preferences ?? SharedPreferencesAsync.new,
       _makeId = makeId ?? newId;

  final SharedPreferencesAsync Function() _create;
  final String Function() _makeId;
  String? _cached;

  @override
  Future<String> read() async {
    final cached = _cached;
    if (cached != null) return cached;
    try {
      final store = _create();
      final saved = await store.getString(deviceIdKey);
      if (saved != null && saved.isNotEmpty) return _cached = saved;
      final made = _makeId();
      await store.setString(deviceIdKey, made);
      return _cached = made;
    } on Object {
      return _cached ??= _makeId();
    }
  }
}
