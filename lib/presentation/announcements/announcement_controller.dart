import 'dart:async';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_announcement_stores.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/announcements/announcement_ports.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/reminders/reminder_controller.dart';
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/announcement_messaging.dart';
import 'package:our_money/services/announcement_topic_service.dart';
import 'package:our_money/services/reminder_scheduler.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'announcement_controller.g.dart';

/// Fixed `reason` of the report about Remote Config values that cannot make a
/// banner.
const String invalidAnnouncementReason = 'invalid announcement';

/// Reported when the announcement values of Remote Config cannot make a
/// banner. Holds nothing of the values: no ID, no text.
final class InvalidAnnouncementError implements Exception {
  /// Creates the report.
  const new();

  @override
  String toString() => 'InvalidAnnouncementError';
}

/// The push side of the announcements on this device (Android): no topics by
/// default (web, tests); `bootstrap` overrides it on Android. Tests override
/// it.
@Riverpod(keepAlive: true)
AnnouncementMessaging announcementMessaging(Ref ref) =>
    const NoAnnouncementMessaging();

/// The `setAnnouncementTopic` Command of the web: none by default;
/// `bootstrap` overrides it on web. Tests override it.
@Riverpod(keepAlive: true)
AnnouncementTopicCommand announcementTopicCommand(Ref ref) =>
    const NoAnnouncementTopicCommand();

/// The service that keeps this device in its announcement topic.
@Riverpod(keepAlive: true)
AnnouncementTopicService announcementTopicService(Ref ref) =>
    AnnouncementTopicService(
      messaging: ref.watch(announcementMessagingProvider),
      command: ref.watch(announcementTopicCommandProvider),
    );

/// Where this device keeps the IDs of the hidden announcements: in memory by
/// default; `bootstrap` overrides it with `shared_preferences`. Tests
/// override it.
@Riverpod(keepAlive: true)
DismissedAnnouncementStore dismissedAnnouncementStore(Ref ref) =>
    MemoryDismissedAnnouncementStore();

/// Where this Android device keeps "Thông báo từ OurMoney": in memory by
/// default; `bootstrap` overrides it with `shared_preferences`. Tests
/// override it.
@Riverpod(keepAlive: true)
AnnouncementPreferenceStore announcementPreferenceStore(Ref ref) =>
    MemoryAnnouncementPreferenceStore();

/// The plan of a household: Free until Remote Config `plan_source_enabled`
/// is on, then read from the household's plan document (Story 18.1). Tests
/// override it.
@Riverpod(keepAlive: true)
HouseholdPlanReader householdPlanReader(Ref ref) =>
    ref.watch(planReaderProvider);

/// The plan of the open household; Free while there is none or it loads.
@Riverpod(keepAlive: true)
Stream<HouseholdPlanTier> householdPlan(Ref ref) async* {
  final householdId = ref.watch(
    currentHouseholdIdProvider.select((id) => id.value),
  );
  if (householdId == null) {
    yield HouseholdPlanTier.free;
    return;
  }
  yield* ref.watch(householdPlanReaderProvider).watch(householdId);
}

/// Whether the notifications from OurMoney are pushed to this device: the
/// setting of the device document on the web, the one kept on the device on
/// Android. On by default; loading until it is read.
@Riverpod(keepAlive: true)
Stream<bool> announcementsEnabled(Ref ref) async* {
  final mode = ref.watch(reminderSchedulerProvider).mode;
  if (mode == ReminderMode.local) {
    yield* ref.watch(announcementPreferenceStoreProvider).watch();
    return;
  }
  yield ref.watch(
    reminderSettingsProvider.select(
      (settings) => settings.value?.announcementsOn ?? true,
    ),
  );
}

/// The hidden announcement IDs of this device, oldest first; hides one more
/// on [dismiss].
@Riverpod(keepAlive: true)
class DismissedAnnouncements extends _$DismissedAnnouncements {
  @override
  Future<List<String>> build() =>
      ref.watch(dismissedAnnouncementStoreProvider).read();

  /// Hides [id] on this device from now on (the newest 20 are kept).
  Future<void> dismiss(String id) async {
    final current = await future;
    final next = withDismissedAnnouncement(current, id);
    state = AsyncData(next);
    await ref.read(dismissedAnnouncementStoreProvider).write(next);
  }
}

/// The values the invalid-announcement warning was reported for last; kept
/// only to compare, never sent.
class ReportedAnnouncement {
  /// The signature of the last reported values, `null` when none.
  int? signature;
}

/// The last report, so the same wrong values are reported once.
@Riverpod(keepAlive: true)
ReportedAnnouncement reportedAnnouncement(Ref ref) => ReportedAnnouncement();

int _signatureOf(Map<String, String> values) => Object.hashAll([
  for (final key in values.keys.toList()..sort()) ...[key, values[key]],
]);

