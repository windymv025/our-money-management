import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/plan/plan_labels.dart';
import 'package:our_money/presentation/plan/plan_providers.dart';
import 'package:our_money/presentation/settings/settings_row.dart';

/// Key of the read-only "Gói" row of S23.
const ValueKey<String> householdPlanRowKey = ValueKey(
  'household-settings-plan',
);

/// The "Gói" row of S23 (Story 18.1): a read-only line with the plan of the
/// open household, its source and its expiry, for every member. Nothing
/// while `plan_source_enabled` is off.
class HouseholdPlanRow extends ConsumerWidget {
  /// Creates the row.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(planSourceEnabledProvider)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final plan =
        ref.watch(householdEffectivePlanProvider).value ?? EffectivePlan.free;
    return SettingsGroup(
      rows: [
        SettingsRow(
          key: householdPlanRowKey,
          icon: Symbols.workspace_premium_rounded,
          label: l10n.planRowLabel,
          value: planTierLabel(l10n, plan.tier),
          valueKey: const ValueKey('household-settings-plan-value'),
          helper: planDetailsLabel(l10n, locale, plan),
        ),
      ],
    );
  }
}
