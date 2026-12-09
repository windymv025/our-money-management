import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/services/reminder_scheduler.dart';

/// "Thông báo" (Story 12.9, FR-61): the group with the switch "Thông báo từ
/// OurMoney" (`settings-announcements`), for every role. It shows on Android
/// and on the web, never where there is no push (tests). It turns the push
/// notifications on this device on or off; the banner on Home shows either
/// way.
///
/// The notification permission is never asked for at start: while it is
/// missing the switch is off with the line "Cần cho phép thông báo để nhận tin
/// từ OurMoney", and a tap explains first, then asks. A refusal leaves it off
/// and says how to allow it in the system settings. In Safari on an iPhone
/// that has not added the app to the Home Screen, or in a browser without Web
/// Push, the switch is off and a line says why: only the banner works.
class AnnouncementSection extends ConsumerWidget {
  /// Creates the section.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(reminderSchedulerProvider).mode;
    if (mode == ReminderMode.none) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final blocked =
        mode == ReminderMode.needsHomeScreen ||
        mode == ReminderMode.unsupportedBrowser;
    final enabled = ref.watch(announcementsEnabledProvider).value ?? true;
    final granted = ref.watch(announcementPermissionProvider).value ?? true;
    final denied = ref.watch(
      announcementControllerProvider.select((s) => s.permissionDenied),
    );
    final on = enabled && granted && !denied && !blocked;
    final web = mode != ReminderMode.local;
    final helper = switch (mode) {
      ReminderMode.needsHomeScreen => l10n.announcementNeedsHomeScreenHelper,
      ReminderMode.unsupportedBrowser =>
        l10n.announcementUnsupportedBrowserHelper,
      _ when denied =>
        web ? l10n.announcementDeniedWebHelper : l10n.announcementDeniedHelper,
      _ when !granted => l10n.announcementPermissionNeeded,
      _ => l10n.announcementRowHelper,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroupHeading(l10n.announcementHeading),
        SettingsRow(
          key: const ValueKey('settings-announcements'),
          label: l10n.announcementRowLabel,
          helper: helper,
          icon: Symbols.campaign_rounded,
          switchValue: on,
          onSwitchChanged: blocked
              ? null
              : (value) => unawaited(
                  _setEnabled(context, ref, value, needsPermission: !granted),
                ),
        ),
      ],
    );
  }

  Future<void> _setEnabled(
    BuildContext context,
    WidgetRef ref,
    bool value, {
    required bool needsPermission,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    if (value && needsPermission) {
      // Explain first; the system dialog comes only after "Tiếp tục".
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          key: const ValueKey('settings-announcements-explain'),
          content: Text(l10n.announcementPermissionExplain),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.announcementPermissionLater),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.announcementPermissionContinue),
            ),
          ],
        ),
      );
      if (proceed != true || !context.mounted) return;
    }
    final saved = await ref
        .read(announcementControllerProvider.notifier)
        .setEnabled(enabled: value);
    if (!saved) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.reminderSaveFailed)));
    }
  }
}
