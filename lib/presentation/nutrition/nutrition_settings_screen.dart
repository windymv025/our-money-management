import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/enable_nutrition.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/nutrition/nutrition_actions.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/settings/ai_connections_providers.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the owner's switch "Bật Ăn uống cho Hộ".
const ValueKey<String> mealsSwitchKey = ValueKey('meals-switch');

/// Key of the owner's switch "Cho AI đọc và đề xuất thực đơn".
const ValueKey<String> mealsAiSwitchKey = ValueKey('meals-ai-switch');

/// Key of the row that opens S41 while AI connections are off.
const ValueKey<String> mealsAiConnectionsLinkKey = ValueKey(
  'meals-ai-connections-link',
);

/// Key of the line shown while the module is off.
const ValueKey<String> mealsOffMessageKey = ValueKey('meals-off-message');

/// S70, "Cài đặt Ăn uống" (UX-DR510): the owner's switch for the household.
/// Everyone else reads it only.
class NutritionSettingsScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: AppDestination.meals,
    title: AppLocalizations.of(context).mealsSettingsTitle,
    body: (context, padding) => NutritionSettingsBody(padding: padding),
  );
}

/// The content of S70, keeping [padding] clear of the bars.
class NutritionSettingsBody extends ConsumerWidget {
  /// Creates the content.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isOwner = ref.watch(isHouseholdOwnerProvider);
    final enabled = ref.watch(nutritionEnabledProvider);
    // Watched, so the terms version is read before the first tap.
    ref.watch(consentStateProvider);
    final helper = isOwner
        ? l10n.mealsEnableHelper
        : '${l10n.mealsEnableHelper}\n${l10n.mealsOwnerOnly}';
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
        child: ListView(
          padding: padding,
          children: [
            SettingsGroup(
              rows: [
                SettingsRow(
                  key: mealsSwitchKey,
                  label: l10n.mealsEnableLabel,
                  helper: helper,
                  value: isOwner
                      ? null
                      : (enabled ? l10n.settingOn : l10n.settingOff),
                  switchValue: isOwner ? enabled : null,
                  onSwitchChanged: isOwner
                      ? (value) => unawaited(_toggle(context, ref, value))
                      : null,
                ),
              ],
            ),
            if (enabled) ...[
              const SizedBox(height: GroupedListTokens.groupGap),
              NutritionAiGroup(isOwner: isOwner),
              const SizedBox(height: GroupedListTokens.groupGap),
              const DeletedProfilesSection(),
            ],
            if (!enabled && !isOwner)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceMd),
                child: Text(
                  l10n.mealsOffMessage,
                  key: mealsOffMessageKey,
                  style: AppTypography.bodyMd.copyWith(
                    color: context.appColors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool value) async {
    if (!value) {
      await disableMeals(context, ref);
      return;
    }
    // Until the settings are read, a kept consent cannot be told from none:
    // asking again would record a second consent.
    final settings = ref.read(nutritionSettingsProvider);
    if (!settings.hasValue) return;
    // The first time the consent screen comes first (FR-72, CR-12).
    if (needsNutritionConsent(settings.value)) {
      await context.push<void>(AppRoutes.mealsConsent);
      return;
    }
    await enableMeals(context, ref);
  }
}

/// The owner's switch "Cho AI đọc và đề xuất thực đơn" (FR-79, UX-DR525).
/// It is off and links to S41 while "Cho phép kết nối AI trong Hộ" (FR-58) is
/// off; everyone else reads it only.
class NutritionAiGroup extends ConsumerWidget {
  /// Creates the group.
  const new({super.key, required this.isOwner});

  /// Whether the signed-in member owns the household.
  final bool isOwner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final aiOn = ref.watch(nutritionAiEnabledProvider);
    final householdId = ref.watch(
      nutritionScopeProvider.select((scope) => scope?.householdId),
    );
    final connectionsOn =
        householdId != null &&
        (ref.watch(aiConnectionsEnabledProvider(householdId)).value ?? false);
    final needsConnections = isOwner && !connectionsOn;
    return SettingsGroup(
      rows: [
        SettingsRow(
          key: mealsAiSwitchKey,
          label: l10n.mealsAiLabel,
          helper: isOwner
              ? l10n.mealsAiHelper
              : '${l10n.mealsAiHelper}\n${l10n.mealsOwnerOnly}',
          value: isOwner
              ? null
              : (aiOn && connectionsOn ? l10n.settingOn : l10n.settingOff),
          switchValue: isOwner ? aiOn && connectionsOn : null,
          onSwitchChanged: isOwner && connectionsOn
              ? (value) => unawaited(_toggle(context, ref, value))
              : null,
        ),
        if (needsConnections)
          SettingsRow(
            key: mealsAiConnectionsLinkKey,
            label: l10n.mealsAiConnectionsOff,
            link: true,
            onTap: () => unawaited(context.push(AppRoutes.aiConnections)),
          ),
      ],
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool value) async {
    final backend = ref.read(nutritionBackendProvider);
    final scope = ref.read(nutritionScopeProvider);
    if (backend == null || scope == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    final result = await setNutritionAi(backend, scope, enabled: value);
    if (result case Err(:final error)) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    }
  }
}

/// Key of the restore button of the deleted profile [id].
ValueKey<String> mealsRestoreKey(String id) => ValueKey('meals-restore-$id');

/// Key of the list of deleted profiles.
const ValueKey<String> mealsDeletedProfilesKey = ValueKey(
  'meals-deleted-profiles',
);

/// The deleted profiles that can still be restored (30 days), each with the
/// days left and "Khôi phục" for a member who may edit. Shown only while at
/// least one exists.
class DeletedProfilesSection extends ConsumerWidget {
  /// Creates the section.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deleted = ref.watch(restorableProfilesProvider);
    if (deleted.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final canEdit = ref.watch(canEditMealsProvider);
    return GroupedListSection(
      key: mealsDeletedProfilesKey,
      title: l10n.mealsDeletedProfilesTitle,
      rows: [
        for (final entry in deleted)
          _DeletedProfileRow(
            key: ValueKey(entry.profile.id),
            id: entry.profile.id,
            name: entry.profile.displayName,
            daysLeft: entry.daysLeft,
            canRestore: canEdit,
          ),
      ],
    );
  }
}

class _DeletedProfileRow extends ConsumerWidget {
  const new({
    super.key,
    required this.id,
    required this.name,
    required this.daysLeft,
    required this.canRestore,
  });

  final String id;
  final String name;
  final int daysLeft;
  final bool canRestore;

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final profile = ref.read(nutritionProfileProvider(id));
    final useCases = ref.read(nutritionProfileUseCasesProvider);
    if (profile == null || useCases == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    final result = await useCases.restore(
      profile,
      existing:
          readyNutrition(ref.read(nutritionStateProvider))?.profiles.values ??
          const [],
    );
    final message = switch (result) {
      Ok() => l10n.mealsProfileRestored,
      Err(:final error) => failureMessage(l10n, error),
    };
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final stack =
        MediaQuery.textScalerOf(context).scale(1) >=
        GroupedListTokens.dangerActionStackAtScale;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          style: AppTypography.labelLg.copyWith(color: colors.onSurface),
        ),
        Text(
          l10n.mealsDeletedProfileDaysLeft(daysLeft),
          style: AppTypography.bodySm.copyWith(color: colors.onSurfaceMuted),
        ),
      ],
    );
    final button = canRestore
        ? TonalButton(
            key: mealsRestoreKey(id),
            onPressed: () => unawaited(_restore(context, ref)),
            child: Text(l10n.mealsProfileRestore),
          )
        : null;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: stack || button == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                text,
                if (button != null) ...[
                  const SizedBox(height: AppSpacing.spaceSmMd),
                  button,
                ],
              ],
            )
          : Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: AppSpacing.spaceSmMd),
                button,
              ],
            ),
    );
  }
}
