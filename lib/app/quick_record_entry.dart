import 'dart:async';

import 'package:our_money/app/announcement_location.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/services/announcement_messaging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'quick_record_entry.g.dart';

/// Receives the quick-record locations that surfaces outside the app send
/// (Stories 12.2, 12.4 and 12.8): the taps on the reminder notification and
/// its "Ghi ngay" button, and on the Android widget and the shortcuts of the
/// app icon, while the app runs and when they started it. Each goes through
/// [allowedQuickRecordLocation] (AD-28) and then to the router, whose
/// `redirect` applies the sign-in, consent, household and role gates.
///
/// It also receives the taps on the notifications of the announcements from
/// OurMoney (Story 12.9): a notification shown while the app was open
/// (its payload comes with the reminder taps), and one the system showed
/// (background or closed). Each logs `announcement_push_opened` and goes
/// through [allowedAnnouncementLocation] (AD-29), never to an address outside
/// the app, and then through the same `redirect`.
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
void quickRecordEntry(Ref ref) {
  final scheduler = ref.watch(reminderSchedulerProvider);
  final router = ref.watch(routerProvider);
  void openAnnouncement(String id, String? route) {
    if (!ref.mounted) return;
    unawaited(ref.read(announcementTrackerProvider).pushOpened(id));
    router.go(allowedAnnouncementLocation(route));
  }

  void open(String? location) {
    if (location == null || !ref.mounted) return;
    final announcement = parseAnnouncementPayload(location);
    if (announcement != null) {
      openAnnouncement(announcement.id, announcement.route);
      return;
    }
    router.go(allowedQuickRecordLocation(location));
  }

  void openTap(AnnouncementTap? tap) {
    if (tap != null) openAnnouncement(tap.id, tap.route);
  }

  final messaging = ref.watch(announcementMessagingProvider);
  final messagingTaps = messaging.taps.listen(openTap);

  final surface = ref.watch(quickRecordSurfaceProvider);
  final shortcuts = ref.watch(appShortcutsProvider);
  final taps = scheduler.taps.listen(open);
  final surfaceTaps = surface.taps.listen(open);
  final shortcutTaps = shortcuts.taps.listen(open);
  ref.onDispose(() {
    unawaited(taps.cancel());
    unawaited(surfaceTaps.cancel());
    unawaited(shortcutTaps.cancel());
    unawaited(messagingTaps.cancel());
  });
  unawaited(scheduler.takeLaunchLocation().then(open));
  unawaited(surface.takeLaunchLocation().then(open));
  unawaited(messaging.takeLaunchTap().then(openTap));
}
