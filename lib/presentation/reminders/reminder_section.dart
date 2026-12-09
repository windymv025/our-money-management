import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/reminders/reminder_controller.dart';
import 'package:our_money/presentation/settings/settings_row.dart';

/// "Nhắc ghi sổ" (Story 12.2, FR-24): the switch "Nhắc ghi sổ hằng ngày"
/// (`settings-reminder`) and, while it is on, "Giờ nhắc"
/// (`settings-reminder-time`). It shows only on a platform with local
/// reminders (Android) and only to the owner and a Recorder, a locked one
/// too. When the system refused the notification permission the switch cannot
/// be turned on and a line says how to allow it. The reminder belongs to
/// this device only.
class ReminderSection extends ConsumerWidget {
  /// Creates the section.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(reminderAvailableProvider) != true) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final settings =
        ref.watch(reminderSettingsProvider).value ?? ReminderSettings.off;
    final denied = ref.watch(
      reminderControllerProvider.select((s) => s.permissionDenied),
    );
    final on = settings.enabled && !denied;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroupHeading(l10n.reminderHeading),
        SettingsRow(
          key: const ValueKey('settings-reminder'),
          label: l10n.reminderRowLabel,
          helper: denied ? l10n.reminderDeniedHelper : l10n.reminderRowHelper,
          icon: Symbols.notifications_rounded,
          switchValue: on,
          onSwitchChanged: denied && !settings.enabled
              ? null
              : (value) => unawaited(_setEnabled(context, ref, value)),
        ),
        if (on)
          SettingsRow(
            key: const ValueKey('settings-reminder-time'),
            label: l10n.reminderTimeLabel,
            value: MaterialLocalizations.of(context).formatTimeOfDay(
              TimeOfDay(hour: settings.time.hour, minute: settings.time.minute),
              alwaysUse24HourFormat: true,
            ),
            onTap: () => unawaited(_pickTime(context, ref, settings.time)),
          ),
      ],
    );
  }

  Future<void> _setEnabled(
    BuildContext context,
    WidgetRef ref,
    bool value,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final saved = await ref
        .read(reminderControllerProvider.notifier)
        .setEnabled(enabled: value);
    if (!saved) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.reminderSaveFailed)));
    }
  }

  Future<void> _pickTime(
    BuildContext context,
    WidgetRef ref,
    ReminderTime current,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (picked == null || !context.mounted) return;
    final saved = await ref
        .read(reminderControllerProvider.notifier)
        .setTime(ReminderTime(hour: picked.hour, minute: picked.minute));
    if (!saved) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.reminderSaveFailed)));
    }
  }
}
