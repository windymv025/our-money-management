import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/quick_notification/quick_notification_controller.dart';
import 'package:our_money/presentation/settings/settings_row.dart';

/// "Ghi nhanh" (Story 12.6): the switch "Thông báo ghi nhanh"
/// (`settings-quick-notification`). It shows only on Android and only to the
/// owner and a Recorder. When the system blocks notifications (or the "Ghi
/// nhanh" channel) the switch is off, a line says how to allow them, and
/// "Mở cài đặt hệ thống" (`settings-quick-notification-open-settings`) opens
/// the system settings; the app never asks again by itself.
class QuickNotificationSection extends ConsumerWidget {
  /// Creates the section.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(quickNotificationAvailableProvider) != true) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(quickNotificationControllerProvider);
    final controller = ref.read(quickNotificationControllerProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroupHeading(l10n.quickNotificationHeading),
        SettingsRow(
          key: const ValueKey('settings-quick-notification'),
          label: l10n.quickNotificationRowLabel,
          helper: state.denied
              ? l10n.quickNotificationDeniedHelper
              : l10n.quickNotificationRowHelper,
          icon: Symbols.bolt_rounded,
          switchValue: state.enabled,
          onSwitchChanged: (value) =>
              unawaited(controller.setEnabled(enabled: value)),
        ),
        if (state.denied)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: TextButton(
                key: const ValueKey(
                  'settings-quick-notification-open-settings',
                ),
                onPressed: () => unawaited(controller.openSystemSettings()),
                child: Text(l10n.quickNotificationOpenSettings),
              ),
            ),
          ),
      ],
    );
  }
}
