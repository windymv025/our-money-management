import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/gold_type_repository.dart';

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
  /// [priceKey] when given. Returns the new type, or [InvalidDataFailure]
  /// for a bad label or price.
  Future<Result<GoldType, Failure>> createHouseholdType({
    required String label,
    required GoldUnit unit,
    required String priceText,
    String? priceKey,
  }) async {
    final made = _newType(
      label: label,
      unit: unit,
      priceText: priceText,
      priceKey: priceKey,
      visibility: const GoldTypeVisibility.shared(),
    );
    if (made case Err(:final error)) return Err(error);
    final created = (made as Ok<GoldType, Failure>).value;
    final saved = await repository.createHouseholdType(householdId, created);
    return saved.map((_) => created);
  }

  /// Changes the label and price of the Household gold type [type]: the code
  /// and the unit stay. The source becomes `manual`.
  Future<Result<GoldType, Failure>> editHouseholdType(
    GoldType type, {
    required String label,
    required String priceText,
    String? priceKey,
  }) async {
    final edited = _edited(type, label, priceText, priceKey);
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
  }) async {
    final membership = membershipId;
    if (membership == null) return const Err(PermissionDeniedFailure());
    final made = _newType(
      label: label,
      unit: unit,
      priceText: priceText,
      priceKey: priceKey,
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
  }) async {
    final edited = _edited(type, label, priceText, priceKey);
    if (edited case Err(:final error)) return Err(error);
    final changed = (edited as Ok<GoldType, Failure>).value;
    final written = await writer.write([
      LedgerOperation(
        PrivateGoldTypeChange.update(before: type, after: changed),
      ),
    ]);
    return written.map((_) => changed);
  }

  Result<GoldType, Failure> _newType({
    required String label,
    required GoldUnit unit,
    required String priceText,
    required String? priceKey,
    required GoldTypeVisibility visibility,
  }) {
    final input = validateGoldTypeInput(label: label, priceText: priceText);
    if (input case Err(:final error)) return Err(error);
    final checked = (input as Ok<GoldTypeInput, Failure>).value;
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
      ),
    );
  }

  Result<GoldType, Failure> _edited(
    GoldType type,
    String label,
    String priceText,
    String? priceKey,
  ) {
    final input = validateGoldTypeInput(label: label, priceText: priceText);
    if (input case Err(:final error)) return Err(error);
    final checked = (input as Ok<GoldTypeInput, Failure>).value;
    // The source follows the price: a changed price is a manual one.
    final priceChanged = checked.fxToMain != type.fxToMain;
    return Ok(
      type.copyWith(
        label: checked.label,
        fxToMain: checked.fxToMain,
        priceKey: priceKey ?? type.priceKey,
        rateSource: priceChanged ? RateSource.manual : type.rateSource,
        rateSourceAt: priceChanged ? null : type.rateSourceAt,
      ),
    );
  }
}
