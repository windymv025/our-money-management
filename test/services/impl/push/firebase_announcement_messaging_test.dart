import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/announcement_messaging.dart';
import 'package:our_money/services/impl/push/firebase_announcement_messaging.dart';

class _FakeMessaging extends Fake implements FirebaseMessaging {
  final List<String> calls = [];
  bool failing = false;
  RemoteMessage? initial;

  @override
  Future<void> subscribeToTopic(String topic) async {
    if (failing) throw StateError('plugin');
    calls.add('subscribe:$topic');
  }

  @override
  Future<void> unsubscribeFromTopic(String topic) async {
    if (failing) throw StateError('plugin');
    calls.add('unsubscribe:$topic');
  }

  @override
  Future<RemoteMessage?> getInitialMessage() async => initial;
}

class _Shown {
  new(this.title, this.body, this.payload, this.channelId);

  final String? title;
  final String? body;
  final String? payload;
  final String? channelId;
}

class _FakeNotifications extends Fake
    implements FlutterLocalNotificationsPlugin {
  final List<_Shown> shown = [];

  @override
  T? resolvePlatformSpecificImplementation<
    T extends FlutterLocalNotificationsPlatform
  >() => null;

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    shown.add(
      _Shown(title, body, payload, notificationDetails?.android?.channelId),
    );
  }
}

RemoteMessage _message({
  Map<String, dynamic> data = const {},
  String? title,
  String? body,
}) => RemoteMessage(
  data: data,
  notification: title == null
      ? null
      : RemoteNotification(title: title, body: body),
);

void main() {
  late _FakeMessaging messaging;
  late _FakeNotifications notifications;
  late StreamController<RemoteMessage> foreground;
  late StreamController<RemoteMessage> opened;
  late FirebaseAnnouncementMessaging service;

  setUp(() {
    messaging = _FakeMessaging();
    notifications = _FakeNotifications();
    foreground = StreamController<RemoteMessage>.broadcast();
    opened = StreamController<RemoteMessage>.broadcast();
    service = FirebaseAnnouncementMessaging(
      messaging: messaging,
      notifications: notifications,
      onMessage: foreground.stream,
      onMessageOpenedApp: opened.stream,
    );
  });

  tearDown(() async {
    await foreground.close();
    await opened.close();
  });

  test('is supported, and the channel is named announcements', () {
    expect(service.isSupported, isTrue);
    expect(announcementChannelId, 'announcements');
  });

  group('a message that arrives while the app is open', () {
    test('is shown on the announcements channel with the announcement as '
        'its payload', () async {
      await service.prepare(channelName: 'Thông báo chung');

      foreground.add(
        _message(
          title: 'Có tin mới',
          body: 'Mở xem',
          data: {'announcement_id': 'news_1', 'route': '/book'},
        ),
      );
      await pumpEventQueue();

      final shown = notifications.shown.single;
      expect(shown.channelId, announcementChannelId);
      expect(shown.title, 'Có tin mới');
      expect(shown.body, 'Mở xem');
      expect(parseAnnouncementPayload(shown.payload), (
        id: 'news_1',
        route: '/book',
      ));
    });

    test(
      'takes the text from the data when there is no notification',
      () async {
        await service.prepare(channelName: 'x');
        foreground.add(
          _message(data: {'announcement_id': 'a1', 'title': 'T', 'body': 'B'}),
        );
        await pumpEventQueue();
        expect(notifications.shown.single.title, 'T');
        expect(notifications.shown.single.body, 'B');
      },
    );

    test('is skipped without a valid announcement_id or a title', () async {
      await service.prepare(channelName: 'x');
      foreground
        ..add(_message(title: 'No id'))
        ..add(_message(title: 'Bad id', data: {'announcement_id': 'Bad Id!'}))
        ..add(_message(title: '', data: {'announcement_id': 'a1'}))
        ..add(_message(data: {'announcement_id': 'a1'}));
      await pumpEventQueue();
      expect(notifications.shown, isEmpty);
    });
  });

  group('taps', () {
    test('an opened message emits the id and route', () async {
      await service.prepare(channelName: 'x');
      final taps = <AnnouncementTap>[];
      final subscription = service.taps.listen(taps.add);

      opened
        ..add(_message(data: {'announcement_id': 'a1', 'route': '/reports'}))
        ..add(_message(data: {'other': 'x'}));
      await pumpEventQueue();

      expect(taps, [const AnnouncementTap(id: 'a1', route: '/reports')]);
      await subscription.cancel();
    });

    test('the message that started the app is taken once', () async {
      messaging.initial = _message(
        data: {'announcement_id': 'a1', 'route': '/book'},
      );
      expect(
        await service.takeLaunchTap(),
        const AnnouncementTap(id: 'a1', route: '/book'),
      );
      expect(await service.takeLaunchTap(), isNull);
    });

    test('a launch message that is not an announcement is none', () async {
      messaging.initial = _message(data: {'x': 'y'});
      expect(await service.takeLaunchTap(), isNull);
    });
  });

  group('topics', () {
    test(
      'subscribe and unsubscribe pass the topic and say it worked',
      () async {
        expect(await service.subscribe('announcements_vi'), isTrue);
        expect(await service.unsubscribe('announcements_en'), isTrue);
        expect(messaging.calls, [
          'subscribe:announcements_vi',
          'unsubscribe:announcements_en',
        ]);
      },
    );

    test('return false, and never throw, when the plugin throws', () async {
      messaging.failing = true;
      expect(await service.subscribe('announcements_vi'), isFalse);
      expect(await service.unsubscribe('announcements_vi'), isFalse);
    });
  });
}
