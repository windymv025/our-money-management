import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/gold_type_repository.dart';
import 'package:our_money/domain/money/market_rates.dart';

// The use cases that create and edit gold types (Story 16.1, AD-31).

/// Creates and edits gold types: Household ones by the owner through the
/// [GoldTypeRepository], private ones through the [LedgerWriter].
///
/// Who may is decided by the Rules (the owner for Household types; the owner
/// and writers for their own private ones); a refused write comes back as
/// [SyncRejectedFailure].
class GoldTypeUseCases {
  /// Creates the use cases of household [householdId]. [membershipId] is
  /// the membership of the caller, `null` when unknown; [newUuid] makes the
  /// ID of a new type (a UUID v7).
  new({
    required this.repository,
    required this.writer,
    required this.householdId,
    this.membershipId,
    String Function()? newUuid,
  }) : _newUuid = newUuid ?? newId;

  /// Where Household gold types are saved.
  final GoldTypeRepository repository;

  /// The single gate for ledger writes, for private gold types.
  final LedgerWriter writer;

  /// The household the types belong to.
  final String householdId;

  /// The membership of the caller, or `null`.
  final String? membershipId;

  final String Function() _newUuid;

  /// Creates a Household gold type named [label] counted in [unit] with the
  /// conversion price [priceText] per unit, following the market price
  /// [priceKey] when given. A price that is still the rate of [market] is
  /// stored as taken from the market at that time. Returns the new type, or
  /// [InvalidDataFailure] for a bad label or price.
  Future<Result<GoldType, Failure>> createHouseholdType({
    required String label,
    required GoldUnit unit,
    required String priceText,
    String? priceKey,
    AppliedRate? market,
  }) async {
    final made = _newType(
      label: label,
      unit: unit,
      priceText: priceText,
      priceKey: priceKey,
      market: market,
      visibility: const GoldTypeVisibility.shared(),
    );
    if (made case Err(:final error)) return Err(error);
    final created = (made as Ok<GoldType, Failure>).value;
    final saved = await repository.createHouseholdType(householdId, created);
    return saved.map((_) => created);
  }

  /// Changes the label and price of the Household gold type [type]: the code
  /// and the unit stay. A changed price is a manual one, unless it is the
  /// rate of [market]. [priceKey] changes the market price the type follows;
  /// [manualOnly] makes it follow none.
  Future<Result<GoldType, Failure>> editHouseholdType(
    GoldType type, {
    required String label,
    required String priceText,
    String? priceKey,
    bool manualOnly = false,
    AppliedRate? market,
  }) async {
    final edited = _edited(
      type,
      label,
      priceText,
      priceKey: manualOnly ? null : priceKey ?? type.priceKey,
      market: market,
    );
    if (edited case Err(:final error)) return Err(error);
    final changed = (edited as Ok<GoldType, Failure>).value;
    final saved = await repository.updateHouseholdType(householdId, changed);
    return saved.map((_) => changed);
  }

  /// Creates a private gold type of the caller, through the writer. Without
  /// a membership it gives [PermissionDeniedFailure].
  Future<Result<GoldType, Failure>> createPrivateType({
    required String label,
    required GoldUnit unit,
    required String priceText,
    String? priceKey,
    AppliedRate? market,
  }) async {
    final membership = membershipId;
    if (membership == null) return const Err(PermissionDeniedFailure());
    final made = _newType(
      label: label,
      unit: unit,
      priceText: priceText,
      priceKey: priceKey,
      market: market,
      visibility: GoldTypeVisibility.private(membership),
    );
    if (made case Err(:final error)) return Err(error);
    final created = (made as Ok<GoldType, Failure>).value;
    final written = await writer.write([
      LedgerOperation(PrivateGoldTypeChange.create(created)),
    ]);
    return written.map((_) => created);
  }

  /// Changes the label and price of the private gold type [type] of the
  /// caller.
  Future<Result<GoldType, Failure>> editPrivateType(
    GoldType type, {
    required String label,
    required String priceText,
    String? priceKey,
    bool manualOnly = false,
    AppliedRate? market,
  }) async {
    final edited = _edited(
      type,
      label,
      priceText,
      priceKey: manualOnly ? null : priceKey ?? type.priceKey,
      market: market,
    );
    if (edited case Err(:final error)) return Err(error);
    final changed = (edited as Ok<GoldType, Failure>).value;
    final written = await writer.write([
      LedgerOperation(
        PrivateGoldTypeChange.update(before: type, after: changed),
      ),
    ]);
    return written.map((_) => changed);
  }

