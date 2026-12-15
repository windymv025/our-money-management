import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/services/quick_record_surface.dart';

/// "Thêm ô vào Cài đặt nhanh" (Story 12.7, `settings-quick-tile`): a row in
/// "Ghi nhanh" that asks the system to add the "Ghi Chi" tile to the Quick
/// Settings panel. Android 13 and higher shows the system dialog; an older
/// Android gets a dialog that says how to add the tile by hand. An error or a
/// refusal shows nothing more. It shows only on Android and only to the owner
/// and a Recorder.
class QuickTileSection extends ConsumerWidget {
  /// Creates the section.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surface = ref.watch(quickRecordSurfaceProvider);
    if (!surface.isSupported) return const SizedBox.shrink();
    final household = ref.watch(currentHouseholdProvider).value;
    if (household == null ||
        !household.can(HouseholdPermission.recordTransactions)) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    return SettingsGroup(
      rows: [
        SettingsRow(
          key: const ValueKey('settings-quick-tile'),
          label: l10n.quickTileRowLabel,
          helper: l10n.quickTileRowHelper,
          icon: Symbols.dashboard_customize_rounded,
          onTap: () => unawaited(_add(context, surface)),
        ),
      ],
    );
  }

  Future<void> _add(BuildContext context, QuickRecordSurface surface) async {
    final outcome = await surface.requestAddTile();
    if (outcome != QuickTileAddOutcome.needsManual || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('settings-quick-tile-manual'),
        title: Text(l10n.quickTileManualTitle),
        content: Text(l10n.quickTileManualBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.quickTileManualClose),
          ),
        ],
      ),
    );
  }
}
