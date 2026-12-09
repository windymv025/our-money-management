import 'dart:async';

import 'package:flutter/widgets.dart' show Locale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/services/reminder_scheduler.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'reminder_controller.g.dart';

/// The words of the reminder notification in [language] (Story 12.2): from
/// the ARB files, with no amount and no account or fund name.
ReminderText reminderTextFor(AppLanguage language) {
  final l10n = lookupAppLocalizations(Locale(language.code));
  return ReminderText(
    title: l10n.reminderNotificationTitle,
    body: l10n.reminderNotificationBody,
    actionLabel: l10n.reminderNotificationAction,
    channelName: l10n.reminderHeading,
  );
}

/// The ID of this device, kept on it.
@Riverpod(keepAlive: true)
Future<String> deviceId(Ref ref) => ref.watch(deviceIdStoreProvider).read();

/// The reminder of the signed-in user on this device: off while nobody is
/// signed in, loading until the device ID and the document are read, then
/// every change.
@Riverpod(keepAlive: true)
Stream<ReminderSettings> reminderSettings(Ref ref) async* {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) {
    yield ReminderSettings.off;
    return;
  }
  final id = await ref.watch(deviceIdProvider.future);
  yield* ref.watch(reminderSettingsRepositoryProvider).watch(uid, id);
}

/// Whether the user may see the reminder row: this platform has a reminder
/// (local on Android, Web Push on the web, or a web browser that shows why it
/// cannot), and they are the owner or a Recorder, a locked one too (a viewer
/// records nothing). `null` while that is not known yet.
@Riverpod(keepAlive: true)
bool? reminderAvailable(Ref ref) {
  if (ref.watch(reminderSchedulerProvider).mode == ReminderMode.none) {
    return false;
  }
  final household = ref.watch(currentHouseholdProvider);
  if (!household.hasValue && !household.hasError) return null;
  final role = household.value?.role;
  return role != null && role != HouseholdRole.viewer;
}

/// Keeps the scheduled reminder in line with the saved settings, so it is
/// scheduled again (never twice) when the app opens, the language, the time
/// or the role changes, and cancelled when it is turned off, the user signs
/// out or leaves the household, or may not record any more (FR-24).
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
void reminderReconciler(Ref ref) {
  final scheduler = ref.watch(reminderSchedulerProvider);
  if (!scheduler.isSupported) return;
  final auth = ref.watch(authStateProvider);
  if (!auth.hasValue && !auth.hasError) return;
  final signedIn = auth.value != null;
  final available = ref.watch(reminderAvailableProvider);
  if (signedIn && available == null) return;
  // The web token stays while the notifications from OurMoney need it too
  // (Story 12.9): a viewer, who has no reminder, keeps it for them.
  final announcementsNeedToken =
      signedIn &&
      scheduler.mode == ReminderMode.webPush &&
      (ref.watch(reminderSettingsProvider).value?.announcementsOn ?? true);
  if (!signedIn || available != true) {
    if (!announcementsNeedToken) unawaited(scheduler.cancel());
    return;
  }
  final language = ref.watch(appLanguageProvider);
  final settings = ref.watch(reminderSettingsProvider).value;
  if (settings == null) return;
  final repository = ref.watch(reminderSettingsRepositoryProvider);
  final uid = ref.watch(authStateProvider).value?.uid;
  if (!settings.enabled) {
    // The token stays while the notifications from OurMoney need it.
    if (announcementsNeedToken) return;
    // On the web a token left in the document is removed with the browser's.
    if (scheduler.mode != ReminderMode.webPush || settings.pushToken != null) {
      unawaited(scheduler.cancel());
    }
    if (settings.pushToken != null && uid != null) {
      unawaited(() async {
        final id = await ref.read(deviceIdProvider.future);
        await repository.clearPushToken(uid, id);
      }());
    }
    return;
  }
  unawaited(() async {
    if (!await scheduler.isPermissionGranted()) {
      await scheduler.cancel();
      return;
    }
    await scheduler.schedule(
      time: settings.time,
      text: reminderTextFor(language),
      location: reminderRecordLocation,
    );
    // Web Push (Story 12.3): the server needs this browser's token and time
    // zone; keep them in the device document, and again when the browser
    // changes the token.
    final registration = await scheduler.registerPush();
    if (registration == null || uid == null) return;
    if (registration.token == settings.pushToken &&
        registration.timeZone == settings.timeZone) {
      return;
    }
    final id = await ref.read(deviceIdProvider.future);
    await repository.save(
      uid,
      id,
      settings.copyWith(
        pushToken: registration.token,
        timeZone: registration.timeZone,
      ),
    );
  }());
}

