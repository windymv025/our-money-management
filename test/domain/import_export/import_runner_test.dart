import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/import_runner.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

import '../../support/ledger_fixtures.dart';

/// A writer that keeps what it is asked and answers as a test says.
class _Writer implements LedgerWriter {
  final List<List<LedgerOperation>> calls = [];

  /// The answer of call number n (0-based); a plain success by default.
  Result<List<LedgerBatch>, Failure> Function(int n)? answer;

  /// What the server says to each batch.
  Future<Result<void, Failure>> Function() confirmation = () async =>
      const Ok(null);

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    calls.add(operations);
    final custom = answer;
    if (custom != null) return custom(calls.length - 1);
    return Ok([
      LedgerBatch(
        writeId: 'w${calls.length}',
        editedAt: fixedMoment,
        changes: [for (final operation in operations) operation.primary],
        confirmed: confirmation(),
      ),
    ]);
  }
}

/// A plan of [rows] transaction operations after [setup] account ones.
ImportPlan _plan(int rows, {int setup = 0}) => ImportPlan(
  operations: [
    for (var i = 0; i < setup; i++)
      LedgerOperation(AccountChange.create(account('new-$i'))),
    for (var i = 0; i < rows; i++)
      LedgerOperation(
        TransactionChange.create(
          expense(
            'tx-$i',
            amount: vnd(1000),
            account: owned('a'),
            categoryId: 'c',
            occurredOn: fixedDay,
          ),
        ),
      ),
  ],
  rowCount: rows,
  duplicateCount: 0,
  errors: const [],
  newAccounts: const [],
  newCategories: const [],
);

