import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// A [LedgerWriter] that tells [onWritten] after a write that added, changed
/// or deleted a transaction succeeded (Story 18.4, AD-34): the content-free
/// "written" signal of the usage markers. The signal carries nothing: no
/// transaction, no amount, no ID. [write] answers exactly what [_inner]
/// answers, and a failed write gives no signal.
final class SignalingLedgerWriter implements LedgerWriter {
  /// Creates the writer over [_inner].
  const new(this._inner, {required this.onWritten});

  final LedgerWriter _inner;

  /// Called after each successful write of a transaction. Must not throw.
  final void Function() onWritten;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    final result = await _inner.write(operations);
    if (result.isOk && operations.any(_changesATransaction)) {
      try {
        onWritten();
      } on Object {
        // A marker never fails a write.
      }
    }
    return result;
  }
}

/// Whether [operation] adds, edits or deletes a transaction the user made:
/// a transaction the app creates from a recurring rule is not a user's act.
bool _changesATransaction(LedgerOperation operation) => operation.changes.any(
  (change) =>
      change is TransactionChange &&
      !(change.op == WriteOp.create &&
          change.after.origin == TransactionOrigin.recurring),
);
