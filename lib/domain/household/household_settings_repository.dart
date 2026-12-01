import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

/// Writes the household settings the owner changes in "Cài đặt Hộ" (S23).
/// The values are read back through `CurrentHousehold`.
abstract interface class HouseholdSettingsRepository {
  /// Turns subcategories ("Danh mục con", FR-12) on or off for household
  /// [householdId]. The new value shows at once through the household
  /// stream (offline too); the future completes when the server has it.
  /// A refused write gives [SyncRejectedFailure]. Never throws.
  Future<Result<void, Failure>> setSubcategoriesEnabled(
    String householdId, {
    required bool enabled,
  });
}
