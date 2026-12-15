import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';

/// Whether turning the module on must first show the health-data consent
/// screen: the owner has not consented yet (no `consent_id` on
/// `settings/nutrition`). Turning off keeps the `consent_id`, so turning on
/// again does not ask again.
bool needsNutritionConsent(NutritionSettings? settings) =>
    settings?.consentId == null;

/// Turns Ăn uống on for the household of [scope] (FR-72, CR-12).
///
/// Records the `nutrition` consent unless [settings] already holds one, then
/// writes `settings/nutrition` `{enabled: true, consent_id}`. Needs the
/// network only when a consent is recorded. A consent that was recorded
/// stays when the settings write fails; the next try records another one.
Future<Result<void, Failure>> enableNutrition(
  NutritionBackend backend,
  NutritionScope scope, {
  required NutritionSettings? settings,
  required int policyVersion,
  required String locale,
}) async {
  var consentId = settings?.consentId;
  if (consentId == null) {
    final recorded = await backend.recordConsent(
      scope,
      policyVersion: policyVersion,
      locale: locale,
    );
    switch (recorded) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        consentId = value;
    }
  }
  return await backend.setEnabled(scope, enabled: true, consentId: consentId);
}

/// Hides Ăn uống for the household of [scope]: only `enabled` changes, no
/// data and no consent is deleted.
Future<Result<void, Failure>> disableNutrition(
  NutritionBackend backend,
  NutritionScope scope,
) => backend.setEnabled(scope, enabled: false);

/// Lets the AI tools read the meals and propose a meal plan, or stops them
/// (FR-79, AD-36): only `ai_enabled` changes. It works only while Ăn uống is
/// on and AI connections are on for the household (the server checks both).
Future<Result<void, Failure>> setNutritionAi(
  NutritionBackend backend,
  NutritionScope scope, {
  required bool enabled,
}) => backend.setAiEnabled(scope, enabled: enabled);
