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
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/balance_adjustment.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

const String _goldCode = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';

final CalendarDay _today = CalendarDay(2026, 11, 25);
final DateTime _now = DateTime.utc(2026, 11, 25, 3, 15);

/// Keeps the changes of each write it passes on, in order.
final class _CountingWriter implements LedgerWriter {
  new(this._inner);

  final LedgerWriter _inner;
  final List<List<LedgerChange>> calls = [];

  int get writes => calls.length;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) {
    calls.add([for (final operation in operations) ...operation.changes]);
    return _inner.write(operations);
  }
}

/// [AdjustBalance] on a memory backend, through the app's optimistic
/// writer, with "Ví" (VND, 1.046.700 ₫ at the start), "Chase" (USD), the
/// debit card "Thẻ" on "Ví", the deleted "Xoá", and the income categories
/// "Lương" (order 0) and "Thưởng" (order 2).
final class _Env {
  new({List<Category> categories = const []}) {
    for (final item in accounts) {
      seedAccount(server, item, householdId: _scope.householdId);
    }
    seedPrivateAccount(
      server,
      fund,
      membershipId: _scope.membershipId,
      householdId: _scope.householdId,
    );
    for (final item in [..._categories, ...categories]) {
      seedCategory(server, item, householdId: _scope.householdId);
    }
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    writer = _CountingWriter(
      OptimisticLedgerWriter(
        backend.writer(_scope, (id) => store.current.snapshot.account(id)),
        store,
      ),
    );
    adjust = AdjustBalance(writer, newId: () => 'adj1');
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final _CountingWriter writer;
  late final AdjustBalance adjust;

  final List<Account> accounts = [
    account('vi', type: AccountType.cash, initialBalance: vnd(1046700)),
    account('usd', initialBalance: usd(0)),
    account('card', type: AccountType.debitCard, linkedAccountId: 'vi'),
    account('gone', deletedAt: DateTime.utc(2026)),
    account(
      'gold',
      type: AccountType.gold,
      initialBalance: const Money(1000, _goldCode),
    ),
  ];

  /// The private fund "Quỹ" of the scope's member, 400.000 ₫ at the
  /// start.
  final Account fund = account(
    'fund',
    type: AccountType.fund,
    initialBalance: vnd(400000),
    visibility: AccountVisibility.private(_scope.membershipId),
  );

  static final List<Category> _categories = [
    category('salary', kind: CategoryKind.income),
    category('bonus', kind: CategoryKind.income, sortOrder: 2),
  ];

  Future<LedgerSnapshot> loaded() async =>
      (await store.watch().firstWhere((state) => state.loaded)).snapshot;

  Future<Result<Transaction, Failure>> call(
    String accountId,
    Money actual, {
    bool canManageCategories = true,
    String? fxToMain,
    String? mainCurrency,
  }) async => await adjust(
    snapshot: await loaded(),
    householdId: _scope.householdId,
    accountId: accountId,
    actual: actual,
    today: _today,
    now: _now,
    categoryName: 'Điều chỉnh số dư',
    canManageCategories: canManageCategories,
    fxToMain: fxToMain,
    mainCurrency: mainCurrency,
  );

  Map<String, Object?>? categoryDoc(String id) =>
      server.document('households/h1/categories/$id');

  Money balanceOf(String id) {
    final snapshot = store.current.snapshot;
    return accountBalance(snapshot.account(id)!, snapshot);
  }
}

void main() {
  test('adjustmentCategoryId is fixed by household and kind', () {
    expect(
      adjustmentCategoryId('h1', CategoryKind.income),
      adjustmentCategoryId('h1', CategoryKind.income),
    );
    expect(
      adjustmentCategoryId('h1', CategoryKind.income),
      isNot(adjustmentCategoryId('h1', CategoryKind.expense)),
    );
    expect(
      adjustmentCategoryId('h1', CategoryKind.income),
      isNot(adjustmentCategoryId('h2', CategoryKind.income)),
    );
  });

  test('adjustmentDifference: the entered balance minus the balance', () {
    final wallet = account('vi', initialBalance: vnd(1046700));
    final snapshot = LedgerSnapshot(accounts: [wallet]);

    expect(adjustmentDifference(snapshot, wallet, vnd(1100000)), vnd(53300));
    expect(adjustmentDifference(snapshot, wallet, vnd(-20000)), vnd(-1066700));
    expect(adjustmentDifference(snapshot, wallet, usd(100)), isNull);
  });

  test(
    'up: the hidden income category, then the income, in two writes',
    () async {
      final env = _Env();

      final result = await env('vi', vnd(1100000));

      expect(result.isOk, isTrue, reason: '$result');
      final written = (result as Ok<Transaction, Failure>).value;
      final categoryId = adjustmentCategoryId('h1', CategoryKind.income);
      // Apart, so a category another device created at the same time never
      // takes the transaction down with its refused batch.
      expect(env.writer.writes, 2);
      expect(env.writer.calls[0].single, isA<CategoryChange>());
      expect(env.writer.calls[0].single.op, WriteOp.create);
      expect(env.writer.calls[0].single.id, categoryId);
      expect(env.writer.calls[1].single, isA<TransactionChange>());
      expect(env.writer.calls[1].single.id, 'adj1');
      expect(written, isA<Income>());
      expect(written.id, 'adj1');
      expect(written.amount, vnd(53300));
      expect(written.origin, TransactionOrigin.adjustment);
      expect(written.occurredOn, _today);
      expect(written.occurredAt, _now);
      expect(written.note, '');
      expect(written.tags, isEmpty);
      expect((written as Income).account, const AccountRef.owned('vi'));
      expect(written.categoryId, categoryId);
      final stored = env.store.current.snapshot.category(categoryId)!;
      expect(stored.name, 'Điều chỉnh số dư');
      expect(stored.kind, CategoryKind.income);
      expect(stored.hidden, isTrue);
      expect(stored.parentId, isNull);
      expect(stored.sortOrder, 3);
      expect(env.categoryDoc(categoryId), isNotNull);
      expect(env.balanceOf('vi'), vnd(1100000));
    },
  );

  test('down below zero: an expense of the difference', () async {
    final env = _Env();

    final result = await env('vi', vnd(-20000));

    final written = (result as Ok<Transaction, Failure>).value;
    expect(written, isA<Expense>());
    expect(written.amount, vnd(1066700));
    expect(written.origin, TransactionOrigin.adjustment);
    expect(
      (written as Expense).categoryId,
      adjustmentCategoryId('h1', CategoryKind.expense),
    );
    final stored = env.store.current.snapshot.category(written.categoryId)!;
    expect(stored.kind, CategoryKind.expense);
    expect(stored.sortOrder, 0);
    expect(env.balanceOf('vi'), vnd(-20000));
  });

  test('a live adjustment category is used as it is', () async {
    final id = adjustmentCategoryId('h1', CategoryKind.expense);
    final env = _Env(categories: [category(id, name: 'Renamed')]);

    final result = await env('vi', vnd(1000000));

    expect(result.isOk, isTrue);
    expect(env.writer.writes, 1);
    final stored = env.store.current.snapshot.category(id)!;
    expect(stored.name, 'Renamed');
    expect(stored.hidden, isFalse);
    expect(env.balanceOf('vi'), vnd(1000000));
  });

  test('a deleted adjustment category is restored with its ID', () async {
    final id = adjustmentCategoryId('h1', CategoryKind.expense);
    final env = _Env(
      categories: [
        category(
          id,
          hidden: true,
          deletedAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
        ),
      ],
    );

    final result = await env('vi', vnd(1000000));

    expect(result.isOk, isTrue, reason: '$result');
    expect(env.writer.writes, 2);
    expect(env.writer.calls[0].single.op, WriteOp.restore);
    expect(env.writer.calls[0].single.id, id);
    expect(env.writer.calls[1].single, isA<TransactionChange>());
    expect(env.store.current.snapshot.category(id)!.deletedAt, isNull);
    expect(env.categoryDoc(id)!['deleted_at'], isNull);
    final written = (result as Ok<Transaction, Failure>).value as Expense;
    expect(written.categoryId, id);
  });

  group('without the right to manage categories (an editor)', () {
    test('a missing category is not created: one write, the transaction '
        'only, with the fixed category ID', () async {
      final env = _Env();
      final categoryId = adjustmentCategoryId('h1', CategoryKind.income);

      final result = await env('vi', vnd(1100000), canManageCategories: false);

      expect(result.isOk, isTrue, reason: '$result');
      expect(env.writer.writes, 1);
      final change = env.writer.calls.single.single;
      expect(change, isA<TransactionChange>());
      expect(change.id, 'adj1');
      final written = (result as Ok<Transaction, Failure>).value as Income;
      expect(written.categoryId, categoryId);
      expect(written.origin, TransactionOrigin.adjustment);
      expect(env.store.current.snapshot.category(categoryId), isNull);
      expect(env.categoryDoc(categoryId), isNull);
      expect(env.balanceOf('vi'), vnd(1100000));
    });

    test('a deleted category is not restored', () async {
      final id = adjustmentCategoryId('h1', CategoryKind.expense);
      final deletedAt = DateTime.now().toUtc().subtract(
        const Duration(days: 1),
      );
      final env = _Env(
        categories: [category(id, hidden: true, deletedAt: deletedAt)],
      );

      final result = await env('vi', vnd(1000000), canManageCategories: false);

      expect(result.isOk, isTrue, reason: '$result');
      expect(env.writer.writes, 1);
      expect(env.writer.calls.single.single, isA<TransactionChange>());
      expect(env.store.current.snapshot.category(id)!.deletedAt, isNotNull);
      expect(env.categoryDoc(id)!['deleted_at'], isNotNull);
      final written = (result as Ok<Transaction, Failure>).value as Expense;
      expect(written.categoryId, id);
      expect(written.origin, TransactionOrigin.adjustment);
    });

    test('their own private fund: one batch, an income in their private '
        'zone, and the balance is the one entered', () async {
      final env = _Env();

      final result = await env('fund', vnd(600000), canManageCategories: false);

      expect(result.isOk, isTrue, reason: '$result');
      expect(env.writer.writes, 1);
      expect(env.writer.calls.single.single, isA<TransactionChange>());
      final written = (result as Ok<Transaction, Failure>).value as Income;
      expect(written.amount, vnd(200000));
      expect(written.origin, TransactionOrigin.adjustment);
      expect(written.account, const AccountRef.owned('fund'));
      expect(
        written.categoryId,
        adjustmentCategoryId('h1', CategoryKind.income),
      );
      const path = 'households/h1/private/m1/transactions/adj1';
      expect(env.server.document(path), isNotNull);
      expect(env.server.document(path)!['origin'], 'adjustment');
      expect(env.server.document(path)!['account_id'], 'fund');
      expect(env.server.document('households/h1/transactions/adj1'), isNull);
      expect(
        env.categoryDoc(adjustmentCategoryId('h1', CategoryKind.income)),
        isNull,
      );
      expect(env.balanceOf('fund'), vnd(600000));
    });
  });

  test('nothing is written when the balance already matches', () async {
    final env = _Env();

    final result = await env('vi', vnd(1046700));

    expect(result, const Err<Transaction, Failure>(InvalidDataFailure()));
    expect(env.writer.writes, 0);
  });

  test('nothing is written for a debit card, a deleted or missing account, '
      'another currency or a difference beyond the limit', () async {
    final env = _Env();

    for (final (accountId, actual) in [
      ('card', vnd(1000)),
      ('gone', vnd(1000)),
      ('missing', vnd(1000)),
      ('vi', usd(1000)),
      ('usd', vnd(1000)),
      ('vi', vnd(-maxMinorAmount)),
    ]) {
      final result = await env(accountId, actual);
      expect(
        result,
        const Err<Transaction, Failure>(InvalidDataFailure()),
        reason: '$accountId $actual',
      );
    }
    expect(env.writer.writes, 0);
  });

  test('a gold account: the adjustment carries the price; no price is '
      'refused and writes nothing; the main currency needs none', () async {
    final env = _Env();
    final refused = await env(
      'gold',
      const Money(1250, _goldCode),
      mainCurrency: 'VND',
    );
    expect(refused, const Err<Transaction, Failure>(InvalidDataFailure()));
    expect(
      await env(
        'gold',
        const Money(1250, _goldCode),
        mainCurrency: 'VND',
        fxToMain: 'abc',
      ),
      const Err<Transaction, Failure>(InvalidDataFailure()),
    );
    expect(env.writer.writes, 0);

    final result = await env(
      'gold',
      const Money(1250, _goldCode),
      mainCurrency: 'VND',
      fxToMain: '8520000',
    );
    final written = (result as Ok<Transaction, Failure>).value as Income;
    expect(written.amount, const Money(250, _goldCode));
    expect(written.fxToMain, '8520000');

    final main = await env('vi', vnd(1100000), mainCurrency: 'VND');
    expect(
      ((main as Ok<Transaction, Failure>).value as Income).fxToMain,
      isNull,
    );
  });
}
