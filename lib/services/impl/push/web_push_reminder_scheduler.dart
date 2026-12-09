import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/services/impl/push/web_push_client.dart';
import 'package:our_money/services/reminder_scheduler.dart';

/// [ReminderScheduler] on the web (Story 12.3): nothing is scheduled on the
/// device. The server's `sendDueReminders` sends a Web Push at the saved
/// time to the token this browser registered, so [schedule] does nothing and
/// [registerPush] is the part that matters.
///
/// A [mode] that cannot have the reminder ([ReminderMode.needsHomeScreen],
/// [ReminderMode.unsupportedBrowser]) never asks or registers anything.
/// Every call that fails does nothing.
class WebPushReminderScheduler implements ReminderScheduler {
  /// Creates the scheduler for a browser of [mode] over the push client.
  const new({required this.mode, required this._client});

  final WebPushClient _client;

  @override
  final ReminderMode mode;

  @override
  bool get isSupported => mode == ReminderMode.webPush;

  @override
  Future<bool> isPermissionGranted() async {
    if (!isSupported) return false;
    try {
      return await _client.isGranted();
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!isSupported) return false;
    try {
      return await _client.requestPermission();
    } on Object {
      return false;
    }
  }

  @override
  Future<PushRegistration?> registerPush() async {
    if (!await isPermissionGranted()) return null;
    try {
      final token = await _client.token();
      if (token == null || token.isEmpty) return null;
      return PushRegistration(token: token, timeZone: _client.timeZone);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> schedule({
    required ReminderTime time,
    required ReminderText text,
    required String location,
  }) async {}

  @override
  Future<void> cancel() async {
    if (!await isPermissionGranted()) return;
    try {
      await _client.deleteToken();
    } on Object {
      // A token left behind is removed by the server when a push to it
      // fails.
    }
  }

  @override
  Stream<String> get taps => const Stream.empty();

  @override
  Future<String?> takeLaunchLocation() async => null;
}
