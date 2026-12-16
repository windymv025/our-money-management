import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_choice.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/plan/plan_labels.dart';
import 'package:our_money/presentation/plan/plan_providers.dart';
import 'package:our_money/presentation/plan/redeem_code_sheet.dart';
import 'package:our_money/presentation/record/record_pickers.dart'
    show PickerSheetFrame, pickerSheetConstraintsOf;
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Key of the row with the plan of the open household.
const ValueKey<String> planCurrentKey = ValueKey('plan-current');

/// Key of the text shown when the user has no gift or code.
const ValueKey<String> planEmptyKey = ValueKey('plan-empty');

/// Key of the "Nhập mã ưu đãi" row.
const ValueKey<String> planRedeemRowKey = ValueKey('plan-redeem-row');

/// Whether the redeem-code row is hidden: on iOS the app must not offer a way
/// to get paid content outside In-App Purchase (App Store 3.1.1).
bool get hidesRedeemCodeRow =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Key of the row of entitlement [id].
ValueKey<String> planEntitlementKey(String id) => ValueKey('plan-source-$id');

/// Key of the "Áp cho Hộ" button of entitlement [id].
ValueKey<String> planApplyKey(String id) => ValueKey('plan-apply-$id');

/// Key of the choice of household [id] in the apply sheet.
ValueKey<String> planApplyChoiceKey(String id) =>
    ValueKey('plan-apply-choice-$id');

/// S55, "Gói" (Settings > Gói, Story 18.1, FR-33, FR-34): the plan of the
/// open household with its source and expiry, then "Quà tặng và mã của bạn":
/// the user's own gifts, codes and purchases, each with its state, and
/// "Áp cho Hộ" to move one to another household. Applying needs a
/// connection (the button says "Cần mạng" offline). A revoked source says
/// so, with a hint to contact support.
class PlanScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: AppDestination.settings,
    title: AppLocalizations.of(context).planScreenTitle,
    body: (context, padding) => _PlanBody(padding: padding),
  );
}

