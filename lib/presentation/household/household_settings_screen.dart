import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The content of S23, for `DestinationPage(body:)`.
Widget householdSettingsBody(BuildContext context, EdgeInsets padding) =>
    HouseholdSettingsBody(padding: padding);

/// S23, the household settings (FR-12). For now one row: "Danh mục con"
/// with its helper. The owner (manage_accounts_and_categories) turns it on
/// or off with a switch; editors and viewers see "Bật" or "Tắt".
///
/// The switch follows the household as read
/// (`CurrentHousehold.subcategoriesEnabled`): the device cache gives the
/// new value at once, offline too, so the screen never waits for the
/// server. A refused write shows its message in a snackbar, and the switch
/// goes back to the value read.
class HouseholdSettingsBody extends ConsumerWidget {
  /// Creates S23's content, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  Future<void> _setSubcategories(
    BuildContext context,
    WidgetRef ref,
    CurrentHousehold household, {
    required bool enabled,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    final result = await ref
        .read(householdSettingsRepositoryProvider)
        .setSubcategoriesEnabled(household.id, enabled: enabled);
    if (result case Err(:final error)) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final household = ref.watch(currentHouseholdProvider);
    if (household.isLoading) {
      return Padding(
        padding: padding,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final current = shownHouseholdOf(household);
    final canManage =
        current?.can(HouseholdPermission.manageAccountsAndCategories) ?? false;
    final enabled = current?.subcategoriesEnabled ?? true;
    final title = Text(
      l10n.householdSettingsSubcategories,
      style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
    );
    final helper = Text(
      l10n.householdSettingsSubcategoriesHelper,
      style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
    );
    final Widget row;
    if (canManage && current != null) {
      row = SwitchListTile(
        key: const ValueKey('household-settings-subcategories'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceSm,
        ),
        title: title,
        subtitle: helper,
        value: enabled,
        onChanged: (value) =>
            unawaited(_setSubcategories(context, ref, current, enabled: value)),
      );
    } else {
      row = MergeSemantics(
        child: Padding(
          key: const ValueKey('household-settings-subcategories'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceSm,
            vertical: AppSpacing.spaceSm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, helper],
                ),
              ),
              const SizedBox(width: AppSpacing.spaceMd),
              Text(
                enabled ? l10n.settingOn : l10n.settingOff,
                key: const ValueKey('household-settings-subcategories-value'),
                style: AppTypography.bodyLg.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return SingleChildScrollView(
      padding: padding.add(
        const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
      ),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
          child: row,
        ),
      ),
    );
  }
}
