import 'dart:async';

import 'package:our_money/services/push_service.dart';
import 'package:our_money/services/reminder_scheduler.dart';

/// How long sign-out waits for the token to go: offline, the removal waits
/// in the write queue and must not hold sign-out.
const Duration removeTokenTimeout = Duration(seconds: 5);

/// [PushService] for the web reminder (Story 12.3): at sign-out removes the
/// token from this device's document while the user is still signed in, then
/// from the browser, so the server's pushes to it stop (AD-15).
///
/// Does nothing where the reminder is not Web Push. A step that fails or
/// takes longer than [removeTokenTimeout] is skipped; the server removes a
/// token that no longer works.
class DevicePushService implements PushService {
  /// Creates the service. `clearStoredToken` removes the token from the
  /// device document of the signed-in user.
  const new({required this._scheduler, required this._clearStoredToken});

  final ReminderScheduler _scheduler;
  final Future<void> Function() _clearStoredToken;

  @override
  Future<void> removeDeviceToken() async {
    if (_scheduler.mode != ReminderMode.webPush) return;
    try {
      await _clearStoredToken().timeout(removeTokenTimeout);
    } on Object {
      // Skipped: see the class comment.
    }
    try {
      await _scheduler.cancel().timeout(removeTokenTimeout);
    } on Object {
      // Skipped: see the class comment.
    }
  }
}
