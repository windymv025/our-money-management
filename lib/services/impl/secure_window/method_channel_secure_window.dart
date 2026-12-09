import 'package:flutter/services.dart';
import 'package:our_money/services/secure_window.dart';

/// The channel `MainActivity` listens on.
const MethodChannel secureWindowChannel = MethodChannel(
  'com.ourmoney.app/secure_window',
);

/// [SecureWindow] on Android: `MainActivity` sets or clears
/// `WindowManager.LayoutParams.FLAG_SECURE`.
class MethodChannelSecureWindow implements SecureWindow {
  /// Creates the service over [channel].
  const new({this.channel = secureWindowChannel});

  /// The channel to `MainActivity`.
  final MethodChannel channel;

  @override
  Future<void> setSecure({required bool secure}) async {
    try {
      await channel.invokeMethod<void>('setSecure', secure);
    } on Object {
      // No native side (tests, web): nothing to protect.
    }
  }
}
