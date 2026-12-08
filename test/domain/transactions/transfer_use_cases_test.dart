import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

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

/// The use cases on a memory backend, through the app's optimistic writer,
/// with the VND accounts "Techcombank" (2.000.000 + 3.300 + 1.000.000 to
/// start with), "MoMo", "Tiền mặt" and the shared fund "Quỹ chung"; the USD
/// account "Chase"; the hidden "Cũ" and the deleted "Xoá"; the expense
/// categories "Ăn uống", "Phí", the hidden "Quà"; the income "Lương".
final class _Env {
  new() {
    for (final item in [
      account('tcb', name: 'Techcombank', initialBalance: vnd(3003300)),
      account('momo', name: 'MoMo', type: AccountType.eWallet),
      account('cash', name: 'Tiền mặt', type: AccountType.cash),
      account('fund', name: 'Quỹ chung', type: AccountType.fund),
      account('usd', name: 'Chase', initialBalance: usd(0)),
      account('old', name: 'Cũ', hidden: true),
      account('gone', name: 'Xoá', deletedAt: DateTime.utc(2026)),
    ]) {
      seedAccount(server, item, householdId: _scope.householdId);
    }
    for (final item in [
      category('food', name: 'Ăn uống'),
      category('fees', name: 'Phí', sortOrder: 1),
      category('gift', name: 'Quà', sortOrder: 2, hidden: true),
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

  /// Waits until the store has read the server.
  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  Map<String, Object?>? doc(String id) =>
      server.document('households/h1/transactions/$id');

  /// The stored transaction [id], as the store has it.
  Transaction stored(String id) => snapshot.transaction(id)!;

  /// The balance of account [id] now.
  int balance(String id) => accountBalances(snapshot)[id]!.minor;

  Future<Result<Transfer, Failure>> record(TransferDraft draft) =>
      useCases.recordTransfer(snapshot: snapshot, draft: draft);

  /// Records [draft] and returns the transfer as stored.
  Future<Transfer> recorded(TransferDraft draft) async {
    final result = await record(draft);
    expect(result.isOk, isTrue, reason: '$result');
    return stored((result as Ok<Transfer, Failure>).value.id) as Transfer;
  }
}

TransferDraft _draft({
  Money? amount,
  String from = 'tcb',
  String to = 'momo',
  TransferFeeDraft? fee,
  String note = '',
  List<String> tags = const [],
  CalendarDay? occurredOn,
}) => TransferDraft(
  amount: amount ?? vnd(2000000),
  fromAccountId: from,
  to: AccountRef.owned(to),
  occurredOn: occurredOn ?? CalendarDay(2026, 11, 27),
  occurredAt: DateTime(2026, 11, 27, 9, 15),
  note: note,
  tags: tags,
  fee: fee,
);

TransferFeeDraft _fee([int minor = 3300, String categoryId = 'fees']) =>
    TransferFeeDraft(amount: vnd(minor), categoryId: categoryId);

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await env.loaded();
  });

  test('a transfer draft with origin copy is stored as a copy, its fee '
      'stays a fee (Story 11.1)', () async {
    final base = _draft(fee: _fee());
    final result = await env.record(
      TransferDraft(
        amount: base.amount,
        fromAccountId: base.fromAccountId,
        to: base.to,
        occurredOn: base.occurredOn,
        occurredAt: base.occurredAt,
        fee: base.fee,
        origin: TransactionOrigin.copy,
      ),
    );
    final id = (result as Ok<Transfer, Failure>).value.id;
    expect(env.doc(id)!['origin'], 'copy');
    expect(env.doc(transferFeeId(id))!['origin'], 'fee');
  });

  test('transferFeeId is the UUID v5 companion of the transfer, role '
      '"fee"', () {
    expect(transferFeeId('tx1'), companionId('tx1', 'fee'));
    expect(transferFeeId('tx1'), isNot(transferFeeId('tx2')));
    expect(
      transferFeeId('tx1'),
      matches(RegExp('^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-')),
    );
  });

