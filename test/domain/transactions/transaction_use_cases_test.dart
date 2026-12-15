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
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/trash.dart';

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
    // Every write a millisecond later than the one before, so an edit right
    // after a create is newer, as on a real device.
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
    account('visa', type: AccountType.creditCard, statementDay: 20, dueDay: 5),
    account('visa-open', type: AccountType.creditCard),
    account(
      'mine-card',
      type: AccountType.creditCard,
      statementDay: 20,
      dueDay: 5,
      visibility: const AccountVisibility.private('m1'),
    ),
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

  /// The stored transaction [id], as the store has it.
  Transaction stored(String id) => store.current.snapshot.transaction(id)!;

  /// Records [draft] and returns the transaction as stored.
  Future<Transaction> recorded(TransactionDraft draft) async {
    final result = await record(draft);
    expect(result.isOk, isTrue, reason: '$result');
    return stored((result as Ok<Transaction, Failure>).value.id);
  }

  /// Puts [transaction] on the server as another device wrote it, and
  /// waits until the store has it.
  Future<Transaction> seeded(Transaction transaction) async {
    seedTransaction(server, transaction, householdId: _scope.householdId);
    await store.watch().firstWhere(
      (state) => state.snapshot.transaction(transaction.id) != null,
    );
    return stored(transaction.id);
  }

  Future<Result<Transaction, Failure>> update(
    Transaction before,
    TransactionDraft draft,
  ) => useCases.update(snapshot: snapshot, before: before, draft: draft);
}

