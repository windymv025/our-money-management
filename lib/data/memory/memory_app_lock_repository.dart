import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/domain/applock/app_lock_repository.dart';

/// [AppLockRepository] in memory: for tests, and the default until
/// `bootstrap` overrides it.
final class MemoryAppLockRepository implements AppLockRepository {
  /// Creates a repository holding [config], none by default.
  new([this.config]);

  /// The saved lock, `null` while it is off.
  AppLockConfig? config;

  @override
  Future<AppLockConfig?> read() async => config;

  /// Whether [save] keeps what it is given; a test sets it to `false` to
  /// play a device that cannot store.
  bool saves = true;

  @override
  Future<bool> save(AppLockConfig config) async {
    if (!saves) return false;
    this.config = config;
    return true;
  }

  @override
  Future<void> clear() async {
    config = null;
  }
}