  group('recordTransfer', () {
    test('with a fee (UJ-3): the transfer and the fee expense in one '
        'batch; the source loses amount and fee, the destination gets '
        'the amount', () async {
      final result = await env.record(
        _draft(fee: _fee(), note: ' Nạp ví ', tags: [' Tết ', '', 'Tết']),
      );

      final transfer = (result as Ok<Transfer, Failure>).value;
      expect(transfer.id, 'tx1');
      expect(transfer.createdBy, 'u1');
      final feeId = transferFeeId('tx1');
      final transferDoc = env.doc('tx1')!;
      final feeDoc = env.doc(feeId)!;
      expect(transferDoc['kind'], 'transfer');
      expect(transferDoc['amount'], 2000000);
      expect(transferDoc['currency'], 'VND');
      expect(transferDoc['account_id'], 'tcb');
      expect(transferDoc['to_account_id'], 'momo');
      expect(transferDoc['category_id'], isNull);
      expect(transferDoc['note'], 'Nạp ví');
      expect(transferDoc['tags'], ['Tết']);
      expect(transferDoc['occurred_on'], '2026-11-27');
      expect(transferDoc['origin'], 'normal');
      expect(feeDoc['id'], feeId);
      expect(feeDoc['kind'], 'expense');
      expect(feeDoc['amount'], 3300);
      expect(feeDoc['account_id'], 'tcb');
      expect(feeDoc['category_id'], 'fees');
      expect(feeDoc['origin'], 'fee');
      expect(feeDoc['fee_of'], 'tx1');
      expect(feeDoc['note'], '');
      expect(feeDoc['tags'], isEmpty);
      expect(feeDoc['occurred_on'], '2026-11-27');
      expect(feeDoc['occurred_at'], transferDoc['occurred_at']);
      expect(feeDoc['created_by'], 'u1');
      expect(feeDoc['write_id'], transferDoc['write_id']);
      expect(env.writer.calls.single.single.companions, hasLength(1));

      expect(env.balance('tcb'), 3003300 - 2003300);
      expect(env.balance('momo'), 2000000);
    });

    test('no fee: only the transfer, no companion', () async {
      await env.recorded(_draft());
      expect(env.doc('tx1')!['kind'], 'transfer');
      expect(env.doc(transferFeeId('tx1')), isNull);
      expect(env.writer.calls.single.single.companions, isEmpty);
      expect(env.balance('tcb'), 1003300);
      expect(env.balance('momo'), 2000000);
    });

    test('from a shared fund: the fee is an expense of the fund, which '
        'loses amount and fee', () async {
      await env.recorded(
        _draft(from: 'fund', to: 'cash', amount: vnd(500000), fee: _fee()),
      );
      expect(env.doc(transferFeeId('tx1'))!['account_id'], 'fund');
      expect(env.balance('fund'), -503300);
      expect(env.balance('cash'), 500000);
    });

    final invalid = <String, TransferDraft>{
      'the same account on both sides': _draft(to: 'tcb'),
      'zero': _draft(amount: vnd(0)),
      'a negative amount': _draft(amount: vnd(-1000)),
      'a hidden source': _draft(from: 'old'),
      'a hidden destination': _draft(to: 'old'),
      'a deleted source': _draft(from: 'gone'),
      'an unknown destination': _draft(to: 'nope'),
      'another currency than the accounts': _draft(amount: usd(1000)),
      'accounts in two currencies': _draft(to: 'usd'),
      'a zero fee': _draft(fee: _fee(0)),
      'a negative fee': _draft(fee: _fee(-3300)),
      'a fee in another currency': _draft(
        fee: TransferFeeDraft(amount: usd(100), categoryId: 'fees'),
      ),
      'a fee on an income category': _draft(fee: _fee(3300, 'salary')),
      'a fee on a hidden category': _draft(fee: _fee(3300, 'gift')),
      'a fee on an unknown category': _draft(fee: _fee(3300, 'nope')),
    };
    for (final MapEntry(key: name, value: draft) in invalid.entries) {
      test('$name: InvalidDataFailure, nothing written', () async {
        final result = await env.record(draft);
        expect(result, const Err<Transfer, Failure>(InvalidDataFailure()));
        expect(env.writer.calls, isEmpty);
        expect(env.doc('tx1'), isNull);
      });
    }
  });

