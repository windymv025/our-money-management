/// How the adapters that call a Command (AD-5) tell a missing connection
/// from a Command's own answer.
library;

import 'package:our_money/services/connectivity_service.dart';

/// `FirebaseFunctionsException` codes that mean the device could not reach
/// the Command.
const Set<String> commandNetworkErrorCodes = {
  'unavailable',
  'deadline-exceeded',
  'network-request-failed',
};

/// Whether a Command error [code] means the device could not reach the
/// Command.
bool isCommandNetworkErrorCode(String code) =>
    commandNetworkErrorCodes.contains(code);

/// Whether a Command error is the web SDK's answer to a request that never
/// reached the server (offline): code `internal` with the message
/// `internal`. A Command's own internal errors say `Internal error.`.
bool isWebOfflineError({
  required bool isWeb,
  required String code,
  required String? message,
}) => isWeb && code == 'internal' && message == 'internal';

/// Whether a Command may be sent: `false` only when [connectivity] says the
/// device is offline. `true` without [connectivity] (no check) and when it
/// fails (it never does by contract), so nothing is blocked by mistake.
///
/// Offline, the adapters fail at once with `NetworkRequiredFailure`, without
/// calling the Command or reporting anything (Story 2.8).
Future<bool> mayReachCommands(ConnectivityService? connectivity) async {
  if (connectivity == null) return true;
  try {
    return await connectivity.isOnline();
  } on Object {
    return true;
  }
}
