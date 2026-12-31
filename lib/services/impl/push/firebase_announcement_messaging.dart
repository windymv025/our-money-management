import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:our_money/services/announcement_messaging.dart';

/// The ID of the Android notification channel of the announcements. The
/// manifest names it as the default channel of Firebase messages, so a
/// message that arrives while the app is in the background lands in it.
const String announcementChannelId = 'announcements';

/// The base ID of the local notifications of announcements shown while the
/// app is open; they are told apart by the message.
const int _announcementNotificationId = 1290;

/// [AnnouncementMessaging] over `firebase_messaging` (Android, Story 12.9).
///
/// Topic subscription needs no notification permission. A message that
/// arrives while the app is open is shown again as a local notification on
/// the same channel, with the same title and text and the announcement as
/// its payload; a tap on it reaches the app through the reminder scheduler's
/// notification plugin (the one `flutter_local_notifications` start of the
/// app), which sends the payload to the quick-record entry. A tap on a
/// notification the system showed (app in the background or closed) comes
/// from `onMessageOpenedApp` and `getInitialMessage`.
///
/// Only `lib/services/impl/` may import `firebase_messaging` (AD-1).
class FirebaseAnnouncementMessaging implements AnnouncementMessaging {
  /// Creates the messaging. [messaging] and [notifications] default to the
  /// plugins' instances, read only when needed.
  new({
    FirebaseMessaging? messaging,
    FlutterLocalNotificationsPlugin? notifications,
    Stream<RemoteMessage>? onMessage,
    Stream<RemoteMessage>? onMessageOpenedApp,
  }) : _messagingOverride = messaging,
       _notificationsOverride = notifications,
       _onMessageOverride = onMessage,
       _onOpenedOverride = onMessageOpenedApp;

  final Stream<RemoteMessage>? _onMessageOverride;
  final Stream<RemoteMessage>? _onOpenedOverride;

  final FirebaseMessaging? _messagingOverride;
  final FlutterLocalNotificationsPlugin? _notificationsOverride;
  final StreamController<AnnouncementTap> _taps = StreamController.broadcast();
  // Both live as long as the app: the messaging is the app's single one.
  // ignore: cancel_subscriptions, they live as long as the app
  StreamSubscription<RemoteMessage>? _foreground;
  // ignore: cancel_subscriptions, they live as long as the app
  StreamSubscription<RemoteMessage>? _opened;
  String _channelName = 'Announcements';
  bool _launchTaken = false;

  FirebaseMessaging get _messaging =>
      _messagingOverride ?? FirebaseMessaging.instance;

  FlutterLocalNotificationsPlugin get _notifications =>
      _notificationsOverride ?? FlutterLocalNotificationsPlugin();

  @override
  bool get isSupported => true;

  @override
  Stream<AnnouncementTap> get taps => _taps.stream;

  @override
  Future<bool> subscribe(String topic) async {
    try {
      await _messaging.subscribeToTopic(topic);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> unsubscribe(String topic) async {
    try {
      await _messaging.unsubscribeFromTopic(topic);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> prepare({required String channelName}) async {
    _channelName = channelName;
    try {
      await _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            AndroidNotificationChannel(announcementChannelId, channelName),
          );
    } on Object {
      // No channel this time: the next start or language change tries again.
    }
    try {
      _foreground ??= (_onMessageOverride ?? FirebaseMessaging.onMessage)
          .listen(_show);
      _opened ??= (_onOpenedOverride ?? FirebaseMessaging.onMessageOpenedApp)
          .listen(_onOpened);
    } on Object {
      // Firebase is not there: nothing arrives, nothing to show.
    }
  }

  void _onOpened(RemoteMessage message) {
    final tap = announcementTapOf(message.data);
    if (tap != null && !_taps.isClosed) _taps.add(tap);
  }

  Future<void> _show(RemoteMessage message) async {
    final tap = announcementTapOf(message.data);
    final title = message.notification?.title ?? message.data['title'];
    final body = message.notification?.body ?? message.data['body'];
    if (tap == null || title is! String || title.isEmpty) return;
    try {
      await _notifications.show(
        id: _announcementNotificationId,
        title: title,
        body: body is String ? body : null,
        payload: announcementPayload(id: tap.id, route: tap.route),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            announcementChannelId,
            _channelName,
            icon: 'ic_stat_notification',
          ),
        ),
      );
    } on Object {
      // The message is not shown; the banner of the book still tells it.
    }
  }

  @override
  Future<AnnouncementTap?> takeLaunchTap() async {
    if (_launchTaken) return null;
    _launchTaken = true;
    try {
      final message = await _messaging.getInitialMessage();
      return message == null ? null : announcementTapOf(message.data);
    } on Object {
      return null;
    }
  }
}
