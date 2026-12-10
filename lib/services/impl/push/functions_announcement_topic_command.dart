import 'package:cloud_functions/cloud_functions.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/services/announcement_messaging.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;

/// The name of the Command that sets the announcement topic of a browser.
const String setAnnouncementTopicCommand = 'setAnnouncementTopic';

/// The request of `setAnnouncementTopic`: the device, the switch and the
/// language. Never a push token: the server reads that from the device
/// document of the caller.
Map<String, Object> announcementTopicPayload({
  required String deviceId,
  required bool enabled,
  required AppLanguage language,
}) => {'device_id': deviceId, 'enabled': enabled, 'language': language.code};

/// [AnnouncementTopicCommand] over the `setAnnouncementTopic` callable
/// function (web, Story 12.9).
class FunctionsAnnouncementTopicCommand implements AnnouncementTopicCommand {
  /// Creates the command. [functions] defaults to the instance of the
  /// default Firebase app in [functionsRegion], read only when needed.
  new({FirebaseFunctions? functions}) : _functionsOverride = functions;

  final FirebaseFunctions? _functionsOverride;

  @override
  Future<bool> call({
    required String deviceId,
    required bool enabled,
    required AppLanguage language,
  }) async {
    try {
      final functions =
          _functionsOverride ??
          FirebaseFunctions.instanceFor(region: functionsRegion);
      await functions
          .httpsCallable(setAnnouncementTopicCommand)
          .call<Object?>(
            announcementTopicPayload(
              deviceId: deviceId,
              enabled: enabled,
              language: language,
            ),
          );
      return true;
    } on Object {
      // Offline or refused: the sync asks again at the next change or start.
      return false;
    }
  }
}