  /// Applies the market price [price] to the private gold type [type] of the
  /// caller, through the writer: the price, `rate_source: market` and
  /// `rate_source_at` change, nothing else. Only the owner of the type does
  /// this, by hand; household auto-apply never touches a private type
  /// (Story 16.4). A rate that is not valid gives [InvalidDataFailure].
  Future<Result<GoldType, Failure>> applyMarketPriceToPrivateType(
    GoldType type,
    AppliedRate price,
  ) async {
    if (type.visibility is! PrivateGoldType ||
        normalizeRateInput(price.rate) != price.rate) {
      return const Err(InvalidDataFailure());
    }
    final changed = type.copyWith(
      fxToMain: price.rate,
      rateSource: RateSource.market,
      rateSourceAt: price.at.toUtc(),
    );
    final written = await writer.write([
      LedgerOperation(
        PrivateGoldTypeChange.update(before: type, after: changed),
      ),
    ]);
    return written.map((_) => changed);
  }

  /// Applies market prices to Household currencies and gold types in one
  /// action of the owner: only rows the owner can select ([PriceSuggestion
  /// .selectable]), each with its market rate and `fetchedAt`. Stored
  /// transactions are never touched. Returns how many rows were applied.
  Future<Result<int, Failure>> applyMarketPrices(
    List<PriceSuggestion> rows,
    CurrencyRatesRepository currencies,
  ) async {
    final fx = <String, AppliedRate>{};
    final gold = <String, AppliedRate>{};
    for (final row in rows) {
      final rate = row.marketRate;
      final at = row.fetchedAt;
      if (!row.selectable || rate == null || at == null) continue;
      (row.isGold ? gold : fx)[row.code] = (rate: rate, at: at);
    }
    if (fx.isNotEmpty) {
      final saved = await currencies.applyMarketRates(householdId, fx);
      if (saved case Err(:final error)) return Err(error);
    }
    if (gold.isNotEmpty) {
      final saved = await repository.applyMarketPrices(householdId, gold);
      if (saved case Err(:final error)) return Err(error);
    }
    return Ok(fx.length + gold.length);
  }

  Result<GoldType, Failure> _newType({
    required String label,
    required GoldUnit unit,
    required String priceText,
    required String? priceKey,
    required AppliedRate? market,
    required GoldTypeVisibility visibility,
  }) {
    final input = validateGoldTypeInput(label: label, priceText: priceText);
    if (input case Err(:final error)) return Err(error);
    final checked = (input as Ok<GoldTypeInput, Failure>).value;
    final fromMarket = market != null && market.rate == checked.fxToMain;
    final code = goldCodeFor(unit, _newUuid());
    if (code case Err(:final error)) return Err(error);
    return Ok(
      GoldType(
        code: (code as Ok<String, Failure>).value,
        label: checked.label,
        unit: unit,
        fxToMain: checked.fxToMain,
        visibility: visibility,
        priceKey: priceKey,
        rateSource: fromMarket ? RateSource.market : RateSource.manual,
        rateSourceAt: fromMarket ? market.at.toUtc() : null,
      ),
    );
  }

  Result<GoldType, Failure> _edited(
    GoldType type,
    String label,
    String priceText, {
    required String? priceKey,
    required AppliedRate? market,
  }) {
    final input = validateGoldTypeInput(label: label, priceText: priceText);
    if (input case Err(:final error)) return Err(error);
    final checked = (input as Ok<GoldTypeInput, Failure>).value;
    // The source follows the price: a changed price is a manual one, unless
    // it is the market price.
    final priceChanged = checked.fxToMain != type.fxToMain;
    final fromMarket = market != null && market.rate == checked.fxToMain;
    return Ok(
      type.copyWith(
        label: checked.label,
        fxToMain: checked.fxToMain,
        priceKey: priceKey,
        rateSource: !priceChanged
            ? type.rateSource
            : fromMarket
            ? RateSource.market
            : RateSource.manual,
        rateSourceAt: !priceChanged
            ? type.rateSourceAt
            : fromMarket
            ? market.at.toUtc()
            : null,
      ),
    );
  }
}
