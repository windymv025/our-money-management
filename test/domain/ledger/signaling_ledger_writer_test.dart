import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/ledger/signaling_ledger_writer.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

/// A writer that answers [answer] and keeps what it was asked.
class _FakeWriter implements LedgerWriter {
  new(this.answer);

  final Result<List<LedgerBatch>, Failure> answer;
  final List<List<LedgerOperation>> asked = [];

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    asked.add(operations);
    return answer;
  }
}

void main() {
  final created = LedgerOperation(
    TransactionChange.create(expense('t1', amount: vnd(5000))),
  );
  final deleted = LedgerOperation(
    TransactionChange.delete(expense('t1', amount: vnd(5000))),
  );
  final updated = LedgerOperation(
    TransactionChange.update(
      before: expense('t1', amount: vnd(5000)),
      after: expense('t1', amount: vnd(6000)),
    ),
  );

  test('signals after a transaction is created, edited or deleted', () async {
    var signals = 0;
    final writer = SignalingLedgerWriter(
      _FakeWriter(const Ok([])),
      onWritten: () => signals++,
    );

    await writer.write([created]);
    await writer.write([updated]);
    await writer.write([deleted]);

    expect(signals, 3);
  });

  test('answers exactly what the inner writer answers', () async {
    final inner = _FakeWriter(const Ok([]));
    final writer = SignalingLedgerWriter(inner, onWritten: () {});

    final result = await writer.write([created]);

    expect(result, const Ok<List<LedgerBatch>, Failure>([]));
    expect(inner.asked.single, [created]);
  });

  test('a failed write gives no signal', () async {
    var signals = 0;
    final writer = SignalingLedgerWriter(
      _FakeWriter(const Err(InvalidDataFailure())),
      onWritten: () => signals++,
    );

    final result = await writer.write([created]);

    expect(result.isErr, isTrue);
    expect(signals, 0);
  });

  test('a change that is not a transaction gives no signal', () async {
    var signals = 0;
    final writer = SignalingLedgerWriter(
      _FakeWriter(const Ok([])),
      onWritten: () => signals++,
    );

    await writer.write([
      LedgerOperation(AccountChange.create(account('a1', name: 'Cash'))),
    ]);

    expect(signals, 0);
  });

  test('a transaction made from a recurring rule is not a user act', () async {
    var signals = 0;
    final writer = SignalingLedgerWriter(
      _FakeWriter(const Ok([])),
      onWritten: () => signals++,
    );

    await writer.write([
      LedgerOperation(
        TransactionChange.create(
          expense('t2', amount: vnd(1000), origin: TransactionOrigin.recurring),
        ),
      ),
    ]);

    expect(signals, 0);
  });

  test('a signal that throws never fails the write', () async {
    final writer = SignalingLedgerWriter(
      _FakeWriter(const Ok([])),
      onWritten: () => throw StateError('boom'),
    );

    expect((await writer.write([created])).isOk, isTrue);
  });
}
