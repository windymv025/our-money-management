import 'package:our_money/services/reminder_scheduler.dart';

final RegExp _iosVersion = RegExp(r'OS (\d+)[_.](\d+)');

/// Whether [userAgent] is an iPhone, iPod touch or iPad (not an iPad that
/// says "Macintosh").
bool isIosDevice(String userAgent) =>
    userAgent.contains('iPhone') ||
    userAgent.contains('iPod') ||
    userAgent.contains('iPad');

/// Whether the iOS in [userAgent] is 16.4 or later, the first version with
/// Web Push (for Home Screen apps). `false` when the version is not in it.
bool iosSupportsWebPush(String userAgent) {
  final match = _iosVersion.firstMatch(userAgent);
  if (match == null) return false;
  final major = int.parse(match.group(1)!);
  final minor = int.parse(match.group(2)!);
  return major > 16 || (major == 16 && minor >= 4);
}

/// The [ReminderMode] of a browser (Story 12.3, UX-DR279, UX-DR397):
/// [vapidConfigured] is whether this build has a Web Push key,
/// [pushApiPresent] whether the browser has notifications, service workers
/// and push, [standalone] whether the app was opened from the Home Screen.
///
/// iOS gives Web Push to Home Screen apps on 16.4 and later only; so Safari
/// on an iPhone before 16.4 can never have it, and in a tab it must add the
/// app to the Home Screen first.
ReminderMode webReminderMode({
  required String userAgent,
  required bool standalone,
  required bool pushApiPresent,
  required bool vapidConfigured,
}) {
  if (!vapidConfigured) return ReminderMode.none;
  if (isIosDevice(userAgent)) {
    if (!iosSupportsWebPush(userAgent)) return ReminderMode.unsupportedBrowser;
    if (!standalone) return ReminderMode.needsHomeScreen;
  }
  return pushApiPresent
      ? ReminderMode.webPush
      : ReminderMode.unsupportedBrowser;
}
