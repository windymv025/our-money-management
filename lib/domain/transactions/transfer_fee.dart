// The fee of an internal transfer (Story 3.9, FR-14): an expense of the
// source with `origin` fee, `feeOf` the transfer and, as the app writes
// it, a fixed ID. Every screen and use case picks a transfer's fee through
// this file, so they agree on which expense it is (epic 3 retro, A2a).

import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The ID of the fee expense of transfer [transferId]: a UUID v5 of the
/// transfer and the role `fee` (AD-7), so the app gives a transfer at most
/// one fee.
String transferFeeId(String transferId) => companionId(transferId, 'fee');

/// Which of two expenses naming the same transfer in `feeOf` is its fee:
/// the one with the fixed ID [transferFeeId]; between two others, the one
/// with the larger ID, so the choice is stable. Only a client that does not
/// follow AD-7 makes a second one.
Expense preferredTransferFee(Expense kept, Expense other) {
  final fixed = transferFeeId(kept.feeOf ?? '');
  if (kept.id == fixed) return kept;
  if (other.id == fixed) return other;
  return other.id.compareTo(kept.id) > 0 ? other : kept;
}

/// The fee of each transfer among [transactions], by transfer ID: the
/// expenses with `feeOf` that pass [where], one per transfer
/// ([preferredTransferFee]).
Map<String, Expense> transferFees(
  Iterable<Transaction> transactions, {
  bool Function(Expense fee)? where,
}) {
  final fees = <String, Expense>{};
  for (final transaction in transactions) {
    if (transaction case Expense(:final feeOf?)) {
      if (where != null && !where(transaction)) continue;
      final kept = fees[feeOf];
      fees[feeOf] = kept == null
          ? transaction
          : preferredTransferFee(kept, transaction);
    }
  }
  return fees;
}

/// The fee of transfer [transferId] in [snapshot], live or deleted, or
/// `null` when it has none ([preferredTransferFee] when it has two).
Expense? storedTransferFee(LedgerSnapshot snapshot, String transferId) {
  final fixed = snapshot.transaction(transferFeeId(transferId));
  if (fixed is Expense && fixed.feeOf == transferId) return fixed;
  Expense? kept;
  for (final transaction in snapshot.transactions) {
    if (transaction case Expense(:final feeOf?) when feeOf == transferId) {
      kept = kept == null
          ? transaction
          : preferredTransferFee(kept, transaction);
    }
  }
  return kept;
}