void main() {
  test('writes the plan in chunks and reports the rows written', () async {
    final writer = _Writer();
    final progress = <(int, int)>[];

    final result = await ImportRunner(
      writer,
      isOnline: () => true,
      chunkSize: 4,
    ).run(_plan(8, setup: 2), onProgress: (w, t) => progress.add((w, t)));

    expect(result.status, ImportRunStatus.completed);
    expect((result.written, result.total), (8, 8));
    expect(writer.calls.map((chunk) => chunk.length), [2, 4, 4]);
    // The accounts go first and alone, and only rows count as progress.
    expect(writer.calls.first.first.primary, isA<AccountChange>());
    expect(progress, [(0, 8), (4, 8), (8, 8)]);
  });

  test('writes the updates of restored rows after their restores', () async {
    final writer = _Writer();
    final stored = expense(
      'tx-0',
      amount: vnd(1000),
      account: owned('a'),
      categoryId: 'c',
      occurredOn: fixedDay,
    );
    final plan = ImportPlan(
      operations: [
        LedgerOperation(
          TransactionChange.update(before: stored, after: stored),
        ),
        LedgerOperation(TransactionChange.restore(stored)),
      ],
      rowCount: 1,
      duplicateCount: 0,
      errors: const [],
      newAccounts: const [],
      newCategories: const [],
    );

    final result = await ImportRunner(writer, isOnline: () => true).run(plan);

    expect(result.status, ImportRunStatus.completed);
    expect(result.written, 1);
    expect(
      [for (final call in writer.calls) call.single.primary.op],
      [WriteOp.restore, WriteOp.update],
    );
  });

  test('writes nothing and says offline when there is no network', () async {
    final writer = _Writer();

    final result = await ImportRunner(
      writer,
      isOnline: () => false,
    ).run(_plan(3));

    expect(result.status, ImportRunStatus.offline);
    expect(result.written, 0);
    expect(writer.calls, isEmpty);
  });

  test('stops as offline when the writer needs the network', () async {
    final writer = _Writer()
      ..answer = (n) => n == 0
          ? Ok([
              LedgerBatch(
                writeId: 'w',
                editedAt: fixedMoment,
                changes: const [],
                confirmed: Future.value(const Ok(null)),
              ),
            ])
          : const Err(NetworkRequiredFailure());

    final result = await ImportRunner(
      writer,
      isOnline: () => true,
      chunkSize: 2,
    ).run(_plan(6));

    expect(result.status, ImportRunStatus.offline);
    expect(result.written, 2);
  });

  test('stops as failed when the server refuses a chunk', () async {
    final writer = _Writer()
      ..confirmation = () async => const Err(SyncRejectedFailure());

    final result = await ImportRunner(
      writer,
      isOnline: () => true,
      chunkSize: 2,
    ).run(_plan(6));

    expect(result.status, ImportRunStatus.failed);
    expect(result.written, 0);
    expect(writer.calls, hasLength(1));
  });

  test('stops as failed when the writer refuses', () async {
    final writer = _Writer()..answer = (_) => const Err(InvalidDataFailure());

    final result = await ImportRunner(
      writer,
      isOnline: () => true,
    ).run(_plan(2));

    expect(result.status, ImportRunStatus.failed);
  });

  test('stops as offline when the network goes while it waits', () {
    fakeAsync((async) {
      var online = true;
      final writer = _Writer()
        ..confirmation = () => Completer<Result<void, Failure>>().future;
      ImportRunResult? result;
      unawaited(
        ImportRunner(
          writer,
          isOnline: () => online,
          pollInterval: const Duration(seconds: 1),
        ).run(_plan(3)).then((value) => result = value),
      );

      async.elapse(const Duration(seconds: 3));
      expect(result, isNull);
      online = false;
      async.elapse(const Duration(seconds: 2));

      expect(result?.status, ImportRunStatus.offline);
      expect(result?.written, 0);
    });
  });

  group('holds the sync for the whole run', () {
    Future<(ImportRunResult, List<String>)> runHeld(_Writer writer) async {
      final log = <String>[];
      final result = await ImportRunner(
        writer,
        isOnline: () => true,
        chunkSize: 2,
        hold: () {
          log.add('hold');
          return () => log.add('release after ${writer.calls.length}');
        },
      ).run(_plan(4));
      return (result, log);
    }

    test('and lets it go when the run completes', () async {
      final (result, log) = await runHeld(_Writer());
      expect(result.status, ImportRunStatus.completed);
      expect(log, ['hold', 'release after 2']);
    });

    test('and lets it go when a chunk is refused', () async {
      final (result, log) = await runHeld(
        _Writer()..answer = (_) => const Err(InvalidDataFailure()),
      );
      expect(result.status, ImportRunStatus.failed);
      expect(log, ['hold', 'release after 1']);
    });
  });

  test('counts the guests of an event as rows and writes their updates '
      'after their restores (Story 15.6)', () async {
    final writer = _Writer();
    final guest = eventGuest('g1');
    final plan = ImportPlan(
      operations: [
        LedgerOperation(EventGuestChange.update(before: guest, after: guest)),
        LedgerOperation(AccountChange.create(account('new-a'))),
        LedgerOperation(EventGuestChange.restore(guest)),
        LedgerOperation(EventGuestChange.create(eventGuest('g2'))),
        LedgerOperation(
          TransactionChange.create(
            expense('tx', amount: vnd(1), account: owned('a')),
          ),
        ),
      ],
      rowCount: 3,
      duplicateCount: 0,
      errors: const [],
      newAccounts: const [],
      newCategories: const [],
    );
    final progress = <int>[];

    final result = await ImportRunner(
      writer,
      isOnline: () => true,
    ).run(plan, onProgress: (written, _) => progress.add(written));

    expect(result.status, ImportRunStatus.completed);
    expect(result.written, 3);
    expect([for (final call in writer.calls) call.length], [1, 3, 1]);
    expect(writer.calls.first.single.primary, isA<AccountChange>());
    expect(writer.calls.last.single.primary.op, WriteOp.update);
    expect(progress, [0, 3, 3]);
  });
}