  group('updateTransfer', () {
    test('a new source and fee: the transfer and the fee updated in one '
        'batch, the fee follows the source and the day', () async {
      final before = await env.recorded(_draft(fee: _fee()));
      final feeId = transferFeeId(before.id);

      final result = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: before,
        draft: _draft(
          from: 'cash',
          fee: _fee(5500),
          occurredOn: CalendarDay(2026, 11, 28),
        ),
      );

      expect(result.isOk, isTrue);
      final operation = env.writer.calls.last.single;
      expect(operation.primary.op, WriteOp.update);
      expect(operation.companions.single.op, WriteOp.update);
      final transferDoc = env.doc(before.id)!;
      final feeDoc = env.doc(feeId)!;
      expect(transferDoc['account_id'], 'cash');
      expect(transferDoc['occurred_on'], '2026-11-28');
      expect(transferDoc['created_by'], 'u1');
      expect(feeDoc['account_id'], 'cash');
      expect(feeDoc['amount'], 5500);
      expect(feeDoc['occurred_on'], '2026-11-28');
      expect(feeDoc['write_op'], 'update');
      expect(feeDoc['write_id'], transferDoc['write_id']);
      expect(env.balance('tcb'), 3003300);
      expect(env.balance('cash'), -2005500);
    });

    test('dropping the fee deletes it in the same batch', () async {
      final before = await env.recorded(_draft(fee: _fee()));
      final feeId = transferFeeId(before.id);
      await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: before,
        draft: _draft(),
      );
      final operation = env.writer.calls.last.single;
      expect(operation.companions.single.op, WriteOp.delete);
      expect(env.doc(feeId)!['deleted_at'], isA<DateTime>());
      expect(env.doc(feeId)!['write_id'], env.doc(before.id)!['write_id']);
      expect(env.balance('tcb'), 1003300);
    });

