import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

// Stories 6.2 and 6.5: income, expenses and transfers on the private funds
// of the signed-in member, and moves between the shared book and those
// funds, through the use cases, on the memory backend.

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

const String _shared = 'households/h1';
const String _zone = 'households/h1/private/m1';

/// Records every call it passes on.
final class _RecordingWriter implements LedgerWriter {
  new(this._inner);

  final LedgerWriter _inner;
  final List<List<LedgerOperation>> calls = [];

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) {
    calls.add(operations);
    return _inner.write(operations);
  }
}

/// The use cases on a memory backend with the shared accounts
/// "Techcombank" (X, 1.000.000) and "MoMo" (Y), and the private funds of
/// member m1 "Quỹ A" (A, 500.000) and "Quỹ B" (B); the expense categories
/// "Ăn uống" and "Phí" and the income category "Lương".
final class _Env {
  new() {
    seedAccount(
      server,
      account('X', name: 'Techcombank', initialBalance: vnd(1000000)),
      householdId: _scope.householdId,
    );
    seedAccount(
      server,
      account('Y', name: 'MoMo', type: AccountType.eWallet),
      householdId: _scope.householdId,
    );
    for (final fund in [
      account(
        'A',
        name: 'Quỹ A',
        type: AccountType.fund,
        initialBalance: vnd(500000),
        visibility: const AccountVisibility.private('m1'),
      ),
      account(
        'B',
        name: 'Quỹ B',
        type: AccountType.fund,
        visibility: const AccountVisibility.private('m1'),
      ),
    ]) {
      seedPrivateAccount(
        server,
        fund,
        membershipId: _scope.membershipId,
        householdId: _scope.householdId,
      );
    }
    for (final item in [
      category('food', name: 'Ăn uống'),
      category('fees', name: 'Phí', sortOrder: 1),
      category('salary', name: 'Lương', kind: CategoryKind.income),
    ]) {
      seedCategory(server, item, householdId: _scope.householdId);
    }
    // Every write a millisecond later than the one before, so an edit right
    // after a create is newer, as on a real device.
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    writer = _RecordingWriter(
      OptimisticLedgerWriter(
        backend.writer(_scope, (id) => store.current.snapshot.account(id)),
        store,
      ),
    );
    var count = 0;
    useCases = TransactionUseCases(
      writer,
      newId: () => 'tx${++count}',
      uid: _scope.uid,
      membershipId: _scope.membershipId,
    );
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final _RecordingWriter writer;
  late final TransactionUseCases useCases;

  LedgerSnapshot get snapshot => store.current.snapshot;

  /// Waits until the store has read the server, private funds included.
  Future<void> loaded() => store.watch().firstWhere(
    (state) => state.loaded && state.snapshot.account('A') != null,
  );

  /// The transaction [id] in the shared book.
  Map<String, Object?>? sharedDoc(String id) =>
      server.document('$_shared/transactions/$id');

  /// The transaction [id] in the private zone of m1.
  Map<String, Object?>? zoneDoc(String id) =>
      server.document('$_zone/transactions/$id');

  /// The transfer side [id] in the private zone of m1.
  Map<String, Object?>? sideDoc(String id) =>
      server.document('$_zone/transfer_sides/$id');

  /// The documents stored under [prefix] (a collection path).
  List<Map<String, Object?>> docsUnder(String prefix) => [
    for (final path in server.paths)
      if (path.startsWith('$prefix/')) server.document(path)!,
  ];

  /// Waits until the store has the transfer side of transfer [id]: the
  /// writer adds it to the batch of a transfer, as a document of its own.
  Future<void> pinned(String id) => store.watch().firstWhere(
    (state) => state.snapshot.transferSides.containsKey(id),
  );

  /// The stored transaction [id], as the store has it.
  Transaction stored(String id) => snapshot.transaction(id)!;

  /// The balance of account [id] now.
  int balance(String id) =>
      accountBalance(snapshot.account(id)!, snapshot).minor;

  /// Records [draft] and returns the transaction as stored.
  Future<Transaction> recorded(TransactionDraft draft) async {
    final result = await useCases.record(snapshot: snapshot, draft: draft);
    expect(result.isOk, isTrue, reason: '$result');
    return stored((result as Ok<Transaction, Failure>).value.id);
  }

  /// Records [draft] and returns the transfer as stored.
  Future<Transfer> recordedTransfer(TransferDraft draft) async {
    final result = await useCases.recordTransfer(
      snapshot: snapshot,
      draft: draft,
    );
    expect(result.isOk, isTrue, reason: '$result');
    return stored((result as Ok<Transfer, Failure>).value.id) as Transfer;
  }
}

TransactionDraft _draft({
  TransactionKind kind = TransactionKind.expense,
  int amount = 50000,
  String? categoryId,
  String accountId = 'A',
}) => TransactionDraft(
  kind: kind,
  amount: vnd(amount),
  categoryId:
      categoryId ?? (kind == TransactionKind.income ? 'salary' : 'food'),
  accountId: accountId,
  occurredOn: CalendarDay(2026, 12, 5),
  occurredAt: DateTime(2026, 12, 5, 9, 15),
);

TransferDraft _transferDraft({
  required String from,
  required String to,
  int amount = 200000,
  int? fee,
}) => TransferDraft(
  amount: vnd(amount),
  fromAccountId: from,
  to: AccountRef.owned(to),
  occurredOn: CalendarDay(2026, 12, 5),
  occurredAt: DateTime(2026, 12, 5, 9, 15),
  fee: fee == null
      ? null
      : TransferFeeDraft(amount: vnd(fee), categoryId: 'fees'),
);

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await env.loaded();
  });

  group('income and expense on an own fund', () {
    test('an expense is stored in the private zone with the real fund ID, '
        'and the balance of the fund drops', () async {
      final spent = await env.recorded(_draft());

      final doc = env.zoneDoc(spent.id)!;
      expect(doc['account_id'], 'A');
      expect(env.sharedDoc(spent.id), isNull);
      expect(env.balance('A'), 450000);
      expect(env.balance('X'), 1000000);
    });

    test('an income is stored in the private zone too', () async {
      final earned = await env.recorded(
        _draft(kind: TransactionKind.income, amount: 300000),
      );

      expect(env.zoneDoc(earned.id)!['account_id'], 'A');
      expect(env.sharedDoc(earned.id), isNull);
      expect(env.balance('A'), 800000);
    });

    test('an update writes the history entry in the private zone, in the '
        'same batch', () async {
      final spent = await env.recorded(_draft());

      final result = await env.useCases.update(
        snapshot: env.snapshot,
        before: spent,
        draft: _draft(amount: 70000),
      );

      expect(result.isOk, isTrue, reason: '$result');
      final doc = env.zoneDoc(spent.id)!;
      expect(env.balance('A'), 430000);
      final history = [
        for (final entry in env.docsUnder('$_zone/history'))
          if (entry['transaction_id'] == spent.id) entry,
      ];
      expect(history, isNotEmpty);
      expect(
        history.map((entry) => entry['write_id']),
        contains(doc['write_id']),
      );
      expect(
        env
            .docsUnder('$_shared/history')
            .where((entry) => entry['transaction_id'] == spent.id),
        isEmpty,
      );
    });

    test('delete and restore stay in the private zone', () async {
      final spent = await env.recorded(_draft());

      final deleted = await env.useCases.delete(
        snapshot: env.snapshot,
        transaction: spent,
      );
      expect(deleted.isOk, isTrue, reason: '$deleted');
      expect(env.zoneDoc(spent.id)!['deleted_at'], isA<DateTime>());
      expect(env.sharedDoc(spent.id), isNull);
      expect(env.balance('A'), 500000);

      final restored = await env.useCases.restore(
        snapshot: env.snapshot,
        transaction: env.stored(spent.id),
        now: DateTime.now().toUtc(),
      );
      expect(restored.isOk, isTrue, reason: '$restored');
      expect(env.zoneDoc(spent.id)!['deleted_at'], isNull);
      expect(env.sharedDoc(spent.id), isNull);
      expect(env.balance('A'), 450000);
    });
  });

  group('a transfer between a shared account and an own fund', () {
    test(
      'from the fund: the transfer is in the shared book with the pf: '
      'alias, its side and the fee in the private zone, in one batch',
      () async {
        final sent = await env.recordedTransfer(
          _transferDraft(from: 'A', to: 'X', fee: 5000),
        );
        final feeId = transferFeeId(sent.id);

        final doc = env.sharedDoc(sent.id)!;
        expect(doc['account_id'], 'pf:m1');
        expect(doc['to_account_id'], 'X');
        final side = env.sideDoc(sent.id)!;
        expect(side['side'], 'source');
        expect(side['fund_id'], 'A');
        expect(side['write_id'], doc['write_id']);
        expect(env.zoneDoc(feeId)!['account_id'], 'A');
        expect(env.zoneDoc(feeId)!['write_id'], doc['write_id']);
        expect(env.sharedDoc(feeId), isNull);
        expect(env.balance('A'), 295000);
        expect(env.balance('X'), 1200000);
      },
    );

    test('to the fund: the side says dest', () async {
      final received = await env.recordedTransfer(
        _transferDraft(from: 'X', to: 'A'),
      );

      final doc = env.sharedDoc(received.id)!;
      expect(doc['account_id'], 'X');
      expect(doc['to_account_id'], 'pf:m1');
      final side = env.sideDoc(received.id)!;
      expect(side['side'], 'dest');
      expect(side['fund_id'], 'A');
      expect(side['write_id'], doc['write_id']);
      expect(env.balance('A'), 700000);
      expect(env.balance('X'), 800000);
    });

    test('update, delete and restore keep the transfer, its side and its '
        'fee where they are', () async {
      final sent = await env.recordedTransfer(
        _transferDraft(from: 'A', to: 'X', fee: 5000),
      );
      final feeId = transferFeeId(sent.id);

      final updated = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: sent,
        draft: _transferDraft(from: 'A', to: 'X', amount: 100000, fee: 5000),
      );
      expect(updated.isOk, isTrue, reason: '$updated');
      expect(env.sharedDoc(sent.id)!['account_id'], 'pf:m1');
      expect(env.sideDoc(sent.id)!['fund_id'], 'A');
      expect(env.zoneDoc(feeId)!['account_id'], 'A');
      expect(env.balance('A'), 395000);
      expect(env.balance('X'), 1100000);

      final deleted = await env.useCases.deleteTransfer(
        snapshot: env.snapshot,
        transfer: env.stored(sent.id) as Transfer,
      );
      expect(deleted.isOk, isTrue, reason: '$deleted');
      expect(env.sharedDoc(sent.id)!['deleted_at'], isA<DateTime>());
      expect(env.zoneDoc(feeId)!['deleted_at'], isA<DateTime>());
      expect(
        env.zoneDoc(feeId)!['write_id'],
        env.sharedDoc(sent.id)!['write_id'],
      );
      expect(env.balance('A'), 500000);
      expect(env.balance('X'), 1000000);

      final restored = await env.useCases.restoreTransfer(
        snapshot: env.snapshot,
        transfer: env.stored(sent.id) as Transfer,
        now: DateTime.now().toUtc(),
      );
      expect(restored.isOk, isTrue, reason: '$restored');
      expect(env.sharedDoc(sent.id)!['deleted_at'], isNull);
      expect(env.sharedDoc(sent.id)!['account_id'], 'pf:m1');
      expect(env.zoneDoc(feeId)!['deleted_at'], isNull);
      expect(env.balance('A'), 395000);
      expect(env.balance('X'), 1100000);
    });
  });

  test('a transfer between two own funds stays whole in the private zone, '
      'with real IDs and no transfer side', () async {
    final moved = await env.recordedTransfer(
      _transferDraft(from: 'A', to: 'B', fee: 5000),
    );

    final doc = env.zoneDoc(moved.id)!;
    expect(doc['account_id'], 'A');
    expect(doc['to_account_id'], 'B');
    expect(env.sharedDoc(moved.id), isNull);
    expect(env.sideDoc(moved.id), isNull);
    expect(env.zoneDoc(transferFeeId(moved.id))!['account_id'], 'A');
    expect(env.balance('A'), 295000);
    expect(env.balance('B'), 200000);
  });

  group('a move between the shared book and an own fund (Story 6.5)', () {
    /// Expects [result] to be an [InvalidDataFailure] with nothing written
    /// since [writes] calls of the writer.
    void expectRefused(Result<Object?, Failure> result, int writes) {
      expect(result, isA<Err<Object?, Failure>>());
      expect(
        (result as Err<Object?, Failure>).error,
        isA<InvalidDataFailure>(),
      );
      expect(env.writer.calls, hasLength(writes));
    }

    /// Expects the document [doc] to be a `move_out` tombstone.
    void expectTombstone(Map<String, Object?>? doc) {
      expect(doc, isNotNull);
      expect(doc!['moved'], isTrue);
      expect(doc['write_op'], 'move_out');
      expect(doc['deleted_at'], doc['edited_at']);
      expect(doc.keys.toSet(), {
        'id',
        'kind',
        'created_by',
        'created_at',
        'moved',
        'deleted_at',
        'write_op',
        'write_id',
        'edited_at',
        'updated_by',
        'schema_version',
        'server_updated_at',
      });
    }

    test('an expense on a shared account moves to an own fund, back, and '
        'in again: create, then move_in over the tombstones', () async {
      final spent = await env.recorded(_draft(accountId: 'X'));
      expect(env.balance('X'), 950000);

      final moved = await env.useCases.update(
        snapshot: env.snapshot,
        before: spent,
        draft: _draft(),
      );
      expect(moved.isOk, isTrue, reason: '$moved');
      expectTombstone(env.sharedDoc(spent.id));
      expect(env.zoneDoc(spent.id)!['write_op'], 'create');
      expect(env.zoneDoc(spent.id)!['account_id'], 'A');
      expect(env.zoneDoc(spent.id)!['created_by'], 'u1');
      expect(env.snapshot.movedTransactionIds, contains(spent.id));
      expect(env.stored(spent.id), isA<Expense>());
      expect(env.balance('X'), 1000000);
      expect(env.balance('A'), 450000);
      // The entry of the move is in the zone, with where it came from.
      final entry = env.docsUnder('$_zone/history').single;
      expect(entry['write_op'], 'create');
      expect((entry['before']! as Map)['account_id'], 'X');
      expect((entry['after']! as Map)['account_id'], 'A');

      final back = await env.useCases.update(
        snapshot: env.snapshot,
        before: env.stored(spent.id),
        draft: _draft(accountId: 'X', amount: 60000),
      );
      expect(back.isOk, isTrue, reason: '$back');
      expect(env.sharedDoc(spent.id)!['write_op'], 'move_in');
      expect(env.sharedDoc(spent.id)!['amount'], 60000);
      expect(env.sharedDoc(spent.id)!.containsKey('moved'), isFalse);
      expectTombstone(env.zoneDoc(spent.id));
      expect(env.balance('X'), 940000);
      expect(env.balance('A'), 500000);
      // Into the shared book, the entry shows nothing of the private
      // version.
      final shared = env
          .docsUnder('$_shared/history')
          .where((doc) => doc['write_op'] == 'move_in')
          .single;
      expect(shared['before'], isNull);

      final again = await env.useCases.update(
        snapshot: env.snapshot,
        before: env.stored(spent.id),
        draft: _draft(),
      );
      expect(again.isOk, isTrue, reason: '$again');
      expect(env.zoneDoc(spent.id)!['write_op'], 'move_in');
      expectTombstone(env.sharedDoc(spent.id));
      expect(env.balance('A'), 450000);
    });

    test('a transfer between own funds with a fee moves into the shared '
        'book: the pf: side, a new transfer side and the fee in one '
        'batch', () async {
      final sent = await env.recordedTransfer(
        _transferDraft(from: 'A', to: 'B', fee: 5000),
      );
      final feeId = transferFeeId(sent.id);

      final moved = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: sent,
        draft: _transferDraft(from: 'X', to: 'B', fee: 5000),
      );
      expect(moved.isOk, isTrue, reason: '$moved');
      expect(env.writer.calls.last, hasLength(1));
      final shared = env.sharedDoc(sent.id)!;
      expect(shared['write_op'], 'create');
      expect(shared['account_id'], 'X');
      expect(shared['to_account_id'], 'pf:m1');
      expectTombstone(env.zoneDoc(sent.id));
      expect(env.sideDoc(sent.id)!['side'], 'dest');
      expect(env.sideDoc(sent.id)!['fund_id'], 'B');
      expect(env.sharedDoc(feeId)!['account_id'], 'X');
      expectTombstone(env.zoneDoc(feeId));
      expect(env.sideDoc(sent.id)!['write_id'], shared['write_id']);
      expect(env.sharedDoc(feeId)!['write_id'], shared['write_id']);
      expect(env.balance('X'), 795000);
      expect(env.balance('A'), 500000);
      expect(env.balance('B'), 200000);

      // Back between the own funds: the transfer and its fee over their
      // tombstones in the zone.
      final back = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: env.stored(sent.id) as Transfer,
        draft: _transferDraft(from: 'A', to: 'B', fee: 5000),
      );
      expect(back.isOk, isTrue, reason: '$back');
      // The server took the batch: the documents are as it wrote them.
      expect(env.zoneDoc(sent.id)!['write_op'], 'move_in');
      expect(env.zoneDoc(feeId)!['write_op'], 'move_in');
      expect(env.zoneDoc(feeId)!['account_id'], 'A');
      expectTombstone(env.sharedDoc(sent.id));
      expectTombstone(env.sharedDoc(feeId));
      expect(env.balance('X'), 1000000);
      expect(env.balance('A'), 295000);
      expect(env.balance('B'), 200000);
    });

    test('a transfer from an own fund to a shared account moves into the '
        'zone; its old transfer side and its fee stay', () async {
      final sent = await env.recordedTransfer(
        _transferDraft(from: 'A', to: 'X', fee: 5000),
      );
      final feeId = transferFeeId(sent.id);

      final moved = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: sent,
        draft: _transferDraft(from: 'A', to: 'B', fee: 5000),
      );
      expect(moved.isOk, isTrue, reason: '$moved');
      expect(env.zoneDoc(sent.id)!['write_op'], 'create');
      expect(env.zoneDoc(sent.id)!['to_account_id'], 'B');
      expectTombstone(env.sharedDoc(sent.id));
      expect(env.sideDoc(sent.id)!['side'], 'source');
      expect(env.sideDoc(sent.id)!['fund_id'], 'A');
      expect(env.zoneDoc(feeId)!['write_op'], 'update');
      expect(env.zoneDoc(feeId)!['account_id'], 'A');
      expect(env.balance('X'), 1000000);
      expect(env.balance('A'), 295000);
      expect(env.balance('B'), 200000);
    });

    test('back into the shared book on the other side of its transfer side: '
        'refused', () async {
      final sent = await env.recordedTransfer(
        _transferDraft(from: 'A', to: 'X'),
      );
      await env.pinned(sent.id);
      final moved = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: sent,
        draft: _transferDraft(from: 'A', to: 'B'),
      );
      expect(moved.isOk, isTrue, reason: '$moved');
      final writes = env.writer.calls.length;

      final result = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: env.stored(sent.id) as Transfer,
        draft: _transferDraft(from: 'X', to: 'A'),
      );

      expectRefused(result, writes);
      expect(env.zoneDoc(sent.id)!['to_account_id'], 'B');
    });

    test('back into the shared book on the same side, another fund: the '
        'transfer side is repinned in the batch', () async {
      final sent = await env.recordedTransfer(
        _transferDraft(from: 'A', to: 'X'),
      );
      await env.pinned(sent.id);
      await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: sent,
        draft: _transferDraft(from: 'A', to: 'B'),
      );

      final back = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: env.stored(sent.id) as Transfer,
        draft: _transferDraft(from: 'B', to: 'X'),
      );

      expect(back.isOk, isTrue, reason: '$back');
      expect(env.sharedDoc(sent.id)!['write_op'], 'move_in');
      expect(env.sideDoc(sent.id)!['write_op'], 'repin');
      expect(env.sideDoc(sent.id)!['fund_id'], 'B');
      expect(env.balance('B'), -200000);
      expect(env.balance('A'), 500000);
      expect(env.balance('X'), 1200000);
    });

    test('a transfer to an own fund moved to another own fund, or swapped, '
        'stays in the shared book: refused', () async {
      final received = await env.recordedTransfer(
        _transferDraft(from: 'X', to: 'A'),
      );
      final writes = env.writer.calls.length;

      expectRefused(
        await env.useCases.updateTransfer(
          snapshot: env.snapshot,
          before: received,
          draft: _transferDraft(from: 'X', to: 'B'),
        ),
        writes,
      );
      expectRefused(
        await env.useCases.updateTransfer(
          snapshot: env.snapshot,
          before: received,
          draft: _transferDraft(from: 'A', to: 'X'),
        ),
        writes,
      );
      expect(env.sideDoc(received.id)!['fund_id'], 'A');
      expect(env.sharedDoc(received.id)!['to_account_id'], 'pf:m1');
    });

    test('an expense another member created is not moved', () async {
      seedTransaction(
        env.server,
        expense(
          'tx-other',
          amount: vnd(40000),
          account: owned('X'),
          createdBy: 'u2',
        ),
        householdId: _scope.householdId,
      );
      await env.store.watch().firstWhere(
        (state) => state.snapshot.transaction('tx-other') != null,
      );
      final writes = env.writer.calls.length;

      final result = await env.useCases.update(
        snapshot: env.snapshot,
        before: env.stored('tx-other'),
        draft: _draft(amount: 40000),
      );

      expectRefused(result, writes);
      expect(env.sharedDoc('tx-other')!['account_id'], 'X');
      expect(env.zoneDoc('tx-other'), isNull);
    });
  });

  test('no income or expense in the shared book carries a pf: alias', () async {
    await env.recorded(_draft());
    await env.recorded(_draft(kind: TransactionKind.income, amount: 300000));
    await env.recorded(_draft(accountId: 'X'));
    await env.recordedTransfer(_transferDraft(from: 'A', to: 'X', fee: 5000));
    await env.recordedTransfer(_transferDraft(from: 'X', to: 'A', fee: 2000));
    await env.recordedTransfer(_transferDraft(from: 'A', to: 'B', fee: 1000));

    final shared = env.docsUnder('$_shared/transactions');
    expect(shared, isNotEmpty);
    for (final doc in shared) {
      if (doc['kind'] == 'transfer') continue;
      expect(
        '${doc['account_id']}',
        isNot(startsWith('pf:')),
        reason: '${doc['id']}',
      );
    }
  });
}
