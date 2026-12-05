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

// Story 6.2: income, expenses and transfers on the private funds of the
// signed-in member, through the use cases, on the memory backend.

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
    useCases = TransactionUseCases(writer, newId: () => 'tx${++count}');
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

  group('an edit that would change the zone', () {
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

    test('an expense on a shared account moved to an own fund', () async {
      final spent = await env.recorded(_draft(accountId: 'X'));
      final writes = env.writer.calls.length;

      final result = await env.useCases.update(
        snapshot: env.snapshot,
        before: spent,
        draft: _draft(),
      );

      expectRefused(result, writes);
      expect(env.sharedDoc(spent.id)!['account_id'], 'X');
      expect(env.zoneDoc(spent.id), isNull);
    });

    test('an expense on an own fund moved to a shared account', () async {
      final spent = await env.recorded(_draft());
      final writes = env.writer.calls.length;

      final result = await env.useCases.update(
        snapshot: env.snapshot,
        before: spent,
        draft: _draft(accountId: 'X'),
      );

      expectRefused(result, writes);
      expect(env.zoneDoc(spent.id)!['account_id'], 'A');
      expect(env.sharedDoc(spent.id), isNull);
    });

    test('a transfer to an own fund moved to another own fund', () async {
      final received = await env.recordedTransfer(
        _transferDraft(from: 'X', to: 'A'),
      );
      final writes = env.writer.calls.length;

      final result = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: received,
        draft: _transferDraft(from: 'X', to: 'B'),
      );

      expectRefused(result, writes);
      expect(env.sideDoc(received.id)!['fund_id'], 'A');
    });

    test('a transfer to an own fund swapped', () async {
      final received = await env.recordedTransfer(
        _transferDraft(from: 'X', to: 'A'),
      );
      final writes = env.writer.calls.length;

      final result = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: received,
        draft: _transferDraft(from: 'A', to: 'X'),
      );

      expectRefused(result, writes);
      expect(env.sharedDoc(received.id)!['to_account_id'], 'pf:m1');
      expect(env.sideDoc(received.id)!['side'], 'dest');
    });

    test('a transfer between own funds moved to a shared account', () async {
      final moved = await env.recordedTransfer(
        _transferDraft(from: 'A', to: 'B'),
      );
      final writes = env.writer.calls.length;

      final result = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: moved,
        draft: _transferDraft(from: 'A', to: 'X'),
      );

      expectRefused(result, writes);
      expect(env.zoneDoc(moved.id)!['to_account_id'], 'B');
      expect(env.sharedDoc(moved.id), isNull);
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
