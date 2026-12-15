import 'package:freezed_annotation/freezed_annotation.dart';

part 'nutrition_settings.freezed.dart';

/// The household switch of the Ăn uống module, `settings/nutrition` (AD-35).
///
/// No document means the module is off. Turning it off only hides the entry
/// points; it deletes nothing.
@freezed
abstract class NutritionSettings with _$NutritionSettings {
  /// Creates the settings.
  const factory({
    required DateTime editedAt,
    @Default(false) bool enabled,

    /// The proof of the owner's consent; needed when [enabled].
    String? consentId,

    /// Whether the AI tools may read and propose meals (AD-36).
    @Default(false) bool aiEnabled,
    @Default('') String createdBy,
  }) = _NutritionSettings;

  const new _();

  @override
  String toString() => 'NutritionSettings(enabled: $enabled)';
}
