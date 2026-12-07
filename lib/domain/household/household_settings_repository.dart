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

  /// Sets the day of the month each period starts on (FR-23) for household
  /// [householdId] to [day], 1 to 28. Every period, the current one too,
  /// is worked out again from it; no transaction is written. The new value
  /// shows at once through the household stream (offline too); the future
  /// completes when the server has it. A [day] outside 1 to 28 gives
  /// [InvalidDataFailure] and writes nothing; a refused write gives
  /// [SyncRejectedFailure]. Never throws.
  Future<Result<void, Failure>> setPeriodStartDay(
    String householdId, {
    required int day,
  });

  /// Sets the first day of the week (FR-23) for household [householdId] to
  /// [day], `DateTime.monday` (1) to `DateTime.sunday` (7), like
  /// [setPeriodStartDay]. A [day] outside 1 to 7 gives [InvalidDataFailure]
  /// and writes nothing; a refused write gives [SyncRejectedFailure].
  /// Never throws.
  Future<Result<void, Failure>> setWeekStartDay(
    String householdId, {
    required int day,
  });

  /// Turns "Chuyển số dư sang Kỳ sau" (FR-54) on or off for household
  /// [householdId]. Only the book's views are worked out again from it; no
  /// transaction is written. Shows at once, like [setSubcategoriesEnabled];
  /// a refused write gives [SyncRejectedFailure]. Never throws.
  Future<Result<void, Failure>> setCarryOverEnabled(
    String householdId, {
    required bool enabled,
  });
}
