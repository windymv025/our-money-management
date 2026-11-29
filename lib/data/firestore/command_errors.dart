/// How the adapters that call a Command (AD-5) tell a missing connection
/// from a Command's own answer.
library;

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
