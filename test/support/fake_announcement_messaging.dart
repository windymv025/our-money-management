import 'dart:async';

import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/services/announcement_messaging.dart';

/// An [AnnouncementMessaging] that records the topic calls and lets a test
/// send taps. [supported] says whether the device subscribes itself.
class FakeAnnouncementMessaging implements AnnouncementMessaging {
  /// Creates the fake.
  new({this.supported = true, this.launchTap});

  /// Whether [isSupported] is true.
  final bool supported;

  /// What [takeLaunchTap] answers once.
  AnnouncementTap? launchTap;

  /// Every `subscribe:<topic>` and `unsubscribe:<topic>`, in order.
  final List<String> calls = [];

  /// When set, every topic call fails (offline).
  bool failing = false;

  /// The channel names [prepare] was called with.
  final List<String> channels = [];

  final StreamController<AnnouncementTap> _taps = StreamController.broadcast();

  /// The topics the device is in now.
  final Set<String> topics = {};

  /// Sends [tap] as if the user tapped a notification.
  void tap(AnnouncementTap tap) => _taps.add(tap);

  @override
  bool get isSupported => supported;

  @override
  Future<bool> subscribe(String topic) async {
    calls.add('subscribe:$topic');
    if (failing) return false;
    topics.add(topic);
    return true;
  }

  @override
  Future<bool> unsubscribe(String topic) async {
    calls.add('unsubscribe:$topic');
    if (failing) return false;
    topics.remove(topic);
    return true;
  }

  @override
  Future<void> prepare({required String channelName}) async {
    channels.add(channelName);
  }

  @override
  Stream<AnnouncementTap> get taps => _taps.stream;

  @override
  Future<AnnouncementTap?> takeLaunchTap() async {
    final tap = launchTap;
    launchTap = null;
    return tap;
  }
}

/// An [AnnouncementTopicCommand] that records its calls.
class FakeAnnouncementTopicCommand implements AnnouncementTopicCommand {
  /// Every call, in order.
  final List<({String deviceId, bool enabled, AppLanguage language})> calls =
      [];

  /// Whether a call works.
  bool works = true;

  @override
  Future<bool> call({
    required String deviceId,
    required bool enabled,
    required AppLanguage language,
  }) async {
    calls.add((deviceId: deviceId, enabled: enabled, language: language));
    return works;
  }
}