/// What Remote Config says about the banner, in the language of the app. A
/// value that cannot make a banner is reported once per change, with no
/// content, and gives no banner.
@Riverpod(keepAlive: true)
AnnouncementReading announcementReading(Ref ref) {
  final language = ref.watch(appLanguageProvider);
  final values = ref.watch(
    currentFeatureFlagsProvider.select((flags) => flags.announcementValues),
  );
  final reading = readAnnouncement(values, language);
  final reported = ref.read(reportedAnnouncementProvider);
  if (reading is! InvalidAnnouncement) {
    reported.signature = null;
  } else if (reported.signature != _signatureOf(values)) {
    reported.signature = _signatureOf(values);
    unawaited(
      ref
          .read(errorReporterProvider)
          .recordError(
            const InvalidAnnouncementError(),
            StackTrace.current,
            reason: invalidAnnouncementReason,
          ),
    );
  }
  return reading;
}

/// The announcement the banner of the book shows now, or `null`: the reading is
/// valid, the time of the device is in its window, the plan of the household
/// is in its audience and it was not hidden on this device. Worked out again
/// each time the book is built and when the app comes back to the foreground.
@riverpod
Announcement? announcementToShowNow(Ref ref) {
  final dismissed = ref.watch(dismissedAnnouncementsProvider).value;
  if (dismissed == null) return null;
  return announcementToShow(
    ref.watch(announcementReadingProvider),
    now: ref.watch(appClockProvider)(),
    plan: ref.watch(householdPlanProvider).value ?? HouseholdPlanTier.free,
    dismissed: dismissed,
  );
}

/// Logs the four announcement events with the ID only; the banner is
/// logged once per ID per session. After consent only: Analytics drops events
/// while collection is off.
class AnnouncementTracker {
  /// Creates the tracker over [analytics].
  new(this.analytics);

  /// Where the events go.
  final AnalyticsService analytics;

  final Set<String> _shown = {};

  /// The banner of [id] showed; logged the first time in the session.
  Future<void> bannerShown(String id) async {
    if (!_shown.add(id)) return;
    await analytics.logAnnouncementEvent(
      AnnouncementEvent.bannerShown,
      announcementId: id,
    );
  }

  /// The user hid the banner of [id].
  Future<void> bannerDismissed(String id) => analytics.logAnnouncementEvent(
    AnnouncementEvent.bannerDismissed,
    announcementId: id,
  );

  /// The user tapped the button of the banner of [id].
  Future<void> ctaTapped(String id) => analytics.logAnnouncementEvent(
    AnnouncementEvent.ctaTapped,
    announcementId: id,
  );

  /// The user opened the app from the push of [id].
  Future<void> pushOpened(String id) => analytics.logAnnouncementEvent(
    AnnouncementEvent.pushOpened,
    announcementId: id,
  );
}

/// The app's single [AnnouncementTracker].
@Riverpod(keepAlive: true)
AnnouncementTracker announcementTracker(Ref ref) =>
    AnnouncementTracker(ref.watch(analyticsServiceProvider));

/// The words of the announcement channel in [language].
String announcementChannelNameFor(AppLanguage language) =>
    lookupAppLocalizations(Locale(language.code)).announcementChannelName;

/// Keeps this device in the right announcement topic and the Android channel
/// made, from the sign-in, the language and the setting: on Android the
/// device subscribes itself (the topic of the language while someone is
/// signed in and the setting is on, none otherwise, so sign-out leaves it);
/// on the web, once the browser has a push token in its device document, the
/// `setAnnouncementTopic` Command does it. A call that failed (offline) runs
/// again when the connection returns or the app starts. It never asks for the
/// notification permission.
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
void announcementTopicSync(Ref ref) {
  final auth = ref.watch(authStateProvider);
  if (!auth.hasValue && !auth.hasError) return;
  final uid = auth.value?.uid;
  final language = ref.watch(appLanguageProvider);
  // Offline calls fail; a change of this value tries them again.
  ref.watch(isOnlineProvider);
  final enabled = ref.watch(announcementsEnabledProvider).value;
  final service = ref.watch(announcementTopicServiceProvider);
  final messaging = ref.watch(announcementMessagingProvider);
  if (messaging.isSupported) {
    unawaited(
      messaging.prepare(channelName: announcementChannelNameFor(language)),
    );
    if (enabled == null) return;
    unawaited(
      service.applyOnDevice(wanted: uid != null && enabled, language: language),
    );
    return;
  }
  if (ref.watch(reminderSchedulerProvider).mode != ReminderMode.webPush ||
      uid == null) {
    return;
  }
  final settings = ref.watch(reminderSettingsProvider).value;
  final token = settings?.pushToken;
  if (settings == null || token == null) return;
  unawaited(() async {
    final id = await ref.read(deviceIdProvider.future);
    await service.applyOnWeb(
      deviceId: id,
      wanted: settings.announcementsOn,
      language: language,
      tokenKey: token.hashCode,
    );
  }());
}