TransactionDraft _draft({
  TransactionKind kind = TransactionKind.expense,
  Money? amount,
  String categoryId = 'food',
  String accountId = 'vi',
  String note = '',
  List<String> tags = const [],
  String? mainCurrency,
  Map<String, String> rates = const {},
  String? fxToMain,
  String? eventId,
}) => TransactionDraft(
  kind: kind,
  amount: amount ?? vnd(392000),
  categoryId: categoryId,
  accountId: accountId,
  occurredOn: CalendarDay(2026, 11, 30),
  occurredAt: DateTime(2026, 11, 30, 14, 32),
  note: note,
  tags: tags,
  mainCurrency: mainCurrency,
  rates: rates,
  fxToMain: fxToMain,
  eventId: eventId,
);

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await env.loaded();
  });

  group('the event link (Story 15.3)', () {
    test('records an expense and an income with their event_id', () async {
      final expense = await env.record(_draft(eventId: 'ev-1'));
      final income = await env.record(
        _draft(
          kind: TransactionKind.income,
          categoryId: 'salary',
          eventId: 'ev-1',
        ),
      );

      expect(expense.isOk && income.isOk, isTrue);
      expect(env.doc('tx1')!['event_id'], 'ev-1');
      expect(env.doc('tx2')!['event_id'], 'ev-1');
    });

    test('a record without an event has none', () async {
      await env.record(_draft());
      expect(env.doc('tx1')!['event_id'], isNull);
    });

    test('an edit keeps the event, changes it and takes it off', () async {
      final before = await env.recorded(_draft(eventId: 'ev-1'));

      final kept = await env.update(before, _draft(eventId: 'ev-1', note: 'a'));
      expect(env.doc('tx1')!['event_id'], 'ev-1');

      final moved = await env.update(
        (kept as Ok<Transaction, Failure>).value,
        _draft(eventId: 'ev-2', note: 'b'),
      );
      expect(env.doc('tx1')!['event_id'], 'ev-2');

      final cleared = await env.update(
        (moved as Ok<Transaction, Failure>).value,
        _draft(note: 'c'),
      );
      expect(cleared.isOk, isTrue);
      expect(env.doc('tx1')!['event_id'], isNull);
    });

    test('an event ID that is empty or too long is refused', () async {
      final empty = await env.record(_draft(eventId: ''));
      final long = await env.record(_draft(eventId: 'x' * 37));

      expect(empty, const Err<Transaction, Failure>(InvalidDataFailure()));
      expect(long, const Err<Transaction, Failure>(InvalidDataFailure()));
    });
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

    test('a draft with origin copy is stored as a copy (Story 11.1)', () async {
      final base = _draft();
      final result = await env.record(
        TransactionDraft(
          kind: base.kind,
          amount: base.amount,
          categoryId: base.categoryId,
          accountId: base.accountId,
          occurredOn: base.occurredOn,
          occurredAt: base.occurredAt,
          origin: TransactionOrigin.copy,
        ),
      );
      expect(result.isOk, isTrue);
      expect(env.doc('tx1')!['origin'], 'copy');
      expect(env.doc('tx1')!['kind'], 'expense');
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

  group('RecordTransaction in a secondary currency (Story 7.9)', () {
    TransactionDraft usdDraft({String? fxToMain, Map<String, String>? rates}) =>
        _draft(
          categoryId: 'market',
          accountId: 'usd',
          amount: usd(1050),
          mainCurrency: 'VND',
          rates: rates ?? const {'USD': '25000'},
          fxToMain: fxToMain,
        );

    test('takes the current rate when none is typed', () async {
      await env.recorded(usdDraft());
      expect(env.doc('tx1')!['fx_to_main'], '25000');
      expect(env.doc('tx1')!['amount'], 1050);
    });

    test('takes the rate typed for this transaction', () async {
      await env.recorded(usdDraft(fxToMain: '25500.50'));
      expect(env.doc('tx1')!['fx_to_main'], '25500.5');
    });

    test('an account in the main currency stores no rate', () async {
      await env.recorded(
        _draft(mainCurrency: 'VND', rates: const {'USD': '25000'}),
      );
      expect(env.doc('tx1')!['fx_to_main'], isNull);
    });

    test('no valid rate: InvalidDataFailure, nothing written', () async {
      for (final draft in [
        usdDraft(rates: const {}),
        usdDraft(fxToMain: '0'),
        usdDraft(fxToMain: 'abc'),
      ]) {
        final result = await env.record(draft);
        expect(result, const Err<Transaction, Failure>(InvalidDataFailure()));
      }
      expect(env.doc('tx1'), isNull);
    });

    test('an edit changes the rate; without one it keeps the stored '
        'rate', () async {
      final before = await env.recorded(usdDraft());
      final changed = await env.update(before, usdDraft(fxToMain: '26000'));
      expect((changed as Ok<Transaction, Failure>).value.fxToMain, '26000');
      final kept = await env.update(
        env.stored('tx1'),
        usdDraft(rates: const {'USD': '27000'}),
      );
      expect((kept as Ok<Transaction, Failure>).value.fxToMain, '26000');
    });
  });

  group('confirming an AI proposal (Story 14.4)', () {
    /// The history entries of [id] once the store has read them.
    Future<List<HistoryEntry>> historyOf(String id) async {
      final state = await env.store.watch().firstWhere(
        (state) => state.snapshot.historyOf(id).isNotEmpty,
      );
      return state.snapshot.historyOf(id);
    }

    test(
      'a draft with origin ai and a proposal ID is stored with both',
      () async {
        final base = _draft();
        final result = await env.record(
          TransactionDraft(
            kind: base.kind,
            amount: base.amount,
            categoryId: base.categoryId,
            accountId: base.accountId,
            occurredOn: base.occurredOn,
            occurredAt: base.occurredAt,
            origin: TransactionOrigin.ai,
            proposalId: 'p1',
          ),
        );
        expect(result.isOk, isTrue);
        expect(env.doc('tx1')!['origin'], 'ai');
        expect(env.doc('tx1')!['proposal_id'], 'p1');
        expect(env.stored('tx1').proposalId, 'p1');
      },
    );

    test('an edit with via keeps it in its history entry', () async {
      final before = await env.recorded(_draft());
      final result = await env.useCases.update(
        snapshot: env.snapshot,
        before: before,
        draft: _draft(note: 'Qua AI'),
        via: 'ai',
      );
      expect(result.isOk, isTrue);
      final entries = await historyOf('tx1');
      expect(entries, hasLength(1));
      expect(entries.single.via, 'ai');
      expect(entries.single.op, WriteOp.update);
    });

    test('a delete with via keeps it in its history entry', () async {
      final before = await env.recorded(_draft());
      final result = await env.useCases.delete(
        snapshot: env.snapshot,
        transaction: before,
        via: 'ai',
      );
      expect(result.isOk, isTrue);
      final entries = await historyOf('tx1');
      expect(entries.single.via, 'ai');
      expect(entries.single.op, WriteOp.delete);
    });

    test('an edit without via has none', () async {
      final before = await env.recorded(_draft());
      await env.update(before, _draft(note: 'Tay'));
      expect((await historyOf('tx1')).single.via, isNull);
    });
  });

  group('RecordTransaction with an installment (Story 7.3)', () {
    TransactionDraft cardDraft({
      int? months = 6,
      Money? amount,
      String accountId = 'visa',
      TransactionKind kind = TransactionKind.expense,
      CalendarDay? on,
    }) => TransactionDraft(
      kind: kind,
      amount: amount ?? vnd(12000000),
      categoryId: kind == TransactionKind.income ? 'salary' : 'food',
      accountId: accountId,
      occurredOn: on ?? CalendarDay(2027, 3, 15),
      occurredAt: DateTime(2027, 3, 15, 9),
      installmentCount: months,
    );

    Map<String, Object?>? planDoc(String id) =>
        env.server.document('households/h1/installment_plans/$id');

    test('writes the expense for the full amount and one plan in the same '
        'batch, no transaction per part', () async {
      final result = await env.record(cardDraft());
      expect(result.isOk, isTrue, reason: '$result');
      final expense = (result as Ok<Transaction, Failure>).value;
      expect(env.writer.writes, 1);
      expect(env.doc(expense.id)!['amount'], 12000000);
      final transactions = env.server.paths.where(
        (path) => path.contains('/transactions/'),
      );
      expect(transactions, hasLength(1));
      final plans = env.server.paths.where(
        (path) => path.contains('/installment_plans/'),
      );
      expect(plans, hasLength(1));
      final doc = env.server.document(plans.single)!;
      expect(doc['transaction_id'], expense.id);
      expect(doc['card_account_id'], 'visa');
      expect(doc['n'], 6);
      expect(doc['part_amount'], 2000000);
      expect(doc['currency'], 'VND');
      // 15/3 is in the cycle closing 20/3.
      expect(doc['start_cycle'], '2027-03-20');
      // The expense and the plan share one write.
      expect(doc['write_id'], env.doc(expense.id)!['write_id']);
      final plan = env.store.current.snapshot.planOfTransaction(expense.id);
      expect(plan, isNotNull);
      expect(plan!.n, 6);
    });

    test('a purchase after the closing day starts in the next cycle', () async {
      final result = await env.record(cardDraft(on: CalendarDay(2027, 3, 21)));
      expect(result.isOk, isTrue);
      final plan = env.store.current.snapshot.installmentPlans.single;
      expect(plan.startCycle, CalendarDay(2027, 4, 20));
    });

    test('the remainder is not stored: the part is the total divided by n, '
        'rounded down', () async {
      final result = await env.record(
        cardDraft(months: 3, amount: vnd(10000000)),
      );
      expect(result.isOk, isTrue);
      final plan = env.store.current.snapshot.installmentPlans.single;
      expect(plan.partAmount, vnd(3333333));
    });

    test('without a count the card expense has no plan', () async {
      final result = await env.record(cardDraft(months: null));
      expect(result.isOk, isTrue);
      expect(env.store.current.snapshot.installmentPlans, isEmpty);
    });

    test('an expense with a plan keeps its card, amount and day; a note or '
        'category edit is fine', () async {
      final expense =
          (await env.record(cardDraft()) as Ok<Transaction, Failure>).value;
      await env.store.watch().firstWhere(
        (state) => state.snapshot.planOfTransaction(expense.id) != null,
      );
      Future<Result<Transaction, Failure>> update(
        Transaction before,
        TransactionDraft draft,
      ) => env.useCases.update(
        snapshot: env.store.current.snapshot,
        before: before,
        draft: draft,
      );
      for (final moved in [
        cardDraft(amount: vnd(9000000)),
        cardDraft(on: CalendarDay(2027, 4, 2)),
        cardDraft(accountId: 'vi'),
      ]) {
        expect(
          await update(expense, moved),
          const Err<Transaction, Failure>(InvalidDataFailure()),
        );
      }
      final edited = await update(expense, cardDraft());
      expect(edited.isOk, isTrue, reason: '$edited');
    });

    final invalid = <String, TransactionDraft>{
      'fewer than 2 months': cardDraft(months: 1),
      'more than 60 months': cardDraft(months: 61),
      'a negative count': cardDraft(months: -3),
      'an account that is not a card': cardDraft(accountId: 'vi'),
      'a card without a statement day': cardDraft(accountId: 'visa-open'),
      'a private card': cardDraft(accountId: 'mine-card'),
      'an income': cardDraft(kind: TransactionKind.income),
      'a refund (negative amount)': cardDraft(amount: vnd(-1000)),
    };
    for (final MapEntry(key: name, value: draft) in invalid.entries) {
      test('$name: InvalidDataFailure, nothing written', () async {
        final result = await env.record(draft);
        expect(result, const Err<Transaction, Failure>(InvalidDataFailure()));
        expect(env.writer.writes, 0);
        expect(env.doc('tx1'), isNull);
        expect(planDoc('tx2'), isNull);
        expect(env.store.current.snapshot.installmentPlans, isEmpty);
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

  group('UpdateTransaction', () {
    test('edits an expense: an update with the new values; the ID, kind, '
        'creator and creation time stay', () async {
      final before = await env.recorded(_draft(note: 'Đi chợ'));
      final writes = env.writer.writes;

      final result = await env.update(
        before,
        _draft(
          amount: vnd(400000),
          categoryId: 'market',
          note: '  Chợ sáng ',
          tags: [' Tết ', 'Tết', ''],
        ),
      );

      final after = (result as Ok<Transaction, Failure>).value;
      expect(env.writer.writes, writes + 1);
      expect(after.id, before.id);
      expect(after, isA<Expense>());
      final doc = env.doc(before.id)!;
      expect(doc['write_op'], 'update');
      expect(doc['kind'], 'expense');
      expect(doc['amount'], 400000);
      expect(doc['category_id'], 'market');
      expect(doc['note'], 'Chợ sáng');
      expect(doc['tags'], ['Tết']);
      expect(doc['updated_by'], 'u1');
      expect(doc['created_by'], before.createdBy);
      expect(doc['created_at'], before.createdAt);
      final stored = env.stored(before.id);
      expect(stored.createdAt, before.createdAt);
      expect(stored.editedAt.isAfter(before.editedAt), isTrue);
    });

    test('the day and moment are written as the draft has them', () async {
      final before = await env.recorded(_draft());
      final result = await env.update(
        before,
        TransactionDraft(
          kind: TransactionKind.expense,
          amount: vnd(392000),
          categoryId: 'food',
          accountId: 'vi',
          occurredOn: CalendarDay(2026, 11, 24),
          occurredAt: DateTime.utc(2026, 11, 24, 17, 30),
        ),
      );
      expect(result.isOk, isTrue);
      expect(env.doc(before.id)!['occurred_on'], '2026-11-24');
      expect(
        env.doc(before.id)!['occurred_at'],
        DateTime.utc(2026, 11, 24, 17, 30),
      );
    });

    test('an edit may not keep a deleted category nobody took over '
        '(Story 3.18)', () async {
      final before = await env.seeded(
        expense(
          'd1',
          amount: vnd(50000),
          account: owned('vi'),
          categoryId: 'dropped',
        ),
      );
      final writes = env.writer.writes;
      final result = await env.update(
        before,
        _draft(amount: vnd(60000), categoryId: 'dropped'),
      );
      expect(result, const Err<Transaction, Failure>(InvalidDataFailure()));
      expect(env.writer.writes, writes);
      expect(
        (await env.update(before, _draft(amount: vnd(60000)))).isOk,
        isTrue,
        reason: 'picking a category in use is fine',
      );
    });

    test('a hidden account and a hidden category the transaction is on '
        'stay allowed', () async {
      final before = await env.seeded(
        expense(
          'h1',
          amount: vnd(50000),
          account: owned('old'),
          categoryId: 'gift',
        ),
      );
      final result = await env.update(
        before,
        _draft(accountId: 'old', categoryId: 'gift', note: 'Hoa'),
      );
      expect(result.isOk, isTrue, reason: '$result');
      expect(env.doc('h1')!['note'], 'Hoa');
      expect(env.doc('h1')!['account_id'], 'old');
    });

    test('the origin and feeOf of a fee whose transfer is gone stay', () async {
      final before = await env.seeded(
        fee('f1', transferId: 'lost', amount: vnd(3300), account: owned('vi')),
      );
      final result = await env.update(before, _draft(amount: vnd(5000)));
      final after = (result as Ok<Transaction, Failure>).value as Expense;
      expect(after.origin, TransactionOrigin.fee);
      expect(after.feeOf, 'lost');
      expect(env.doc('f1')!['fee_of'], 'lost');
      expect(env.doc('f1')!['origin'], 'fee');
    });

    test('the rate stays while the currency does, and goes with it', () async {
      final before = await env.seeded(
        expense(
          'x1',
          amount: usd(1000),
          account: owned('usd'),
          fxToMain: '25000',
        ),
      );
      final same = await env.update(
        before,
        _draft(amount: usd(2000), accountId: 'usd'),
      );
      expect((same as Ok<Transaction, Failure>).value.fxToMain, '25000');

      final moved = await env.update(env.stored('x1'), _draft());
      expect((moved as Ok<Transaction, Failure>).value.fxToMain, isNull);
      expect(env.doc('x1')!['currency'], 'VND');
    });

    test('an income stays an income', () async {
      final before = await env.recorded(
        _draft(kind: TransactionKind.income, categoryId: 'salary'),
      );
      final result = await env.update(
        before,
        _draft(
          kind: TransactionKind.income,
          categoryId: 'salary',
          amount: vnd(6000000),
        ),
      );
      expect((result as Ok<Transaction, Failure>).value, isA<Income>());
      expect(env.doc(before.id)!['kind'], 'income');
      expect(env.doc(before.id)!['amount'], 6000000);
    });

    test('InvalidDataFailure, nothing written: another kind, zero, another '
        'currency, a hidden account or category it is not on, a deleted '
        'account, a deleted or a transfer before', () async {
      final before = await env.recorded(_draft());
      final onDeleted = await env.seeded(
        expense('g1', amount: vnd(1000), account: owned('gone')),
      );
      final writes = env.writer.writes;
      final cases = <(Transaction, TransactionDraft)>[
        (before, _draft(kind: TransactionKind.income, categoryId: 'salary')),
        (before, _draft(amount: vnd(0))),
        (before, _draft(amount: usd(1000))),
        (before, _draft(accountId: 'old')),
        (before, _draft(accountId: 'gone')),
        (before, _draft(categoryId: 'gift')),
        (before, _draft(categoryId: 'salary')),
        (onDeleted, _draft(accountId: 'gone')),
        (before.copyWith(deletedAt: DateTime.utc(2026, 11, 30)), _draft()),
        (
          transfer(
            't1',
            amount: vnd(1000),
            from: owned('vi'),
            to: owned('usd'),
          ),
          _draft(),
        ),
      ];
      for (final (stored, draft) in cases) {
        expect(
          await env.update(stored, draft),
          const Err<Transaction, Failure>(InvalidDataFailure()),
        );
      }
      expect(env.writer.writes, writes);
    });
  });

  group('DeleteTransaction and RestoreTransaction', () {
    test(
      'delete soft-deletes; restore brings it back within 30 days',
      () async {
        final before = await env.recorded(_draft());

        final deleted = await env.useCases.delete(
          snapshot: env.snapshot,
          transaction: before,
        );
        expect(deleted.isOk, isTrue);
        expect(env.doc(before.id)!['write_op'], 'delete');
        expect(env.doc(before.id)!['deleted_at'], isA<DateTime>());
        final gone = env.stored(before.id);
        expect(gone.deletedAt, isNotNull);

        final restored = await env.useCases.restore(
          snapshot: env.snapshot,
          transaction: gone,
          now: gone.deletedAt!.add(const Duration(days: 29, hours: 23)),
        );
        expect(restored.isOk, isTrue);
        expect(env.doc(before.id)!['write_op'], 'restore');
        expect(env.doc(before.id)!['deleted_at'], isNull);
      },
    );

    test(
      'InvalidDataFailure, nothing written: deleting a deleted one or a '
      'transfer; restoring a live one, a transfer, or after 30 days',
      () async {
        final live = await env.recorded(_draft());
        await env.useCases.delete(snapshot: env.snapshot, transaction: live);
        final gone = env.stored(live.id);
        final writes = env.writer.writes;
        final aTransfer = transfer(
          't1',
          amount: vnd(1000),
          from: owned('vi'),
          to: owned('usd'),
          deletedAt: gone.deletedAt,
        );

        expect(
          await env.useCases.delete(snapshot: env.snapshot, transaction: gone),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(
          await env.useCases.delete(
            snapshot: env.snapshot,
            transaction: aTransfer.copyWith(deletedAt: null),
          ),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        final now = gone.deletedAt!;
        for (final (transaction, at) in [
          (live, now),
          (aTransfer, now),
          (gone, now.add(restoreWindow)),
          (gone, now.add(const Duration(days: 31))),
        ]) {
          expect(
            await env.useCases.restore(
              snapshot: env.snapshot,
              transaction: transaction,
              now: at,
            ),
            const Err<void, Failure>(InvalidDataFailure()),
          );
        }
        expect(env.writer.writes, writes);
      },
    );
  });

  test('canChangeTransaction: anyone on shared accounts; only the creator '
      'when a side is a private fund alias', () {
    final shared = expense('a', amount: vnd(1), createdBy: 'u2');
    final privateIn = transfer(
      'b',
      amount: vnd(1),
      createdBy: 'u2',
      to: const AccountRef.privateFundOf('m2'),
    );
    final privateOut = transfer(
      'c',
      amount: vnd(1),
      from: const AccountRef.privateFundOf('m1'),
    );
    expect(canChangeTransaction(shared, 'u1'), isTrue);
    expect(canChangeTransaction(privateIn, 'u1'), isFalse);
    expect(canChangeTransaction(privateIn, 'u2'), isTrue);
    expect(canChangeTransaction(privateOut, 'u1'), isTrue);
    expect(canChangeTransaction(privateOut, 'u3'), isFalse);
  });
}
