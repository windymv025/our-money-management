import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/services/announcement_messaging.dart';

/// Keeps this device in the one announcement topic it should be in (AD-29).
///
/// On Android the device subscribes itself ([applyOnDevice]): the topic of
/// the interface language while someone is signed in and the setting is on,
/// no topic otherwise; a change of language drops the old topic first. On
/// the web the Command does it ([applyOnWeb]). A call repeats nothing that
/// already worked, and one that failed (offline) is asked again by the next
/// call.
class AnnouncementTopicService {
  /// Creates the service over the device [messaging] and the web [command].
  new({required this.messaging, required this.command});

  /// The device's topics (Android).
  final AnnouncementMessaging messaging;

  /// The Command of the web.
  final AnnouncementTopicCommand command;

  bool _deviceApplied = false;
  String? _deviceTopic;
  String? _webApplied;

  /// Puts the device in the topic of [language] when [wanted], else in none.
  /// Returns whether the device is in the wanted state now.
  Future<bool> applyOnDevice({
    required bool wanted,
    required AppLanguage language,
  }) async {
    if (!messaging.isSupported) return false;
    final topic = wanted ? announcementTopicOf(language) : null;
    if (_deviceApplied && _deviceTopic == topic) return true;
    var ok = true;
    for (final other in announcementTopics) {
      if (other != topic && !await messaging.unsubscribe(other)) ok = false;
    }
    if (topic != null && !await messaging.subscribe(topic)) ok = false;
    if (ok) {
      _deviceApplied = true;
      _deviceTopic = topic;
    }
    return ok;
  }

  /// Asks the Command to set [wanted] in [language] for [deviceId] (the
  /// browser's push token is read by the server). [tokenKey] only tells a
  /// new registration of the browser apart; it is never sent. Returns
  /// whether it worked.
  Future<bool> applyOnWeb({
    required String deviceId,
    required bool wanted,
    required AppLanguage language,
    required int tokenKey,
  }) async {
    final state = '$deviceId|$wanted|${language.code}|$tokenKey';
    if (_webApplied == state) return true;
    final ok = await command.call(
      deviceId: deviceId,
      enabled: wanted,
      language: language,
    );
    if (ok) _webApplied = state;
    return ok;
  }
}