    test('adding a fee to a transfer that had none creates it in the same '
        'batch', () async {
      final before = await env.recorded(_draft());
      await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: before,
        draft: _draft(fee: _fee()),
      );
      final operation = env.writer.calls.last.single;
      expect(operation.companions.single.op, WriteOp.create);
      final feeDoc = env.doc(transferFeeId(before.id))!;
      expect(feeDoc['fee_of'], before.id);
      expect(feeDoc['write_id'], env.doc(before.id)!['write_id']);
    });

    test('a fee again after it was dropped: created again over the '
        'deleted fee, in the same batch', () async {
      final first = await env.recorded(_draft(fee: _fee()));
      await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: first,
        draft: _draft(),
      );
      final before = env.stored(first.id) as Transfer;
      expect(env.stored(transferFeeId(first.id)).deletedAt, isNotNull);

      final result = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: before,
        draft: _draft(fee: _fee()),
      );

      expect(result.isOk, isTrue);
      final companion =
          env.writer.calls.last.single.companions.single as TransactionChange;
      expect(companion.op, WriteOp.create);
      final fee = env.stored(transferFeeId(first.id)) as Expense;
      expect(fee.deletedAt, isNull);
      expect(fee.feeOf, first.id);
    });

    test('a side and the fee category it has now stay allowed once '
        'hidden', () async {
      final before = await env.recorded(_draft(fee: _fee()));
      seedAccount(
        env.server,
        account('tcb', name: 'Techcombank', hidden: true),
        householdId: 'h1',
      );
      seedCategory(
        env.server,
        category('fees', name: 'Phí', hidden: true),
        householdId: 'h1',
      );
      await Future<void>.delayed(Duration.zero);
      expect(env.snapshot.account('tcb')!.hidden, isTrue);

      final result = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: before,
        draft: _draft(amount: vnd(1000000), fee: _fee(2200)),
      );
      expect(result.isOk, isTrue);
      expect(env.doc(before.id)!['amount'], 1000000);
      // A hidden account it does not use now is still refused.
      final moved = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: env.stored(before.id) as Transfer,
        draft: _draft(to: 'old', fee: _fee(2200)),
      );
      expect(moved, const Err<Transfer, Failure>(InvalidDataFailure()));
    });

    test('the use case refuses what recordTransfer refuses, and a deleted '
        'transfer', () async {
      final before = await env.recorded(_draft());
      final writes = env.writer.calls.length;
      for (final draft in [
        _draft(to: 'tcb'),
        _draft(amount: vnd(0)),
        _draft(fee: _fee(-1)),
        _draft(fee: _fee(3300, 'gift')),
      ]) {
        final result = await env.useCases.updateTransfer(
          snapshot: env.snapshot,
          before: before,
          draft: draft,
        );
        expect(result, const Err<Transfer, Failure>(InvalidDataFailure()));
      }
      final deleted = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: before.copyWith(deletedAt: DateTime.utc(2026, 11, 30)),
        draft: _draft(),
      );
      expect(deleted, const Err<Transfer, Failure>(InvalidDataFailure()));
      expect(env.writer.calls, hasLength(writes));
    });
  });

  group('deleteTransfer and restoreTransfer', () {
    test('deleting deletes the live fee in the same batch; restoring brings '
        'both back in one batch', () async {
      final transfer = await env.recorded(_draft(fee: _fee()));
      final feeId = transferFeeId(transfer.id);

      final deleted = await env.useCases.deleteTransfer(
        snapshot: env.snapshot,
        transfer: transfer,
      );
      expect(deleted.isOk, isTrue);
      final operation = env.writer.calls.last.single;
      expect(operation.primary.op, WriteOp.delete);
      expect(operation.companions.single.op, WriteOp.delete);
      expect(env.doc(transfer.id)!['deleted_at'], isA<DateTime>());
      expect(
        env.doc(feeId)!['deleted_at'],
        env.doc(transfer.id)!['deleted_at'],
      );
      expect(env.doc(feeId)!['write_id'], env.doc(transfer.id)!['write_id']);
      expect(env.balance('tcb'), 3003300);
      expect(env.balance('momo'), 0);

      final restored = await env.useCases.restoreTransfer(
        snapshot: env.snapshot,
        transfer: env.stored(transfer.id) as Transfer,
        now: DateTime.now().toUtc(),
      );
      expect(restored.isOk, isTrue);
      final restore = env.writer.calls.last.single;
      expect(restore.primary.op, WriteOp.restore);
      expect(restore.companions.single.op, WriteOp.restore);
      expect(env.doc(transfer.id)!['deleted_at'], isNull);
      expect(env.doc(feeId)!['deleted_at'], isNull);
      expect(env.balance('tcb'), 1000000);
      expect(env.balance('momo'), 2000000);
    });

    test('a fee dropped by an earlier edit stays deleted on restore', () async {
      final first = await env.recorded(_draft(fee: _fee()));
      final feeId = transferFeeId(first.id);
      await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: first,
        draft: _draft(),
      );
      final edited = env.stored(first.id) as Transfer;
      await env.useCases.deleteTransfer(
        snapshot: env.snapshot,
        transfer: edited,
      );
      expect(env.writer.calls.last.single.companions, isEmpty);

      await env.useCases.restoreTransfer(
        snapshot: env.snapshot,
        transfer: env.stored(first.id) as Transfer,
        now: DateTime.now().toUtc(),
      );
      expect(env.writer.calls.last.single.companions, isEmpty);
      expect(env.doc(first.id)!['deleted_at'], isNull);
      expect(env.doc(feeId)!['deleted_at'], isA<DateTime>());
    });

    test('a transfer without a fee: one change each way; a deleted one '
        'cannot be deleted, a live one cannot be restored', () async {
      final transfer = await env.recorded(_draft());
      expect(
        await env.useCases.restoreTransfer(
          snapshot: env.snapshot,
          transfer: transfer,
          now: DateTime.now().toUtc(),
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      await env.useCases.deleteTransfer(
        snapshot: env.snapshot,
        transfer: transfer,
      );
      expect(env.writer.calls.last.single.companions, isEmpty);
      final deleted = env.stored(transfer.id) as Transfer;
      expect(
        await env.useCases.deleteTransfer(
          snapshot: env.snapshot,
          transfer: deleted,
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
    });
  });

  test('restoreTransfer after the 30 days: InvalidDataFailure, nothing '
      'written', () async {
    final transfer = await env.recorded(_draft(fee: _fee()));
    await env.useCases.deleteTransfer(
      snapshot: env.snapshot,
      transfer: transfer,
    );
    final deleted = env.stored(transfer.id) as Transfer;
    final writes = env.writer.calls.length;
    expect(
      await env.useCases.restoreTransfer(
        snapshot: env.snapshot,
        transfer: deleted,
        now: deleted.deletedAt!.add(const Duration(days: 30)),
      ),
      const Err<void, Failure>(InvalidDataFailure()),
    );
    expect(env.writer.calls, hasLength(writes));
    expect(env.doc(transfer.id)!['deleted_at'], isA<DateTime>());
  });

  group('defaultFeeCategoryId', () {
    LedgerSnapshot snapshotOf(List<Category> categories) =>
        LedgerSnapshot(categories: categories);

    test('the expense category named "Phí" (vi) or "Fee" (en), without '
        'regard to case or spaces', () {
      expect(
        defaultFeeCategoryId(
          snapshotOf([
            category('food', name: 'Ăn uống'),
            category('fees', name: 'Phí', sortOrder: 1),
          ]),
          subcategoriesEnabled: true,
        ),
        'fees',
      );
      expect(
        defaultFeeCategoryId(
          snapshotOf([
            category('food', name: 'Food'),
            category('fees', name: ' fee ', sortOrder: 1),
          ]),
          subcategoriesEnabled: true,
        ),
        'fees',
      );
    });

    test('the first in display order, a parent before its children', () {
      final snapshot = snapshotOf([
        category('bank', name: 'Ngân hàng'),
        category('bank-fee', name: 'Phí', parentId: 'bank'),
        category('fees', name: 'PHÍ', sortOrder: 1),
      ]);
      expect(
        defaultFeeCategoryId(snapshot, subcategoriesEnabled: true),
        'bank-fee',
      );
      // With subcategories off, only parents are offered.
      expect(
        defaultFeeCategoryId(snapshot, subcategoriesEnabled: false),
        'fees',
      );
    });

    test('none: hidden, renamed, an income category, or deleted', () {
      for (final categories in [
        [category('fees', name: 'Phí', hidden: true)],
        [category('fees', name: 'Phí ngân hàng')],
        [category('fees', name: 'Fee', kind: CategoryKind.income)],
        [category('fees', name: 'Phí', deletedAt: DateTime.utc(2026))],
        <Category>[],
      ]) {
        expect(
          defaultFeeCategoryId(
            snapshotOf(categories),
            subcategoriesEnabled: true,
          ),
          isNull,
          reason: '$categories',
        );
      }
    });
  });

  test('an edit into another currency drops the old rates of the transfer '
      'and its fee; one in the same currency keeps them', () async {
    seedAccount(
      env.server,
      account('usd2', name: 'Chase 2', initialBalance: usd(0)),
      householdId: 'h1',
    );
    final stored = (transfer(
      'tu',
      amount: usd(1000),
      from: owned('usd'),
      to: owned('usd2'),
    ) as Transfer).copyWith(fxToMain: '25000');
    final storedFee = (fee(
      transferFeeId('tu'),
      transferId: 'tu',
      amount: usd(100),
      account: owned('usd'),
    ) as Expense).copyWith(fxToMain: '25000');
    seedTransaction(env.server, stored, householdId: 'h1');
    seedTransaction(env.server, storedFee, householdId: 'h1');
    await env.store.watch().firstWhere(
      (state) => state.snapshot.transaction('tu') != null,
    );

    final same = await env.useCases.updateTransfer(
      snapshot: env.snapshot,
      before: env.stored('tu') as Transfer,
      draft: _draft(
        amount: usd(2000),
        from: 'usd',
        to: 'usd2',
        fee: TransferFeeDraft(amount: usd(200), categoryId: 'fees'),
      ),
    );
    expect(same.isOk, isTrue, reason: '$same');
    expect(env.doc('tu')!['fx_to_main'], '25000');
    expect(env.doc(transferFeeId('tu'))!['fx_to_main'], '25000');

    final moved = await env.useCases.updateTransfer(
      snapshot: env.snapshot,
      before: env.stored('tu') as Transfer,
      draft: _draft(fee: _fee()),
    );
    expect(moved.isOk, isTrue, reason: '$moved');
    expect(env.doc('tu')!['account_id'], 'tcb');
    expect(env.doc('tu')!['fx_to_main'], isNull);
    expect(env.doc(transferFeeId('tu'))!['fx_to_main'], isNull);
  });

  test('an AccountRef side stays as it was when the account does not '
      'change', () async {
    final before = await env.recorded(_draft());
    await env.useCases.updateTransfer(
      snapshot: env.snapshot,
      before: before,
      draft: _draft(note: 'sửa'),
    );
    final after = env.stored(before.id) as Transfer;
    expect(after.from, const AccountRef.owned('tcb'));
    expect(after.to, const AccountRef.owned('momo'));
    expect(after.note, 'sửa');
  });
  group('across currencies (Story 7.9)', () {
    TransferDraft cross({
      Money? amount,
      Money? toAmount,
      String from = 'tcb',
      String to = 'usd',
      Map<String, String> rates = const {'USD': '25000'},
      TransferFeeDraft? fee,
    }) => TransferDraft(
      amount: amount ?? vnd(2600000),
      fromAccountId: from,
      to: AccountRef.owned(to),
      occurredOn: CalendarDay(2026, 11, 27),
      occurredAt: DateTime(2026, 11, 27, 9, 15),
      toAmount: toAmount ?? usd(10000),
      mainCurrency: 'VND',
      rates: rates,
      fee: fee,
    );

    test('VND to USD: stores to_amount and the rate of the amounts, the '
        'balances follow each currency', () async {
      await env.recorded(cross(fee: _fee()));
      final doc = env.doc('tx1')!;
      expect(doc['amount'], 2600000);
      expect(doc['to_amount'], 10000);
      expect(doc['to_fx_to_main'], '26000');
      expect(doc['fx_to_main'], isNull);
      expect(env.doc(transferFeeId('tx1'))!['fx_to_main'], isNull);
      expect(env.balance('tcb'), 3003300 - 2603300);
      expect(env.balance('usd'), 10000);
    });

    test('USD to VND: the source rate is stored, the destination is the '
        'main currency', () async {
      await env.recorded(
        cross(
          amount: usd(10000),
          toAmount: vnd(2500000),
          from: 'usd',
          to: 'tcb',
          fee: TransferFeeDraft(amount: usd(100), categoryId: 'fees'),
        ),
      );
      final doc = env.doc('tx1')!;
      expect(doc['fx_to_main'], '25000');
      expect(doc['to_fx_to_main'], '1');
      expect(doc['to_amount'], 2500000);
      expect(env.doc(transferFeeId('tx1'))!['fx_to_main'], '25000');
    });

    test('a transfer inside one currency other than the main one takes the '
        'current rate', () async {
      seedAccount(
        env.server,
        account('usd2', name: 'Chase 2', initialBalance: usd(0)),
        householdId: 'h1',
      );
      await env.store.watch().firstWhere(
        (state) => state.snapshot.account('usd2') != null,
      );
      await env.recorded(
        TransferDraft(
          amount: usd(1000),
          fromAccountId: 'usd',
          to: const AccountRef.owned('usd2'),
          occurredOn: CalendarDay(2026, 11, 27),
          occurredAt: DateTime(2026, 11, 27, 9, 15),
          mainCurrency: 'VND',
          rates: const {'USD': '25000'},
        ),
      );
      expect(env.doc('tx1')!['fx_to_main'], '25000');
      expect(env.doc('tx1')!['to_amount'], isNull);
    });

    final invalid = <String, TransferDraft>{
      'a destination amount of 0': cross(toAmount: usd(0)),
      'a destination amount in the source currency': cross(toAmount: vnd(1000)),
      'a destination amount in another currency than the account': cross(
        toAmount: const Money(1000, 'EUR'),
      ),
      'a destination amount to an account in the same currency': cross(
        to: 'momo',
      ),
      'a source in a secondary currency without a current rate': cross(
        amount: usd(10000),
        toAmount: const Money(9000, 'EUR'),
        from: 'usd',
        to: 'momo',
        rates: const {},
      ),
    };
    for (final MapEntry(key: name, value: draft) in invalid.entries) {
      test('$name: InvalidDataFailure, nothing written', () async {
        final result = await env.record(draft);
        expect(result, const Err<Transfer, Failure>(InvalidDataFailure()));
        expect(env.writer.calls, isEmpty);
      });
    }

    test('two currencies without a destination amount, and to another '
        "member's private funds with one: refused", () async {
      expect(
        await env.record(_draft(to: 'usd')),
        const Err<Transfer, Failure>(InvalidDataFailure()),
      );
      final toMember = TransferDraft(
        amount: vnd(2600000),
        fromAccountId: 'tcb',
        to: const AccountRef.privateFundOf('m2'),
        occurredOn: CalendarDay(2026, 11, 27),
        occurredAt: DateTime(2026, 11, 27, 9, 15),
        toAmount: usd(10000),
        mainCurrency: 'VND',
      );
      expect(
        await env.record(toMember),
        const Err<Transfer, Failure>(InvalidDataFailure()),
      );
    });

    test('an edit changes the destination amount and the rates', () async {
      final before = await env.recorded(cross());
      final result = await env.useCases.updateTransfer(
        snapshot: env.snapshot,
        before: before,
        draft: cross(toAmount: usd(9800)),
      );
      expect(result.isOk, isTrue, reason: '$result');
      expect(env.doc('tx1')!['to_amount'], 9800);
      expect(env.doc('tx1')!['to_fx_to_main'], '26530.612244898');
    });
  });
}