class _PlanBody extends ConsumerWidget {
  const new({required this.padding});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final plan =
        ref.watch(householdEffectivePlanProvider).value ?? EffectivePlan.free;
    final entitlements = ref.watch(ownEntitlementsProvider);
    return SingleChildScrollView(
      padding: padding.add(
        const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
      ),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsGroup(
                rows: [
                  SettingsRow(
                    key: planCurrentKey,
                    icon: Symbols.workspace_premium_rounded,
                    label: l10n.planCurrentLabel,
                    value: planTierLabel(l10n, plan.tier),
                    helper: planDetailsLabel(l10n, locale, plan),
                  ),
                ],
              ),
              SettingsGroup(
                title: l10n.planOwnedHeading,
                rows: switch (entitlements) {
                  AsyncData(:final value) when value.isEmpty => [
                    _EmptyRow(text: l10n.planOwnedEmpty),
                  ],
                  AsyncData(:final value) => [
                    for (final entitlement in value)
                      _EntitlementRow(entitlement: entitlement),
                  ],
                  AsyncError() => [_EmptyRow(text: l10n.planOwnedError)],
                  _ => const [
                    Padding(
                      padding: EdgeInsets.all(AppSpacing.spaceMd),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                },
              ),
              if (!hidesRedeemCodeRow)
                SettingsGroup(
                  rows: [
                    SettingsRow(
                      key: planRedeemRowKey,
                      icon: Symbols.confirmation_number_rounded,
                      label: l10n.planRedeemRow,
                      onTap: () => unawaited(showRedeemCodeSheet(context)),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.spaceMd),
    child: Text(
      text,
      key: planEmptyKey,
      style: AppTypography.bodyMd.copyWith(
        color: context.appColors.onSurfaceVariant,
      ),
    ),
  );
}

/// The state of an entitlement in the list.
enum _State { revoked, expired, unapplied, appliedHere, appliedElsewhere }

class _EntitlementRow extends ConsumerStatefulWidget {
  const new({required this.entitlement});

  final PlanEntitlement entitlement;

  @override
  ConsumerState<_EntitlementRow> createState() => _EntitlementRowState();
}

class _EntitlementRowState extends ConsumerState<_EntitlementRow> {
  bool _applying = false;

  Future<void> _apply(List<HouseholdChoice> choices) async {
    final entitlement = widget.entitlement;
    final chosen = await showAppModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: pickerSheetConstraintsOf(context),
      builder: (_) => _ApplySheet(
        choices: choices,
        selected: entitlement.appliedHouseholdId,
      ),
    );
    if (chosen == null ||
        chosen == entitlement.appliedHouseholdId ||
        !mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _applying = true);
    final result = await ref
        .read(planEntitlementsRepositoryProvider)
        .apply(entitlementId: entitlement.id, householdId: chosen);
    if (mounted) setState(() => _applying = false);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(switch (result) {
            Ok() => l10n.planAppliedMessage,
            Err(:final error) => failureMessage(l10n, error),
          }),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final entitlement = widget.entitlement;
    final now = ref.watch(appClockProvider)();
    final currentId = ref.watch(
      currentHouseholdIdProvider.select((id) => id.value),
    );
    final choices = ref.watch(householdChoicesProvider).value ?? const [];
    final offline =
        ref.watch(isOnlineProvider.select((online) => online.value)) == false;
    final applied = entitlement.appliedHouseholdId;
    final state = entitlement.isRevoked
        ? _State.revoked
        : entitlement.isExpiredAt(now)
        ? _State.expired
        : applied == null
        ? _State.unapplied
        : applied == currentId
        ? _State.appliedHere
        : _State.appliedElsewhere;
    String? appliedName;
    for (final choice in choices) {
      if (choice.id == applied) appliedName = choice.name;
    }
    final status = switch (state) {
      _State.revoked => l10n.planStatusRevoked,
      _State.expired => l10n.planStatusExpired,
      _State.unapplied => l10n.planStatusUnapplied,
      _State.appliedHere => l10n.planStatusAppliedHere,
      _State.appliedElsewhere =>
        appliedName == null
            ? l10n.planStatusAppliedOther
            : l10n.planStatusAppliedTo(appliedName),
    };
    final expiry = planExpiryLabel(l10n, locale, entitlement.expiresAt);
    final eligible = [
      for (final choice in choices)
        if (choice.role != HouseholdRole.viewer) choice,
    ];
    final canApply = state != _State.revoked && state != _State.expired;
    // The button sits outside the row: a read-only row merges its semantics
    // into one item, which would hide the button from a screen reader.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsRow(
          key: planEntitlementKey(entitlement.id),
          icon: Symbols.redeem_rounded,
          label:
              '${planTierLabel(l10n, entitlement.tier)} · '
              '${planSourceLabel(l10n, entitlement.kind)}',
          value: status,
          helper: state == _State.revoked
              ? '$expiry\n${l10n.planRevokedHint}'
              : expiry,
        ),
        if (canApply)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.spaceMd + settingsRowIconSize,
              end: AppSpacing.spaceMd,
              bottom: AppSpacing.spaceSm,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TonalButton(
                key: planApplyKey(entitlement.id),
                onPressed: offline || _applying || eligible.isEmpty
                    ? null
                    : () => unawaited(_apply(eligible)),
                child: Text(
                  offline ? l10n.planApplyOffline : l10n.planApplyButton,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The sheet of households to apply a source to: one row per household
/// where the user is the owner or an editor, the one it applies to checked.
class _ApplySheet extends StatelessWidget {
  const new({required this.choices, required this.selected});

  final List<HouseholdChoice> choices;
  final String? selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PickerSheetFrame(
      title: l10n.planApplySheetTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final choice in choices)
            SettingsChoiceRow(
              key: planApplyChoiceKey(choice.id),
              label: choice.name,
              selected: choice.id == selected,
              onSelected: () => Navigator.of(context).pop(choice.id),
            ),
        ],
      ),
    );
  }
}
