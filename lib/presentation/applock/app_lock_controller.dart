import 'dart:async';
import 'dart:math';

import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_lock_controller.g.dart';

/// The random source of the PIN salt: secure by default; tests override it.
@Riverpod(keepAlive: true)
Random appLockRandom(Ref ref) => Random.secure();

/// Whether this device can unlock with biometrics (settings offer the
/// choice only then).
@riverpod
Future<bool> biometricAvailable(Ref ref) =>
    ref.watch(biometricAuthenticatorProvider).isAvailable();

/// What a PIN check found.
enum PinCheck {
  /// The PIN is right.
  correct,

  /// The PIN is wrong.
  wrong,

  /// Too many wrong PINs in a row: the lock does not check until
  /// [AppLockState.blockedUntil].
  waiting,
}

/// Where the app lock stands (FR-2, Story 12.1).
@immutable
final class AppLockState {
  /// Creates the state.
  const new({
    required this.config,
    required this.locked,
    this.failedAttempts = 0,
    this.blockedUntil,
  });

  /// The saved lock, `null` while it is off.
  final AppLockConfig? config;

  /// Whether S6 covers the app now.
  final bool locked;

  /// Wrong PINs in a row since the last right one.
  final int failedAttempts;

  /// Until when the lock does not check a PIN, or `null`.
  final DateTime? blockedUntil;

  /// Whether the lock is on.
  bool get enabled => config != null;

  /// This state with other fields; [blockedUntil] is cleared by
  /// [clearBlock].
  AppLockState copyWith({
    AppLockConfig? config,
    bool? locked,
    int? failedAttempts,
    DateTime? blockedUntil,
    bool clearBlock = false,
  }) => AppLockState(
    config: config ?? this.config,
    locked: locked ?? this.locked,
    failedAttempts: failedAttempts ?? this.failedAttempts,
    blockedUntil: clearBlock ? null : blockedUntil ?? this.blockedUntil,
  );
}

/// The app lock: a cover screen over the app (S6), not encryption (AD-15).
///
/// The lock is read from the device before the first frame
/// ([initialAppLockProvider]); an app that starts with a lock starts
/// locked. Leaving the app notes the time; coming back locks again when the
/// user's timeout has passed ([shouldLockAfterAway]). The controller keeps
/// no PIN, only its salted hash (through the repository).
///
/// While the lock is on, the Android window is protected from the recent
/// apps screen and screenshots.
@Riverpod(keepAlive: true)
class AppLockController extends _$AppLockController {
  DateTime? _leftAt;

  @override
  AppLockState build() {
    final config = ref.watch(initialAppLockProvider);
    _protect(secure: config != null);
    return AppLockState(config: config, locked: config != null);
  }

  void _protect({required bool secure}) {
    unawaited(ref.read(secureWindowProvider).setSecure(secure: secure));
  }

  DateTime get _now => ref.read(appClockProvider)();

  /// Turns the lock on with [pin] and [timeout], unlocked: the user has just
  /// shown the PIN. [biometric] says whether biometrics may unlock. Returns
  /// `false` when [pin] is not 4 to 6 digits or the device could not keep
  /// the lock.
  Future<bool> enable(
    String pin, {
    required AppLockTimeout timeout,
    bool biometric = false,
  }) async {
    if (!isValidPin(pin)) return false;
    final config = AppLockConfig.forPin(
      pin,
      timeout: timeout,
      random: ref.read(appLockRandomProvider),
      biometric: biometric,
    );
    final saved = await ref.read(appLockRepositoryProvider).save(config);
    if (!saved) return false;
    if (!ref.mounted) return true;
    _protect(secure: true);
    state = AppLockState(config: config, locked: false);
    return true;
  }

  /// Checks [pin] against the saved one. A right PIN unlocks; five wrong
  /// ones in a row make the lock wait [pinWaitAfterFailures] before it
  /// checks again.
  PinCheck verify(String pin) {
    final check = _check(pin);
    if (check == PinCheck.correct && state.config != null) {
      state = state.copyWith(locked: false);
    }
    return check;
  }

