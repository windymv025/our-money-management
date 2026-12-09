import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:our_money/services/impl/push/web_push_client.dart';

/// The path, under the web root, of the worker that shows the Web Push. It
/// is in its own folder, so its scope (`/push/`) never takes over the app
/// shell worker of Story 1.9, which holds the scope `/`.
const String pushWorkerPath = 'push/sw.js';

/// How long a call waits for the browser's push service.
const Duration webPushTimeout = Duration(seconds: 15);

/// [WebPushClient] over `firebase_messaging` and the browser's permission
/// (Story 12.3). The permission and the time zone are the browser's own and
/// come from the web factory.
class FirebaseWebPushClient implements WebPushClient {
  /// Creates the client for the Web Push key [vapidKey].
  new({
    required this.vapidKey,
    required this._permissionGranted,
    required this._requestPermission,
    required this._timeZone,
  });

  /// The public Web Push key of the Firebase project.
  final String vapidKey;

  final Future<bool> Function() _permissionGranted;
  final Future<bool> Function() _requestPermission;
  final String? Function() _timeZone;

  @override
  Future<bool> isGranted() async => await _permissionGranted();

  @override
  Future<bool> requestPermission() async => await _requestPermission();

  @override
  Future<String?> token() async {
    final messaging = FirebaseMessaging.instance;
    // Deprecated for `register` and `onRegistered`, which are events that
    // give no answer when the browser is registered already; `getToken`
    // answers at once.
    // ignore: deprecated_member_use
    final token = messaging.getToken(
      vapidKey: vapidKey,
      serviceWorkerScriptPath: pushWorkerPath,
    );
    return await token.timeout(webPushTimeout);
  }

  @override
  Future<void> deleteToken() async {
    final messaging = FirebaseMessaging.instance;
    // Deprecated like `getToken` above, for the same reason.
    // ignore: deprecated_member_use
    final deleted = messaging.deleteToken();
    await deleted.timeout(webPushTimeout);
  }

  @override
  String? get timeZone => _timeZone();
}
