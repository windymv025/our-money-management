import 'package:our_money/domain/applock/app_lock.dart';

/// Where the device keeps the app lock (FR-2, Story 12.1): on the device
/// only, never in Firestore, and not shared between devices.
///
/// Never throws: a failed read reads as no lock, a failed save keeps
/// nothing and says so.
abstract interface class AppLockRepository {
  /// The saved lock, or `null` when the lock is off.
  Future<AppLockConfig?> read();

  /// Saves [config], which turns the lock on; `false` when the device kept
  /// nothing.
  Future<bool> save(AppLockConfig config);

  /// Forgets the lock: it is off from now on.
  Future<void> clear();
}