  /// Checks [pin] with the same wait after wrong tries as [verify], without
  /// unlocking.
  PinCheck _check(String pin) {
    final config = state.config;
    if (config == null) return PinCheck.correct;
    final now = _now;
    final blockedUntil = state.blockedUntil;
    if (blockedUntil != null && now.isBefore(blockedUntil)) {
      return PinCheck.waiting;
    }
    if (config.accepts(pin)) {
      state = state.copyWith(failedAttempts: 0, clearBlock: true);
      return PinCheck.correct;
    }
    final failed = state.failedAttempts + 1;
    state = failed % pinAttemptsBeforeWait == 0
        ? state.copyWith(
            failedAttempts: failed,
            blockedUntil: now.add(pinWaitAfterFailures),
          )
        : state.copyWith(failedAttempts: failed, clearBlock: true);
    return PinCheck.wrong;
  }

  /// Asks the device to unlock with [reason] shown; unlocks when it
  /// confirmed. `false` when biometrics are off, unavailable or refused.
  Future<bool> unlockWithBiometric(String reason) async {
    final config = state.config;
    if (config == null || !config.biometric) return false;
    final confirmed = await ref
        .read(biometricAuthenticatorProvider)
        .authenticate(reason: reason);
    if (!confirmed || !ref.mounted || !state.locked) return confirmed;
    state = state.copyWith(locked: false, failedAttempts: 0, clearBlock: true);
    return true;
  }

  /// Turns the lock off when [pin] is right; otherwise says why not and
  /// keeps the lock. Wrong tries count like those of [verify].
  Future<PinCheck> disable(String pin) async {
    final check = _check(pin);
    if (check == PinCheck.correct) await _forget();
    return check;
  }

  /// Another [timeout] for the lock that is on; `false` when the device
  /// could not keep it.
  Future<bool> setTimeout(AppLockTimeout timeout) async {
    final config = state.config;
    if (config == null) return false;
    if (config.timeout == timeout) return true;
    final next = config.copyWith(timeout: timeout);
    final saved = await ref.read(appLockRepositoryProvider).save(next);
    if (saved && ref.mounted) state = state.copyWith(config: next);
    return saved;
  }

  /// Turns biometric unlocking on or off for the lock that is on. Turning
  /// it on sets the device up first; `false` when the device refused or
  /// could not keep the choice.
  Future<bool> setBiometric({required bool enabled}) async {
    if (state.config == null) return false;
    final authenticator = ref.read(biometricAuthenticatorProvider);
    if (enabled) {
      if (!await authenticator.enroll()) return false;
    }
    // The lock may have changed while the device was asked.
    final config = ref.mounted ? state.config : null;
    if (config == null) return false;
    final next = config.copyWith(biometric: enabled);
    final saved = await ref.read(appLockRepositoryProvider).save(next);
    if (saved && !enabled) await authenticator.forget();
    if (saved && ref.mounted) state = state.copyWith(config: next);
    return saved;
  }

  /// "Quên PIN?": signs the user out of Firebase Auth, then forgets the lock,
  /// so they sign in again and set a new PIN. Nothing else is touched: the
  /// data on the device, unsynced changes included, stays. When signing out
  /// fails the lock stays and this returns `false`.
  Future<bool> forgotPin() async {
    final result = await ref.read(authServiceProvider).signOut();
    if (result.isErr) return false;
    if (ref.mounted) await _forget();
    return true;
  }

  Future<void> _forget() async {
    await ref.read(biometricAuthenticatorProvider).forget();
    await ref.read(appLockRepositoryProvider).clear();
    if (!ref.mounted) return;
    _protect(secure: false);
    state = const AppLockState(config: null, locked: false);
  }

  /// The app went out of sight. Only the first call of a stay away counts.
  void appLeft() => _leftAt ??= _now;

  /// The app is in sight again: locks when the user's timeout has passed.
  void appReturned() {
    final leftAt = _leftAt;
    _leftAt = null;
    final config = state.config;
    if (leftAt == null || config == null || state.locked) return;
    final away = _now.difference(leftAt);
    // A clock set back while away counts as away for good.
    if (away.isNegative || shouldLockAfterAway(config.timeout, away)) {
      state = state.copyWith(locked: true);
    }
  }
}
