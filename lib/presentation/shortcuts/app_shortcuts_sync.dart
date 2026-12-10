import 'package:flutter/widgets.dart' show Locale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/quick_notification/quick_notification_controller.dart';
import 'package:our_money/services/app_shortcuts.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_shortcuts_sync.g.dart';

/// The three shortcuts of the app icon in [language] (Story 12.8): "Ghi Chi",
/// "Ghi Thu" and "Chuyển khoản", from the ARB files, with no amount, note, or
/// account, category, fund or household name.
List<AppShortcut> appShortcutsFor(AppLanguage language) {
  final l10n = lookupAppLocalizations(Locale(language.code));
  return [
    AppShortcut(
      type: shortcutRecordLocation('expense'),
      title: l10n.widgetExpenseLabel,
      icon: 'ic_shortcut_expense',
    ),
    AppShortcut(
      type: shortcutRecordLocation('income'),
      title: l10n.widgetIncomeLabel,
      icon: 'ic_shortcut_income',
    ),
    AppShortcut(
      type: shortcutRecordLocation('transfer'),
      title: l10n.widgetTransferText,
      icon: 'ic_shortcut_transfer',
    ),
  ];
}

/// The queue of the sync.
@Riverpod(keepAlive: true)
NotificationQueue appShortcutsQueue(Ref ref) => NotificationQueue();

/// Keeps the shortcuts of the app icon in line with the app (Story 12.8):
/// set while the user is signed in with a household and may record, and set
/// again when the language changes; removed on sign-out, on leaving the
/// household or deleting the account, and for a Viewer or a locked Recorder.
/// It waits while the role is not known. A shortcut already pinned to the
/// home screen cannot be removed; the gate of AD-28 answers its tap.
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
void appShortcutsSync(Ref ref) {
  final shortcuts = ref.watch(appShortcutsProvider);
  if (!shortcuts.isSupported) return;
  final queue = ref.watch(appShortcutsQueueProvider);
  final auth = ref.watch(authStateProvider);
  if (!auth.hasValue && !auth.hasError) return;
  final signedIn = auth.value != null;
  final available = ref.watch(shortcutsAvailableProvider);
  if (signedIn && available == null) return;
  if (!signedIn || available != true) {
    queue.add(shortcuts.clear);
    return;
  }
  final items = appShortcutsFor(ref.watch(appLanguageProvider));
  queue.add(() => shortcuts.set(items));
}

/// Whether the user may have the shortcuts: they may record (the owner or a
/// Recorder). `null` while the household or the role is not known yet.
@Riverpod(keepAlive: true)
bool? shortcutsAvailable(Ref ref) {
  final id = ref.watch(currentHouseholdIdProvider);
  if (id.isLoading || id.hasError) return null;
  if (id.value == null) return false;
  final household = ref.watch(currentHouseholdProvider);
  if (household.isLoading || household.hasError) return null;
  return household.value?.can(HouseholdPermission.recordTransactions) ?? false;
}
