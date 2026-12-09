import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/settings/user_settings.dart';

/// The FCM topic of the announcements in [language] (AD-29): one per device.
String announcementTopicOf(AppLanguage language) =>
    'announcements_${language.code}';

/// The two announcement topics, in every language.
final List<String> announcementTopics = [
  for (final language in AppLanguage.values) announcementTopicOf(language),
];

/// A tap on an announcement notification: its `announcement_id` and the
/// `route` it carried (unchecked: `allowedAnnouncementLocation` checks it).
@immutable
final class AnnouncementTap {
  /// Creates the tap.
  const new({required this.id, this.route});

  /// The announcement's ID.
  final String id;

  /// The route of the message, or `null`.
  final String? route;

  @override
  bool operator ==(Object other) =>
      other is AnnouncementTap && other.id == id && other.route == route;

  @override
  int get hashCode => Object.hash(id, route);
}

/// The announcement a push [data] map names (custom data `announcement_id`
/// and optional `route`), or `null` when it names none.
AnnouncementTap? announcementTapOf(Map<String, Object?> data) {
  final id = data['announcement_id'];
  if (id is! String || !isAnnouncementId(id)) return null;
  final route = data['route'];
  return AnnouncementTap(id: id, route: route is String ? route : null);
}

/// The start of the payload of a notification shown for an announcement.
const String announcementPayloadPrefix = 'announcement:';

/// The payload a local notification of an announcement carries: its ID and
/// route, so a tap can log the event and open the place.
String announcementPayload({required String id, String? route}) =>
    '$announcementPayloadPrefix${jsonEncode({'id': id, 'route': ?route})}';

/// The announcement a notification [payload] names, or `null` when it is not
/// the payload of an announcement.
({String id, String? route})? parseAnnouncementPayload(String? payload) {
  if (payload == null || !payload.startsWith(announcementPayloadPrefix)) {
    return null;
  }
  try {
    final json = jsonDecode(
      payload.substring(announcementPayloadPrefix.length),
    );
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final route = json['route'];
    if (id is! String || !isAnnouncementId(id)) return null;
    return (id: id, route: route is String ? route : null);
  } on FormatException {
    return null;
  }
}

/// The push side of the announcements on Android (Story 12.9, AD-29): topic
/// subscriptions of this device, the notification channel, and the taps on
/// notifications that came from Firebase Console.
///
/// Subscribing needs no notification permission and reads no ledger data.
/// Every method never throws.
abstract interface class AnnouncementMessaging {
  /// Whether this device subscribes itself to topics (Android). On the web
  /// the `setAnnouncementTopic` Command does it.
  bool get isSupported;

  /// Subscribes the device to [topic]; whether it worked.
  Future<bool> subscribe(String topic);

  /// Unsubscribes the device from [topic]; whether it worked.
  Future<bool> unsubscribe(String topic);

  /// Makes the notification channel `announcements` named [channelName], and
  /// starts showing the messages that arrive while the app is open.
  Future<void> prepare({required String channelName});

  /// The taps on announcement notifications while the app runs.
  Stream<AnnouncementTap> get taps;

  /// The tap that started the app, once; `null` when none did.
  Future<AnnouncementTap?> takeLaunchTap();
}

/// [AnnouncementMessaging] of a platform without device topics (web, tests).
class NoAnnouncementMessaging implements AnnouncementMessaging {
  /// Creates the messaging.
  const new();

  @override
  bool get isSupported => false;

  @override
  Future<bool> subscribe(String topic) async => false;

  @override
  Future<bool> unsubscribe(String topic) async => false;

  @override
  Future<void> prepare({required String channelName}) async {}

  @override
  Stream<AnnouncementTap> get taps => const Stream.empty();

  @override
  Future<AnnouncementTap?> takeLaunchTap() async => null;
}

/// Sets the announcement topic of this browser through the
/// `setAnnouncementTopic` Command. The server reads the push token from the
/// device document of the caller, never from the app.
abstract interface class AnnouncementTopicCommand {
  /// Asks for [enabled] in [language] for [deviceId]; whether it worked.
  /// Never throws.
  Future<bool> call({
    required String deviceId,
    required bool enabled,
    required AppLanguage language,
  });
}

/// [AnnouncementTopicCommand] of a platform without the Command: always
/// fails.
class NoAnnouncementTopicCommand implements AnnouncementTopicCommand {
  /// Creates the command.
  const new();

  @override
  Future<bool> call({
    required String deviceId,
    required bool enabled,
    required AppLanguage language,
  }) async => false;
}
