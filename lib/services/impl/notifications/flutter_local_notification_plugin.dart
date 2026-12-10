import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:our_money/services/impl/notifications/notification_plugin.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// The ID of the notification channel of the daily reminder.
const String reminderChannelId = 'daily_reminder';

/// The ID of the button of the reminder notification.
const String reminderActionId = 'record_now';

/// The next [hour]:[minute] after [now] in [now]'s time zone: today when it
/// has not passed, otherwise tomorrow.
tz.TZDateTime nextInstanceOf(tz.TZDateTime now, int hour, int minute) {
  final today = tz.TZDateTime(
    now.location,
    now.year,
    now.month,
    now.day,
    hour,
    minute,
  );
  return today.isAfter(now)
      ? today
      : tz.TZDateTime(
          now.location,
          now.year,
          now.month,
          now.day + 1,
          hour,
          minute,
        );
}

/// [NotificationPlugin] over `flutter_local_notifications` (Android), with
/// the device's time zone from `flutter_timezone`.
class FlutterLocalNotificationPlugin implements NotificationPlugin {
  /// Creates the adapter.
  new([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  @override
  Future<void> initialize(void Function(String? payload) onSelected) async {
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } on Object {
      // Fall back to the device's current offset, so the reminder still
      // comes at the local hour.
      tz.setLocalLocation(
        tz.Location('local', [tz.minTime], [0], [
          tz.TimeZone(
            DateTime.now().timeZoneOffset,
            isDst: false,
            abbreviation: 'local',
          ),
        ]),
      );
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(
          '@drawable/ic_stat_notification',
        ),
      ),
      onDidReceiveNotificationResponse: (response) =>
          onSelected(response.payload),
    );
  }

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse?.payload;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> areEnabled() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<void> scheduleDaily({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required String actionLabel,
    required String channelName,
    required String payload,
  }) {
    final when = nextInstanceOf(tz.TZDateTime.now(tz.local), hour, minute);
    return _plugin.zonedSchedule(
      id: id,
      scheduledDate: when,
      title: title,
      body: body,
      payload: payload,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          reminderChannelId,
          channelName,
          icon: 'ic_stat_notification',
          actions: [
            AndroidNotificationAction(
              reminderActionId,
              actionLabel,
              showsUserInterface: true,
            ),
          ],
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);
}
