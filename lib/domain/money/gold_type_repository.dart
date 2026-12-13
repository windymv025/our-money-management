import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_type.dart';

// Reading and saving gold types (Story 16.1, AD-31).
//
// Household gold types (`currencies/{code}`) are written here, by the owner.
// A private gold type is written only through `LedgerWriter`
// (`PrivateGoldTypeChange`) and read here, from the member's own zone.

/// Reads the gold types, and saves the Household ones.
abstract interface class GoldTypeRepository {
  /// The Household gold types of [householdId] on every change; empty when
  /// there are none. The device cache gives the first answer, offline too.
  Stream<List<GoldType>> watchHouseholdTypes(String householdId);

  /// The private gold types of the member [membershipId] on every change;
  /// only that member can read them.
  Stream<List<GoldType>> watchPrivateTypes(
    String householdId,
    String membershipId,
  );

  /// Creates the Household gold type [type] ([SharedGoldType] visibility).
  /// Only the owner may; a refused write gives [SyncRejectedFailure], a
  /// type that is not valid [InvalidDataFailure]. Works offline: the write
  /// waits in the queue. Never throws.
  Future<Result<void, Failure>> createHouseholdType(
    String householdId,
    GoldType type,
  );

  /// Changes the label, price key, price and source of the Household gold
  /// type [type]; the code, unit and kind never change. Same failures as
  /// [createHouseholdType].
  Future<Result<void, Failure>> updateHouseholdType(
    String householdId,
    GoldType type,
  );

  /// Applies market prices ([AppliedRate] by gold code) to the Household
  /// gold types of [householdId], all or none: each gets the new
  /// `fx_to_main`, `rate_source: market` and `rate_source_at` (Story 16.4).
  /// Only the owner may. A code that is not a gold code or a rate that
  /// [normalizeRateInput] does not give back unchanged gives
  /// [InvalidDataFailure] and writes nothing. Works offline. Never throws.
  Future<Result<void, Failure>> applyMarketPrices(
    String householdId,
    Map<String, AppliedRate> prices,
  );
}

/// A [GoldTypeRepository] with no gold types that saves nothing: what the
/// app uses until Firestore is wired in, and what tests get by default.
final class UnavailableGoldTypes implements GoldTypeRepository {
  /// Creates the repository.
  const new();

  @override
  Stream<List<GoldType>> watchHouseholdTypes(String householdId) =>
      Stream.value(const []);

  @override
  Stream<List<GoldType>> watchPrivateTypes(
    String householdId,
    String membershipId,
  ) => Stream.value(const []);

  @override
  Future<Result<void, Failure>> createHouseholdType(
    String householdId,
    GoldType type,
  ) async => const Err(SyncRejectedFailure());

  @override
  Future<Result<void, Failure>> updateHouseholdType(
    String householdId,
    GoldType type,
  ) async => const Err(SyncRejectedFailure());

  @override
  Future<Result<void, Failure>> applyMarketPrices(
    String householdId,
    Map<String, AppliedRate> prices,
  ) async => const Err(SyncRejectedFailure());
}
