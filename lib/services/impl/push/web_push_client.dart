/// What the web reminder needs from the browser's push stack (Story 12.3):
/// the notification permission, this browser's Web Push token and its time
/// zone. The real one is `FirebaseWebPushClient`; tests use a fake.
///
/// Every method never throws.
abstract interface class WebPushClient {
  /// Whether the browser lets the app show notifications now.
  Future<bool> isGranted();

  /// Asks the browser for the notification permission (from a tap) and says
  /// whether it was given. A permission refused before is not asked again.
  Future<bool> requestPermission();

  /// This browser's Web Push token; `null` when it cannot be had.
  Future<String?> token();

  /// Drops this browser's Web Push token, so the server's pushes to it stop.
  Future<void> deleteToken();

  /// The IANA time zone of this browser, `null` when unknown.
  String? get timeZone;
}
