import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/enable_nutrition.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';

/// Turns Ăn uống on for the open household, recording the consent first when
/// none is kept ([enableNutrition]). Shows the failure in a snackbar and
/// gives `false` when it did not work; `true` once the settings are written.
Future<bool> enableMeals(BuildContext context, WidgetRef ref) async {
  final backend = ref.read(nutritionBackendProvider);
  final scope = ref.read(nutritionScopeProvider);
  final consent = ref.read(consentStateProvider).value;
  final settings = ref.read(nutritionSettingsProvider);
  if (backend == null ||
      scope == null ||
      consent == null ||
      !settings.hasValue) {
    return false;
  }
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);
  final result = await enableNutrition(
    backend,
    scope,
    settings: settings.value,
    policyVersion: consent.policy.version,
    locale: Localizations.localeOf(context).languageCode,
  );
  return _report(messenger, l10n, result);
}

/// Hides Ăn uống for the open household ([disableNutrition]); `false` after a
/// failure, which is shown in a snackbar.
Future<bool> disableMeals(BuildContext context, WidgetRef ref) async {
  final backend = ref.read(nutritionBackendProvider);
  final scope = ref.read(nutritionScopeProvider);
  if (backend == null || scope == null) return false;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);
  return _report(messenger, l10n, await disableNutrition(backend, scope));
}

bool _report(
  ScaffoldMessengerState? messenger,
  AppLocalizations l10n,
  Result<void, Failure> result,
) {
  if (result case Err(:final error)) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    return false;
  }
  return true;
}
