import 'package:our_money/data/firestore/firestore_currency_rates_repository.dart'
    show currenciesCollection;
import 'package:our_money/data/firestore/ledger_writer/gold_type_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/gold_type_repository.dart';

/// [GoldTypeRepository] on a [MemoryLedgerServer], for tests and the
/// contract tests: the same documents as the Firestore adapter, with the
/// same checks as the rules of `currencies/{code}`.
///
/// Private gold types are written through the `MemoryLedgerWriter` of the
/// same server; this class only reads them.
final class MemoryGoldTypeRepository implements GoldTypeRepository {
  /// Creates the repository on [_server]. Only when [isOwner] is true does a
  /// Household type save, as the rules say.
  new(this._server, {this.isOwner = true});

  final MemoryLedgerServer _server;

  /// Whether the caller is the owner of the household.
  final bool isOwner;

  String _prefix(String householdId, String? membershipId) =>
      '${ledgerZonePath(householdId, membershipId)}/$currenciesCollection/';

  @override
  Stream<List<GoldType>> watchHouseholdTypes(String householdId) =>
      _watch(_prefix(householdId, null), const GoldTypeVisibility.shared());

  @override
  Stream<List<GoldType>> watchPrivateTypes(
    String householdId,
    String membershipId,
  ) => _watch(
    _prefix(householdId, membershipId),
    GoldTypeVisibility.private(membershipId),
  );

  Stream<List<GoldType>> _watch(
    String prefix,
    GoldTypeVisibility visibility,
  ) async* {
    yield _read(prefix, visibility);
    await for (final path in _server.changes) {
      if (path.startsWith(prefix)) yield _read(prefix, visibility);
    }
  }

  List<GoldType> _read(String prefix, GoldTypeVisibility visibility) {
    final types = <GoldType>[];
    for (final path in _server.paths) {
      if (!path.startsWith(prefix)) continue;
      final code = path.substring(prefix.length);
      final map = _server.document(path);
      if (map == null || !isGoldCode(code)) continue;
      if (goldTypeFromMap(code, map, visibility) case Ok(:final value)) {
        types.add(value);
      }
    }
    types.sort((a, b) => a.code.compareTo(b.code));
    return types;
  }

  @override
  Future<Result<void, Failure>> createHouseholdType(
    String householdId,
    GoldType type,
  ) async {
    if (type.visibility is! SharedGoldType || !_valid(type)) {
      return const Err(InvalidDataFailure());
    }
    if (!isOwner) return const Err(SyncRejectedFailure());
    final path = '${_prefix(householdId, null)}${type.code}';
    if (_server.document(path) != null) {
      return const Err(SyncRejectedFailure());
    }
    _server.serverWrite(
      path,
      goldTypeCreateMap(type, serverUpdatedAt: DateTime.now().toUtc()),
    );
    return const Ok(null);
  }

  @override
  Future<Result<void, Failure>> updateHouseholdType(
    String householdId,
    GoldType type,
  ) async {
    if (type.visibility is! SharedGoldType || !_valid(type)) {
      return const Err(InvalidDataFailure());
    }
    if (!isOwner) return const Err(SyncRejectedFailure());
    final path = '${_prefix(householdId, null)}${type.code}';
    if (_server.document(path) == null) {
      return const Err(SyncRejectedFailure());
    }
    _server.serverWrite(
      path,
      goldTypeUpdateMap(type, serverUpdatedAt: DateTime.now().toUtc()),
    );
    return const Ok(null);
  }

  @override
  Future<Result<void, Failure>> applyMarketPrices(
    String householdId,
    Map<String, AppliedRate> prices,
  ) async {
    for (final MapEntry(:key, :value) in prices.entries) {
      if (!isGoldCode(key) || normalizeRateInput(value.rate) != value.rate) {
        return const Err(InvalidDataFailure());
      }
    }
    if (!isOwner) return const Err(SyncRejectedFailure());
    final updates = <String, Map<String, Object?>>{};
    for (final MapEntry(:key, :value) in prices.entries) {
      final path = '${_prefix(householdId, null)}$key';
      final current = _server.document(path);
      if (current == null) return const Err(SyncRejectedFailure());
      updates[path] = {
        GoldTypeFields.fxToMain: value.rate,
        GoldTypeFields.rateSource: RateSource.market.wireName,
        GoldTypeFields.rateSourceAt: value.at.toUtc(),
      };
    }
    updates.forEach(_server.serverWrite);
    return const Ok(null);
  }

  bool _valid(GoldType type) => isWellFormedGoldType(type);
}
