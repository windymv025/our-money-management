import 'dart:async';

import 'package:flutter/widgets.dart' show Locale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/quick_notification/quick_notification_data.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/widgets/quick_record_widget_data.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'quick_notification_controller.g.dart';

/// The words and locations of the ongoing quick-record notification in
/// [language] (Story 12.6): from the ARB files, with no amount, note, or
/// account, category, fund or household name.
QuickNotificationData quickNotificationDataFor(AppLanguage language) {
  final l10n = lookupAppLocalizations(Locale(language.code));
  QuickRecordWidgetButton button(String kind, String text, String label) =>
      QuickRecordWidgetButton(
        text: text,
        description: label,
        location: notificationRecordLocation(kind),
      );
  return QuickNotificationData(
    title: l10n.appTitle,
    body: l10n.quickNotificationBody,
    expense: button('expense', l10n.widgetExpenseText, l10n.widgetExpenseLabel),
    income: button('income', l10n.widgetIncomeText, l10n.widgetIncomeLabel),
    transfer: button(
      'transfer',
      l10n.widgetTransferText,
      l10n.widgetTransferLabel,
    ),
  );
}

/// Whether the user may have the notification: this platform has one, and
/// they may record (the owner or a Recorder; a viewer and a locked Recorder
/// record nothing, Story 12.6). `null` while
/// the household or the role is not known yet, also when it cannot be read.
@Riverpod(keepAlive: true)
bool? quickNotificationAvailable(Ref ref) {
  if (!ref.watch(quickNotificationProvider).isSupported) return false;
  // The household is null while its ID is not known yet: only an ID that is
  // known to be absent means there is no household.
  final id = ref.watch(currentHouseholdIdProvider);
  if (id.isLoading || id.hasError) return null;
  if (id.value == null) return false;
  final household = ref.watch(currentHouseholdProvider);
  if (household.isLoading || household.hasError) return null;
  return household.value?.can(HouseholdPermission.recordTransactions) ?? false;
}

/// Runs the calls to the notification one after another, so a show that
/// started before a cancel never lands after it.
class NotificationQueue {
  Future<void> _tail = Future<void>.value();

  /// Runs [task] after every task added before it; a task that throws does
  /// not stop the next ones.
  void add(Future<void> Function() task) {
    _tail = _tail.then((_) => task()).catchError((Object _) {});
  }
}

/// The queue of the reconciler.
@Riverpod(keepAlive: true)
NotificationQueue quickNotificationQueue(Ref ref) => NotificationQueue();

/// Keeps the notification in line with the switch (Story 12.6): shown again
/// when the app opens or the language changes while it is on and the system
/// allows it; removed, and the switch turned off, when nobody is signed in,
/// there is no household, or the role is Viewer. It waits while the role is
/// not known.
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
void quickNotificationReconciler(Ref ref) {
  final notification = ref.watch(quickNotificationProvider);
  if (!notification.isSupported) return;
  final queue = ref.watch(quickNotificationQueueProvider);
  final auth = ref.watch(authStateProvider);
  if (!auth.hasValue && !auth.hasError) return;
  final signedIn = auth.value != null;
  final available = ref.watch(quickNotificationAvailableProvider);
  if (signedIn && available == null) return;
  if (!signedIn || available != true) {
    queue.add(notification.cancel);
    return;
  }
  final data = quickNotificationDataFor(ref.watch(appLanguageProvider));
  queue.add(() async {
    if (!await notification.isEnabled()) return;
    if (!await notification.isAllowedBySystem()) return;
    await notification.show(data);
  });
}

/// What the switch in Settings shows.
class QuickNotificationUiState {
  /// Creates the state.
  const new({this.enabled = false, this.denied = false});

  /// Whether the notification is on and the system allows it.
  final bool enabled;

  /// Whether the system blocks notifications (or the "Ghi nhanh" channel):
  /// the switch is off, and a line says how to allow them.
  final bool denied;
}

/// Turns the quick-record notification on or off, from S34 (Story 12.6).
///
/// Turning it on asks for the notification permission once, through the
/// reminder's flow (Story 12.2); a refusal, or a blocked channel, leaves it
/// off, sets [QuickNotificationUiState.denied] and never asks again by
/// itself. A switch that was on while the system has since blocked the
/// notification shows off with the reason.
@riverpod
class QuickNotificationController extends _$QuickNotificationController {
  @override
  QuickNotificationUiState build() {
    unawaited(_load());
    return const QuickNotificationUiState();
  }

  Future<void> _load() async {
    final notification = ref.read(quickNotificationProvider);
    if (!notification.isSupported) return;
    final enabled = await notification.isEnabled();
    if (!enabled) return;
    final allowed = await notification.isAllowedBySystem();
    if (!ref.mounted) return;
    state = allowed
        ? const QuickNotificationUiState(enabled: true)
        : const QuickNotificationUiState(denied: true);
  }

  /// Turns the notification on or off.
  Future<void> setEnabled({required bool enabled}) async {
    final notification = ref.read(quickNotificationProvider);
    if (!notification.isSupported) return;
    if (!enabled) {
      state = const QuickNotificationUiState();
      await notification.cancel();
      return;
    }
    final scheduler = ref.read(reminderSchedulerProvider);
    final granted =
        await scheduler.isPermissionGranted() ||
        await scheduler.requestPermission();
    final allowed = granted && await notification.isAllowedBySystem();
    if (!ref.mounted) return;
    if (!allowed) {
      state = const QuickNotificationUiState(denied: true);
      return;
    }
    state = const QuickNotificationUiState(enabled: true);
    await notification.show(
      quickNotificationDataFor(ref.read(appLanguageProvider)),
    );
  }

  /// Opens the notification settings of the app in the system settings.
  Future<void> openSystemSettings() =>
      ref.read(quickNotificationProvider).openSystemSettings();
}
