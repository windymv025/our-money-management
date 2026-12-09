import 'package:flutter/services.dart';
import 'package:our_money/domain/quick_notification/quick_notification_data.dart';
import 'package:our_money/services/quick_notification.dart';

/// The channel `MainActivity` listens on for the quick-record notification.
const MethodChannel quickNotificationChannel = MethodChannel(
  'com.ourmoney.app/quick_notification',
);

/// [QuickNotification] on Android: the native `QuickNotification` keeps the
/// words and the on flag (`SharedPreferences` `quick_notification`) and posts
/// the notification. A tap reaches the app through the same path as the
/// widget (`com.ourmoney.app/quick_record`).
class MethodChannelQuickNotification implements QuickNotification {
  /// Creates the notification over the channel to `MainActivity`.
  const new({this._channel = quickNotificationChannel});

  final MethodChannel _channel;

  @override
  bool get isSupported => true;

  @override
  Future<bool> isEnabled() => _flag('isEnabled');

  @override
  Future<bool> isAllowedBySystem() => _flag('isAllowedBySystem');

  Future<bool> _flag(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> show(QuickNotificationData data) =>
      _call('show', data.toJsonString());

  @override
  Future<void> cancel() => _call('cancel');

  @override
  Future<void> openSystemSettings() => _call('openSystemSettings');

  Future<void> _call(String method, [Object? arguments]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on Object {
      // No native side: nothing to show or remove.
    }
  }
}
