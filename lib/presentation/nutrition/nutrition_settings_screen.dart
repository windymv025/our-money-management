import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/nutrition/enable_nutrition.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/nutrition_actions.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the owner's switch "Bật Ăn uống cho Hộ".
const ValueKey<String> mealsSwitchKey = ValueKey('meals-switch');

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
