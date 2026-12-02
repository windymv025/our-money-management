import 'package:meta/meta.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// Who reads and writes the ledger, and in which household: the signed-in
/// user [uid] with their `active` membership [membershipId] (AD-3) in
/// [householdId].
@immutable
final class LedgerScope {
  /// Creates a scope.
  const new({
    required this.householdId,
    required this.uid,
    required this.membershipId,
  });

  /// The open household.
  final String householdId;

  /// The signed-in user.
  final String uid;

  /// The signed-in user's membership in [householdId]: their private zone
  /// and their `pf:` alias.
  final String membershipId;

  @override
  bool operator ==(Object other) =>
      other is LedgerScope &&
      other.householdId == householdId &&
      other.uid == uid &&
      other.membershipId == membershipId;

  @override
  int get hashCode => Object.hash(householdId, uid, membershipId);

  @override
  String toString() => 'LedgerScope($householdId, $uid, $membershipId)';
}

/// The data adapter of the ledger (AD-14): where a [LedgerStore] reads from
/// and the [LedgerWriter] writes to, for one [LedgerScope].
abstract interface class LedgerBackend {
  /// A new source of the ledger of [scope], not started yet.
  LedgerSource source(LedgerScope scope);

  /// A writer of [scope] that finds accounts through [accounts].
  LedgerWriter writer(LedgerScope scope, AccountLookup accounts);
}
