import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/services/impl/push/device_push_service.dart';
import 'package:our_money/services/impl/push/web_push_client.dart';
import 'package:our_money/services/impl/push/web_push_reminder_scheduler.dart';
import 'package:our_money/services/reminder_scheduler.dart';

class _FakeWebPushClient implements WebPushClient {
  bool granted = true;
  bool grantsOnRequest = true;
  String? tokenValue = 'tok-1';
  Exception? error;
  int requests = 0;
  int tokens = 0;
  int deletes = 0;

  @override
  Future<bool> isGranted() async {
    if (error != null) throw error!;
    return granted;
  }

  @override
  Future<bool> requestPermission() async {
    requests++;
    if (error != null) throw error!;
    if (grantsOnRequest) granted = true;
    return granted;
  }

  @override
  Future<String?> token() async {
    tokens++;
    if (error != null) throw error!;
    return tokenValue;
  }

  @override
  Future<void> deleteToken() async {
    deletes++;
    if (error != null) throw error!;
  }

  @override
  String? get timeZone => 'Asia/Ho_Chi_Minh';
}

const _text = ReminderText(
  title: 't',
  body: 'b',
  actionLabel: 'a',
  channelName: 'c',
);

void main() {
  late _FakeWebPushClient client;

  setUp(() => client = _FakeWebPushClient());

  WebPushReminderScheduler scheduler([
    ReminderMode mode = ReminderMode.webPush,
  ]) => WebPushReminderScheduler(mode: mode, client: client);

  group('WebPushReminderScheduler', () {
    test('supports the reminder only in the Web Push mode', () {
      expect(scheduler().isSupported, isTrue);
      expect(scheduler(ReminderMode.needsHomeScreen).isSupported, isFalse);
      expect(scheduler(ReminderMode.unsupportedBrowser).isSupported, isFalse);
    });

    test(
      'asks the browser for the permission and says what it answered',
      () async {
        client
          ..granted = false
          ..grantsOnRequest = false;
        final s = scheduler();
        expect(await s.isPermissionGranted(), isFalse);
        expect(await s.requestPermission(), isFalse);
        client.grantsOnRequest = true;
        expect(await s.requestPermission(), isTrue);
        expect(await s.isPermissionGranted(), isTrue);
      },
    );

    test(
      'registers the token and time zone once the permission is given',
      () async {
        final registration = await scheduler().registerPush();
        expect(registration!.token, 'tok-1');
        expect(registration.timeZone, 'Asia/Ho_Chi_Minh');
      },
    );

    test('registers nothing without the permission or a token', () async {
      client.granted = false;
      expect(await scheduler().registerPush(), isNull);
      expect(client.tokens, 0);
      client
        ..granted = true
        ..tokenValue = null;
      expect(await scheduler().registerPush(), isNull);
      client.tokenValue = '';
      expect(await scheduler().registerPush(), isNull);
    });

    test('a mode that cannot have it never asks or registers', () async {
      for (final mode in [
        ReminderMode.needsHomeScreen,
        ReminderMode.unsupportedBrowser,
      ]) {
        final s = scheduler(mode);
        expect(await s.isPermissionGranted(), isFalse);
        expect(await s.requestPermission(), isFalse);
        expect(await s.registerPush(), isNull);
        await s.cancel();
      }
      expect(client.requests, 0);
      expect(client.tokens, 0);
      expect(client.deletes, 0);
    });

    test('scheduling does nothing on the device', () async {
      await scheduler().schedule(
        time: ReminderTime.defaultTime,
        text: _text,
        location: '/x',
      );
      expect(client.tokens, 0);
      expect(await scheduler().takeLaunchLocation(), isNull);
      expect(await scheduler().taps.isEmpty, isTrue);
    });

    test('cancel drops the browser token, only with the permission', () async {
      await scheduler().cancel();
      expect(client.deletes, 1);
      client.granted = false;
      await scheduler().cancel();
      expect(client.deletes, 1);
    });

    test('a failing browser never throws', () async {
      client.error = Exception('push service down');
      final s = scheduler();
      expect(await s.isPermissionGranted(), isFalse);
      expect(await s.requestPermission(), isFalse);
      expect(await s.registerPush(), isNull);
      await s.cancel();
    });
  });

  group('DevicePushService', () {
    test('removes the stored token, then the browser token', () async {
      final log = <String>[];
      final service = DevicePushService(
        scheduler: scheduler(),
        clearStoredToken: () async => log.add('stored'),
      );
      await service.removeDeviceToken();
      expect(log, ['stored']);
      expect(client.deletes, 1);
    });

    test('does nothing where the reminder is not Web Push', () async {
      var cleared = false;
      final service = DevicePushService(
        scheduler: scheduler(ReminderMode.needsHomeScreen),
        clearStoredToken: () async => cleared = true,
      );
      await service.removeDeviceToken();
      expect(cleared, isFalse);
      expect(client.deletes, 0);
    });

    test('a step that fails does not stop the next or throw', () async {
      final service = DevicePushService(
        scheduler: scheduler(),
        clearStoredToken: () async => throw StateError('offline'),
      );
      await service.removeDeviceToken();
      expect(client.deletes, 1);
    });
  });
}