/// How long turning the switch off waits for the Command to leave the topic.
const Duration _leaveTopicTimeout = Duration(seconds: 5);

/// What the "Thông báo từ OurMoney" row of Settings shows besides the saved
/// setting.
class AnnouncementUiState {
  /// Creates the state.
  const new({this.permissionDenied = false});

  /// Whether the system refused the notification permission when the user
  /// turned the switch on: it stays off and the row says how to allow it.
  final bool permissionDenied;
}

/// Whether the system lets the app show notifications now; refreshed after the
/// permission was asked.
@riverpod
Future<bool> announcementPermission(Ref ref) =>
    ref.watch(reminderSchedulerProvider).isPermissionGranted();

/// Turns "Thông báo từ OurMoney" on or off from S34 (Story 12.9).
///
/// Turning it on asks for the notification permission only when the user taps
/// the switch (never at start); a refusal leaves it off and never asks again
/// by itself. On Android the setting is kept on the device; on the web it is
/// `announcements_enabled` of the device document, and turning it on also
/// registers the browser for Web Push and saves the token, which stays while
/// the reminder or the announcements need it. Whichever way, the topic sync
/// then subscribes or leaves the topic.
@riverpod
class AnnouncementController extends _$AnnouncementController {
  @override
  AnnouncementUiState build() => const AnnouncementUiState();

  /// Turns the notifications on or off. Returns `false` when saving the
  /// setting failed, otherwise `true`, also when the permission was refused.
  Future<bool> setEnabled({required bool enabled}) async {
    final scheduler = ref.read(reminderSchedulerProvider);
    if (scheduler.mode == ReminderMode.none) return true;
    if (scheduler.mode == ReminderMode.local) {
      return await _setOnDevice(scheduler, enabled: enabled);
    }
    return await _setOnWeb(scheduler, enabled: enabled);
  }

  Future<bool> _setOnDevice(
    ReminderScheduler scheduler, {
    required bool enabled,
  }) async {
    if (enabled && !await _permit(scheduler)) return true;
    await ref.read(announcementPreferenceStoreProvider).save(enabled: enabled);
    return true;
  }

  Future<bool> _setOnWeb(
    ReminderScheduler scheduler, {
    required bool enabled,
  }) async {
    if (scheduler.mode != ReminderMode.webPush) return true;
    // Settings that cannot be read are never saved over: the reminder of
    // the user would be overwritten with defaults.
    final current = await _current();
    if (current == null) return false;
    if (enabled) {
      if (!await _permit(scheduler)) return true;
      final registration = await scheduler.registerPush();
      // No token, no push: leave it off and say the save failed.
      if (registration == null) return false;
      return await _save(
        current.copyWith(
          announcementsEnabled: true,
          pushToken: registration.token,
          timeZone: registration.timeZone,
        ),
      );
    }
    final saved = await _save(current.copyWith(announcementsEnabled: false));
    // The topic is left while the server still has the token; offline, the
    // call fails and the token going later takes the topic with it.
    final token = current.pushToken;
    if (token != null) {
      try {
        await ref
            .read(announcementTopicServiceProvider)
            .applyOnWeb(
              deviceId: await ref.read(deviceIdProvider.future),
              wanted: false,
              language: ref.read(appLanguageProvider),
              tokenKey: token.hashCode,
            )
            .timeout(_leaveTopicTimeout);
      } on Object {
        // Not blocking: see above.
      }
    }
    // The token goes when the reminder does not need it either.
    if (!current.enabled) {
      await scheduler.cancel();
      if (current.pushToken != null) await _clearToken();
    }
    return saved;
  }

  /// Asks for the notification permission when it is missing; whether it is
  /// given.
  Future<bool> _permit(ReminderScheduler scheduler) async {
    final granted =
        await scheduler.isPermissionGranted() ||
        await scheduler.requestPermission();
    if (!ref.mounted) return false;
    state = AnnouncementUiState(permissionDenied: !granted);
    ref.invalidate(announcementPermissionProvider);
    return granted;
  }

  Future<ReminderSettings?> _current() async {
    try {
      return await ref.read(reminderSettingsProvider.future);
    } on Object {
      return null;
    }
  }

  Future<void> _clearToken() async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    final id = await ref.read(deviceIdProvider.future);
    await ref.read(reminderSettingsRepositoryProvider).clearPushToken(uid, id);
  }

  Future<bool> _save(ReminderSettings settings) async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return false;
    final id = await ref.read(deviceIdProvider.future);
    final result = await ref
        .read(reminderSettingsRepositoryProvider)
        .save(uid, id, settings);
    return result.isOk;
  }
}
