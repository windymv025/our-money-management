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
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

/// Counts the writes it passes on.
final class _CountingWriter implements LedgerWriter {
  new(this._inner);

  final LedgerWriter _inner;
  int writes = 0;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) {
    writes++;
    return _inner.write(operations);
  }
}

/// The use cases on a memory backend, through the app's optimistic writer,
/// with "Ví" (VND), "Chase" (USD), the hidden "Cũ", the deleted "Xoá";
/// the expense categories "Ăn uống" › "Đi chợ", the hidden "Quà" with its
/// child "Hoa", the deleted "Bỏ"; the income category "Lương".
final class _Env {
  new() {
    for (final item in accounts) {
      seedAccount(server, item, householdId: _scope.householdId);
    }
    final backend = MemoryLedgerBackend(server);
    store = LedgerStore(backend.source(_scope));
    writer = _CountingWriter(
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
  late final _CountingWriter writer;
  late final TransactionUseCases useCases;

  final List<Account> accounts = [
    account('vi', type: AccountType.cash),
    account('usd', initialBalance: usd(0)),
    account('old', hidden: true),
    account('gone', deletedAt: DateTime.utc(2026)),
  ];

  LedgerSnapshot get snapshot => LedgerSnapshot(
    accounts: accounts,
    categories: [
      category('food', name: 'Ăn uống'),
      category('market', name: 'Đi chợ', parentId: 'food'),
      category('gift', name: 'Quà', hidden: true),
      category('flowers', name: 'Hoa', parentId: 'gift'),
      category('dropped', deletedAt: DateTime.utc(2026)),
      category('salary', kind: CategoryKind.income),
    ],
  );

  /// Waits until the store has read the server.
  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  Map<String, Object?>? doc(String id) =>
      server.document('households/h1/transactions/$id');

  Future<Result<Transaction, Failure>> record(TransactionDraft draft) =>
      useCases.record(snapshot: snapshot, draft: draft);
}

TransactionDraft _draft({
  TransactionKind kind = TransactionKind.expense,
  Money? amount,
  String categoryId = 'food',
  String accountId = 'vi',
  String note = '',
  List<String> tags = const [],
}) => TransactionDraft(
  kind: kind,
  amount: amount ?? vnd(392000),
  categoryId: categoryId,
  accountId: accountId,
  occurredOn: CalendarDay(2026, 11, 30),
  occurredAt: DateTime(2026, 11, 30, 14, 32),
  note: note,
  tags: tags,
);

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await env.loaded();
  });

  group('RecordTransaction', () {
    test('records an expense: the document has its fields, the creator '
        'and the stamps of the writer', () async {
      final result = await env.record(
        _draft(note: '  Chợ sáng ', tags: [' du lịch ', '', 'Tết', 'du lịch']),
      );

      final transaction = (result as Ok<Transaction, Failure>).value;
      expect(transaction, isA<Expense>());
      expect(transaction.id, 'tx1');
      expect(transaction.createdBy, 'u1');
      expect(transaction.updatedBy, 'u1');
      final doc = env.doc('tx1')!;
      expect(doc['kind'], 'expense');
      expect(doc['amount'], 392000);
      expect(doc['currency'], 'VND');
      expect(doc['category_id'], 'food');
      expect(doc['account_id'], 'vi');
      expect(doc['occurred_on'], '2026-11-30');
      expect(doc['occurred_at'], DateTime(2026, 11, 30, 14, 32).toUtc());
      expect(doc['note'], 'Chợ sáng');
      expect(doc['tags'], ['du lịch', 'Tết']);
      expect(doc['origin'], 'normal');
      expect(doc['created_by'], 'u1');
      expect(doc['updated_by'], 'u1');
      expect(doc['write_op'], 'create');
    });

    test('records an income on a subcategory-free income category', () async {
      final result = await env.record(
        _draft(
          kind: TransactionKind.income,
          categoryId: 'salary',
          amount: vnd(5000000),
        ),
      );
      expect(result.isOk, isTrue);
      expect(env.doc('tx1')!['kind'], 'income');
      expect(env.doc('tx1')!['amount'], 5000000);
    });

    test('a negative amount (a refund) is kept as is', () async {
      final result = await env.record(_draft(amount: vnd(-25000)));
      expect(result.isOk, isTrue);
      expect(env.doc('tx1')!['amount'], -25000);
    });

    test('a subcategory and an account in another currency', () async {
      final result = await env.record(
        _draft(categoryId: 'market', accountId: 'usd', amount: usd(1550)),
      );
      expect(result.isOk, isTrue);
      expect(env.doc('tx1')!['category_id'], 'market');
      expect(env.doc('tx1')!['currency'], 'USD');
    });

    final invalid = <String, TransactionDraft>{
      'a transfer': _draft(kind: TransactionKind.transfer),
      'a hidden account': _draft(accountId: 'old'),
      'a deleted account': _draft(accountId: 'gone'),
      'an unknown account': _draft(accountId: 'nope'),
      'a category of the other kind': _draft(categoryId: 'salary'),
      'an income on an expense category': _draft(kind: TransactionKind.income),
      'a hidden category': _draft(categoryId: 'gift'),
      'a subcategory of a hidden parent': _draft(categoryId: 'flowers'),
      'a deleted category': _draft(categoryId: 'dropped'),
      'an unknown category': _draft(categoryId: 'nope'),
      'another currency than the account': _draft(amount: usd(1000)),
      'zero': _draft(amount: vnd(0)),
      'too large': _draft(amount: vnd(9007199254740992)),
    };
    for (final MapEntry(key: name, value: draft) in invalid.entries) {
      test('$name: InvalidDataFailure, nothing written', () async {
        final result = await env.record(draft);
        expect(result, const Err<Transaction, Failure>(InvalidDataFailure()));
        expect(env.writer.writes, 0);
        expect(env.doc('tx1'), isNull);
      });
    }
  });

  group('lastUsedAccountId', () {
    Transaction mine(
      String id, {
      required String account,
      required DateTime createdAt,
      String createdBy = 'u1',
      DateTime? deletedAt,
    }) => Transaction.expense(
      id: id,
      amount: vnd(1000),
      occurredOn: CalendarDay(2026, 11, 2),
      occurredAt: DateTime.utc(2026, 11, 2),
      account: AccountRef.owned(account),
      categoryId: 'food',
      createdBy: createdBy,
      createdAt: createdAt,
      updatedBy: createdBy,
      editedAt: createdAt,
      deletedAt: deletedAt,
    );

    final accounts = [
      account('vi'),
      account('bank'),
      account('old', hidden: true),
      account('gone', deletedAt: DateTime.utc(2026)),
    ];

    test('the account of the latest transaction of the user', () {
      final snapshot = LedgerSnapshot(
        accounts: accounts,
        transactions: [
          mine('a', account: 'vi', createdAt: DateTime.utc(2026, 11, 2)),
          mine('b', account: 'bank', createdAt: DateTime.utc(2026, 11, 3)),
          mine(
            'c',
            account: 'vi',
            createdAt: DateTime.utc(2026, 11, 5),
            createdBy: 'someone',
          ),
          mine(
            'd',
            account: 'vi',
            createdAt: DateTime.utc(2026, 11, 6),
            deletedAt: DateTime.utc(2026, 11, 7),
          ),
        ],
      );
      expect(lastUsedAccountId(snapshot, 'u1'), 'bank');
    });

    test('skips an account now hidden or deleted for the next one', () {
      final snapshot = LedgerSnapshot(
        accounts: accounts,
        transactions: [
          mine('a', account: 'vi', createdAt: DateTime.utc(2026, 11, 2)),
          mine('b', account: 'old', createdAt: DateTime.utc(2026, 11, 3)),
          mine('c', account: 'gone', createdAt: DateTime.utc(2026, 11, 4)),
        ],
      );
      expect(lastUsedAccountId(snapshot, 'u1'), 'vi');
    });

    test('the source of a transfer; ties go to the later moment', () {
      final created = DateTime.utc(2026, 11, 2);
      final snapshot = LedgerSnapshot(
        accounts: accounts,
        transactions: [
          mine('a', account: 'vi', createdAt: created),
          Transaction.transfer(
            id: 't',
            amount: vnd(1000),
            occurredOn: CalendarDay(2026, 11, 2),
            occurredAt: DateTime.utc(2026, 11, 2, 9),
            from: const AccountRef.owned('bank'),
            to: const AccountRef.owned('vi'),
            createdBy: 'u1',
            createdAt: created,
            updatedBy: 'u1',
            editedAt: created,
          ),
        ],
      );
      expect(lastUsedAccountId(snapshot, 'u1'), 'bank');
    });

    test('none: no transaction of the user, or no account left', () {
      expect(lastUsedAccountId(LedgerSnapshot(accounts: accounts), 'u1'), null);
      final snapshot = LedgerSnapshot(
        accounts: [account('old', hidden: true)],
        transactions: [
          mine('a', account: 'old', createdAt: DateTime.utc(2026, 11, 2)),
        ],
      );
      expect(lastUsedAccountId(snapshot, 'u1'), null);
    });
  });

  test('knownTags: live transactions only, each once, sorted without '
      'regard to case', () {
    final snapshot = LedgerSnapshot(
      transactions: [
        expense('a', amount: vnd(1), tags: ['Tết', 'cà phê']),
        expense('b', amount: vnd(1), tags: ['cà phê', 'Ăn sáng', 'an']),
        expense(
          'c',
          amount: vnd(1),
          tags: ['xoá'],
          deletedAt: DateTime.utc(2026),
        ),
      ],
    );
    expect(knownTags(snapshot), ['an', 'cà phê', 'Tết', 'Ăn sáng']);
  });

  test('normalizeTags trims, drops blanks and repeats, keeps the order', () {
    expect(normalizeTags([' b ', 'a', '', '  ', 'b', 'a ']), ['b', 'a']);
  });
}
