import 'dart:math';

import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/services/biometric_authenticator.dart';
import 'package:our_money/services/secure_window.dart';

/// The PIN of [lockedConfig].
const String testPin = '123456';

/// A lock with [testPin], made without waiting for a random salt.
AppLockConfig lockedConfig({
  AppLockTimeout timeout = AppLockTimeout.immediately,
  bool biometric = false,
}) => AppLockConfig.forPin(
  testPin,
  timeout: timeout,
  random: Random(1),
  biometric: biometric,
);

/// A [BiometricAuthenticator] for tests: [available], [enrolls] and
/// [confirms] say what the device does; calls are counted.
class FakeBiometricAuthenticator implements BiometricAuthenticator {
  /// Creates the fake.
  new({this.available = true, this.enrolls = true, this.confirms = true});

  /// What [isAvailable] answers.
  bool available;

  /// What [enroll] answers.
  bool enrolls;

  /// What [authenticate] answers.
  bool confirms;

  /// How many times [authenticate] was called.
  int prompts = 0;

  /// How many times [enroll] was called.
  int enrollments = 0;

  /// How many times [forget] was called.
  int forgets = 0;

  /// The reasons passed to [authenticate].
  final List<String> reasons = [];

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> enroll() async {
    enrollments++;
    return enrolls;
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    prompts++;
    reasons.add(reason);
    return confirms;
  }

  @override
  Future<void> forget() async {
    forgets++;
  }
}

/// A [SecureWindow] for tests that keeps the last setting and every call.
class FakeSecureWindow implements SecureWindow {
  /// Creates the fake.
  new();

  /// Every value passed to [setSecure], in order.
  final List<bool> calls = [];

  /// The last value, `false` before any call.
  bool get secure => calls.isNotEmpty && calls.last;

  @override
  Future<void> setSecure({required bool secure}) async {
    calls.add(secure);
  }
}
