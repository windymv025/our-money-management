import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/services/impl/notifications/flutter_local_notification_plugin.dart'
    show nextInstanceOf;
import 'package:our_money/services/impl/notifications/local_reminder_scheduler.dart';
import 'package:our_money/services/impl/notifications/notification_plugin.dart';
import 'package:our_money/services/reminder_scheduler.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class _FakePlugin implements NotificationPlugin {
  bool enabled = true;
  bool grants = true;
  bool failInitialize = false;
  bool failSchedule = false;
  String? launch;
  int initializes = 0;
  void Function(String? payload)? onSelected;
  final List<Map<String, Object?>> scheduled = [];
  final List<int> cancelled = [];

  @override
  Future<void> initialize(void Function(String? payload) onSelected) async {
    initializes++;
    if (failInitialize) throw StateError('no plugin');
    this.onSelected = onSelected;
  }

  @override
  Future<String?> launchPayload() async => launch;

  @override
  Future<bool> areEnabled() async => enabled;

  @override
  Future<bool> requestPermission() async {
    enabled = grants;
    return grants;
  }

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
  }) async {
    if (failSchedule) throw StateError('no alarm');
    scheduled.add({
      'id': id,
      'hour': hour,
      'minute': minute,
      'title': title,
      'body': body,
      'action': actionLabel,
      'channel': channelName,
      'payload': payload,
    });
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);
}

const ReminderText _text = ReminderText(
  title: 'Đến giờ ghi sổ',
  body: 'Dành ít phút ghi lại các giao dịch hôm nay nhé.',
  actionLabel: 'Ghi ngay',
  channelName: 'Nhắc ghi sổ',
);

const String _location = '/transaction/new/expense?source=reminder';

void main() {
  late _FakePlugin plugin;
  late LocalReminderScheduler scheduler;

  setUp(() {
    plugin = _FakePlugin();
    scheduler = LocalReminderScheduler(plugin);
  });

  test('is supported', () {
    expect(scheduler.isSupported, isTrue);
  });

  test('schedules one daily notification with the given words', () async {
    await scheduler.schedule(
      time: const ReminderTime(hour: 21, minute: 30),
      text: _text,
      location: _location,
    );
    expect(plugin.scheduled, [
      {
        'id': reminderNotificationId,
        'hour': 21,
        'minute': 30,
        'title': _text.title,
        'body': _text.body,
        'action': 'Ghi ngay',
        'channel': 'Nhắc ghi sổ',
        'payload': _location,
      },
    ]);
  });

  test('scheduling again uses the same ID, so it never doubles', () async {
    for (final hour in [8, 9]) {
      await scheduler.schedule(
        time: ReminderTime(hour: hour, minute: 0),
        text: _text,
        location: _location,
      );
    }
    expect(plugin.scheduled.map((s) => s['id']).toSet(), {
      reminderNotificationId,
    });
    expect(plugin.initializes, 1);
  });

  test('cancel cancels that ID', () async {
    await scheduler.cancel();
    expect(plugin.cancelled, [reminderNotificationId]);
  });

  test('the permission is what the plugin answers', () async {
    plugin.enabled = false;
    expect(await scheduler.isPermissionGranted(), isFalse);
    plugin.grants = false;
    expect(await scheduler.requestPermission(), isFalse);
    plugin.grants = true;
    expect(await scheduler.requestPermission(), isTrue);
    expect(await scheduler.isPermissionGranted(), isTrue);
  });

  test('a tap while the app runs goes to taps', () async {
    final taps = <String>[];
    scheduler.taps.listen(taps.add);
    await scheduler.isPermissionGranted();
    plugin.onSelected!(_location);
    plugin.onSelected!(null);
    plugin.onSelected!('');
    await Future<void>.delayed(Duration.zero);
    expect(taps, [_location]);
  });

  test('the launch location is given once', () async {
    plugin.launch = _location;
    expect(await scheduler.takeLaunchLocation(), _location);
    expect(await scheduler.takeLaunchLocation(), isNull);
  });

  test('no launch notification gives null', () async {
    expect(await scheduler.takeLaunchLocation(), isNull);
  });

  test('a plugin that fails changes nothing and throws nothing', () async {
    plugin.failInitialize = true;
    expect(await scheduler.isPermissionGranted(), isFalse);
    expect(await scheduler.requestPermission(), isFalse);
    await scheduler.schedule(
      time: ReminderTime.defaultTime,
      text: _text,
      location: _location,
    );
    await scheduler.cancel();
    expect(await scheduler.takeLaunchLocation(), isNull);
    expect(plugin.scheduled, isEmpty);
    expect(plugin.cancelled, isEmpty);
  });

  test('a failed schedule does not throw', () async {
    plugin.failSchedule = true;
    await scheduler.schedule(
      time: ReminderTime.defaultTime,
      text: _text,
      location: _location,
    );
    expect(plugin.scheduled, isEmpty);
  });

  test('NoReminderScheduler has nothing', () async {
    const none = NoReminderScheduler();
    expect(none.isSupported, isFalse);
    expect(await none.isPermissionGranted(), isFalse);
    expect(await none.requestPermission(), isFalse);
    expect(await none.takeLaunchLocation(), isNull);
    expect(await none.taps.isEmpty, isTrue);
  });

  group('nextInstanceOf', () {
    late tz.Location zone;

    setUpAll(() {
      tz_data.initializeTimeZones();
      zone = tz.getLocation('Asia/Ho_Chi_Minh');
    });

    test('today when the time has not passed', () {
      final now = tz.TZDateTime(zone, 2026, 12, 9, 9, 15);
      expect(nextInstanceOf(now, 20, 0), tz.TZDateTime(zone, 2026, 12, 9, 20));
    });

    test('tomorrow when the time has passed or is now', () {
      final now = tz.TZDateTime(zone, 2026, 12, 9, 20);
      expect(nextInstanceOf(now, 20, 0), tz.TZDateTime(zone, 2026, 12, 10, 20));
      expect(
        nextInstanceOf(now, 8, 30),
        tz.TZDateTime(zone, 2026, 12, 10, 8, 30),
      );
    });

    test('rolls over the end of the month', () {
      final now = tz.TZDateTime(zone, 2026, 12, 31, 22);
      expect(nextInstanceOf(now, 20, 0), tz.TZDateTime(zone, 2027, 1, 1, 20));
    });
  });
}
