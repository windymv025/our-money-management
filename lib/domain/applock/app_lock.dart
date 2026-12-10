import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:meta/meta.dart';

/// The shortest PIN of the app lock (FR-2, Story 12.1).
const int pinMinLength = 4;

/// The longest PIN of the app lock.
const int pinMaxLength = 6;

/// Wrong PINs in a row before the lock makes the user wait.
const int pinAttemptsBeforeWait = 5;

/// How long the lock makes the user wait after [pinAttemptsBeforeWait] wrong
/// PINs in a row.
const Duration pinWaitAfterFailures = Duration(seconds: 30);

final RegExp _digits = RegExp(r'^[0-9]+$');

/// Whether [pin] is 4 to 6 digits.
bool isValidPin(String pin) =>
    pin.length >= pinMinLength &&
    pin.length <= pinMaxLength &&
    _digits.hasMatch(pin);

/// After how long away from the app the lock asks for the PIN again.
enum AppLockTimeout {
  /// Every time the user comes back to the app.
  immediately(Duration.zero),

  /// After 1 minute away.
  oneMinute(Duration(minutes: 1)),

  /// After 5 minutes away.
  fiveMinutes(Duration(minutes: 5)),

  /// After 15 minutes away.
  fifteenMinutes(Duration(minutes: 15)),

  /// After 1 hour away.
  oneHour(Duration(hours: 1)),

  /// After 4 hours away.
  fourHours(Duration(hours: 4)),

  /// Only when the app was left: closed and opened again. Coming back to
  /// the app that kept running never asks.
  onlyWhenLeaving(null);

  new(this.delay);

  /// How long away asks again, or `null` when time away never does.
  final Duration? delay;

  /// The name saved on the device.
  String get code => name;

  /// The timeout saved as [code], or `null` for an unknown name.
  static AppLockTimeout? fromCode(String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

/// Whether coming back to a running app after [away] asks for the PIN.
bool shouldLockAfterAway(AppLockTimeout timeout, Duration away) {
  final delay = timeout.delay;
  if (delay == null) return false;
  return away >= delay;
}

/// What the device remembers about the app lock: the salted hash of the PIN
/// (never the PIN), how long away asks again, and whether biometrics may
/// unlock. The lock is a cover screen, not encryption (AD-15).
@immutable
final class AppLockConfig {
  /// Creates a configuration.
  const new({
    required this.salt,
    required this.pinHash,
    required this.timeout,
    this.biometric = false,
  });

  /// A configuration for [pin], with a new salt from [random].
  factory forPin(
    String pin, {
    required AppLockTimeout timeout,
    required Random random,
    bool biometric = false,
  }) {
    final salt = newPinSalt(random);
    return AppLockConfig(
      salt: salt,
      pinHash: hashPin(pin, salt),
      timeout: timeout,
      biometric: biometric,
    );
  }

  /// The random salt of the hash, base64.
  final String salt;

  /// The hash of the PIN with [salt], hex.
  final String pinHash;

  /// After how long away the lock asks again.
  final AppLockTimeout timeout;

  /// Whether biometrics may unlock instead of the PIN.
  final bool biometric;

  /// Whether [pin] is the PIN of this configuration.
  bool accepts(String pin) =>
      isValidPin(pin) && _sameText(hashPin(pin, salt), pinHash);

  /// This configuration with another [timeout] or [biometric] choice.
  AppLockConfig copyWith({AppLockTimeout? timeout, bool? biometric}) =>
      AppLockConfig(
        salt: salt,
        pinHash: pinHash,
        timeout: timeout ?? this.timeout,
        biometric: biometric ?? this.biometric,
      );

  @override
  bool operator ==(Object other) =>
      other is AppLockConfig &&
      other.salt == salt &&
      other.pinHash == pinHash &&
      other.timeout == timeout &&
      other.biometric == biometric;

  @override
  int get hashCode => Object.hash(salt, pinHash, timeout, biometric);
}

/// A new random salt for [hashPin], 16 bytes in base64.
String newPinSalt(Random random) =>
    base64Encode([for (var i = 0; i < 16; i++) random.nextInt(256)]);

/// The hash of [pin] with [salt]: HMAC-SHA-256 repeated 2000 times, hex.
String hashPin(String pin, String salt) {
  final hmac = Hmac(sha256, utf8.encode(salt));
  var digest = hmac.convert(utf8.encode(pin)).bytes;
  for (var i = 0; i < 2000; i++) {
    digest = hmac.convert(digest).bytes;
  }
  return digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// Compares in time that does not depend on where the texts differ.
bool _sameText(String a, String b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return difference == 0;
}
