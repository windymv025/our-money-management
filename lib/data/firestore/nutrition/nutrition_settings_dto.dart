import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';

/// The DTO of `settings/nutrition` (AD-35). The owner's writes to it come
/// with the screen that enables the module (Story 21.3); this reads it.
@immutable
final class NutritionSettingsDto {
  /// Creates the DTO.
  const new({required this.settings, this.extra = const {}});

  /// Reads the stored document, or returns [InvalidDataFailure] when a known
  /// field has the wrong type. Only `enabled` may be missing (read as off).
  static Result<NutritionSettingsDto, Failure> fromMap(
    Map<String, Object?> map,
  ) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final settings = NutritionSettings(
      enabled: reader.optionalBoolean(NutritionSettingsFields.enabled) ?? false,
      consentId: reader.optionalString(NutritionSettingsFields.consentId),
      aiEnabled:
          reader.optionalBoolean(NutritionSettingsFields.aiEnabled) ?? false,
      createdBy: reader.optionalString(LedgerFields.createdBy) ?? '',
      editedAt: switch (stamp) {
        Ok(:final value) => value.editedAt,
        Err() => DateTime.utc(1970),
      },
    );
    if (!reader.ok) return const Err(InvalidDataFailure());
    return Ok(
      NutritionSettingsDto(
        settings: settings,
        extra: reader.extra(NutritionSettingsFields.all),
      ),
    );
  }

  /// The settings this document stores.
  final NutritionSettings settings;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;
}
