import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/domain/applock/app_lock_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The key of the app lock on the device.
const String appLockKey = 'ourmoney.app_lock';

/// The separator of the saved fields; none of them can contain it.
const String _separator = '|';

/// [AppLockRepository] in `shared_preferences` (`localStorage` on web): one
/// string `salt|hash|timeout|biometric` at [appLockKey]. It holds the
/// salted hash of the PIN, never the PIN.
///
/// Never throws: a failed or unreadable value reads as the lock being off.
final class SharedPreferencesAppLockRepository implements AppLockRepository {
  /// Creates the repository; [preferences] defaults to a
  /// `SharedPreferencesAsync`, created at the first use.
  new({SharedPreferencesAsync Function()? preferences})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _store => _preferences ??= _create();

  @override
  Future<AppLockConfig?> read() async {
    try {
      final text = await _store.getString(appLockKey);
      if (text == null) return null;
      final parts = text.split(_separator);
      if (parts.length != 4) return null;
      final timeout = AppLockTimeout.fromCode(parts[2]);
      if (timeout == null || parts[0].isEmpty || parts[1].isEmpty) return null;
      return AppLockConfig(
        salt: parts[0],
        pinHash: parts[1],
        timeout: timeout,
        biometric: parts[3] == '1',
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> save(AppLockConfig config) async {
    try {
      await _store.setString(
        appLockKey,
        [
          config.salt,
          config.pinHash,
          config.timeout.code,
          if (config.biometric) '1' else '0',
        ].join(_separator),
      );
      return true;
    } on Object {
      // Not kept: the lock would be off the next time the app opens.
      return false;
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _store.remove(appLockKey);
    } on Object {
      // Nothing to forget.
    }
  }
}