/// What the reminder row of Settings shows besides the saved settings.
class ReminderUiState {
  /// Creates the state.
  const new({this.permissionDenied = false});

  /// Whether the system refused the notification permission: the switch
  /// cannot be turned on, and the row says how to allow it.
  final bool permissionDenied;
}

/// Turns the reminder on or off and changes its time, from S34 (Story
/// 12.2).
///
/// Turning it on asks for the notification permission once; a refusal
/// leaves it off, sets [ReminderUiState.permissionDenied] and never asks
/// again by itself. A change schedules or cancels the local reminder first,
/// then saves it; a save that fails keeps the schedule. On the web (Story
/// 12.3) turning it on also registers this browser for Web Push and saves
/// its token and time zone with the settings, and turning it off drops the
/// token from the browser and from the document.
@riverpod
class ReminderController extends _$ReminderController {
  @override
  ReminderUiState build() {
    unawaited(_checkPermission());
    return const ReminderUiState();
  }

  /// A reminder on in the document whose permission is gone counts as
  /// denied.
  Future<void> _checkPermission() async {
    final scheduler = ref.read(reminderSchedulerProvider);
    if (!scheduler.isSupported) return;
    final ReminderSettings settings;
    try {
      settings = await ref.read(reminderSettingsProvider.future);
    } on Object {
      return;
    }
    if (!settings.enabled) return;
    final granted = await scheduler.isPermissionGranted();
    if (!ref.mounted || granted) return;
    state = const ReminderUiState(permissionDenied: true);
  }

  /// Turns the reminder on or off. Returns `false` when saving it failed
  /// (the schedule is kept as chosen), otherwise `true`, also when the
  /// permission was refused.
  Future<bool> setEnabled({required bool enabled}) async {
    final scheduler = ref.read(reminderSchedulerProvider);
    if (!scheduler.isSupported) return true;
    final current = await _current();
    if (enabled) {
      final granted =
          await scheduler.isPermissionGranted() ||
          await scheduler.requestPermission();
      if (!ref.mounted) return true;
      if (!granted) {
        state = const ReminderUiState(permissionDenied: true);
        return true;
      }
      state = const ReminderUiState();
      await _schedule(scheduler, current.time);
      final registration = await scheduler.registerPush();
      // On the web, a reminder with no token would never arrive: leave it off
      // and say so, as for a save that failed.
      if (scheduler.mode == ReminderMode.webPush && registration == null) {
        return false;
      }
      return await _save(
        current.copyWith(
          enabled: true,
          pushToken: registration?.token,
          timeZone: registration?.timeZone,
        ),
      );
    }
    // On the web the token stays while the notifications from OurMoney need
    // it too (Story 12.9).
    final keepToken =
        scheduler.mode == ReminderMode.webPush && current.announcementsOn;
    if (!keepToken) await scheduler.cancel();
    final saved = await _save(
      ReminderSettings(
        time: current.time,
        announcementsEnabled: current.announcementsEnabled,
      ),
    );
    if (current.pushToken != null && !keepToken) await _clearToken();
    return saved;
  }

  /// Changes the time; while the reminder is on, schedules it again at
  /// [time]. Returns `false` when saving it failed.
  Future<bool> setTime(ReminderTime time) async {
    final scheduler = ref.read(reminderSchedulerProvider);
    final current = await _current();
    if (current.enabled && scheduler.isSupported) {
      // A Web Push reminder is sent by the server from the saved time: its
      // token stays.
      if (scheduler.mode == ReminderMode.local) await scheduler.cancel();
      await _schedule(scheduler, time);
    }
    return await _save(current.copyWith(time: time));
  }

  Future<ReminderSettings> _current() async {
    try {
      return await ref.read(reminderSettingsProvider.future);
    } on Object {
      return ReminderSettings.off;
    }
  }

  Future<void> _schedule(ReminderScheduler scheduler, ReminderTime time) {
    return scheduler.schedule(
      time: time,
      text: reminderTextFor(ref.read(appLanguageProvider)),
      location: reminderRecordLocation,
    );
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
