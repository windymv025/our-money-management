import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/installments/installment_use_cases.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

/// The plan ID of the fridge: derived from its expense.
final String _planId = companionId('fridge', 'installment_plan');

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

/// A card "visa" (statement day 20) with the fridge, 12,000,000 on 15/3.
final class _Env {
  new() {
    for (final item in accounts) {
      seedAccount(server, item, householdId: _scope.householdId);
    }
    seedTransaction(server, fridge, householdId: _scope.householdId);
    seedTransaction(server, lunch, householdId: _scope.householdId);
    seedTransaction(server, cashBuy, householdId: _scope.householdId);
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
    useCases = InstallmentUseCases(writer);
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final _CountingWriter writer;
  late final InstallmentUseCases useCases;

  final List<Account> accounts = [
    account('vi', type: AccountType.cash),
    account('visa', type: AccountType.creditCard, statementDay: 20, dueDay: 5),
    account('visa-open', type: AccountType.creditCard),
  ];

  static Transaction expense(String id, int minor, String account, int day) =>
      Transaction.expense(
        id: id,
        amount: vnd(minor),
        occurredOn: CalendarDay(2027, 3, day),
        occurredAt: DateTime.utc(2027, 3, day, 9),
        account: AccountRef.owned(account),
        categoryId: 'food',
        createdBy: 'u1',
        createdAt: DateTime.utc(2027, 3, day, 9),
        updatedBy: 'u1',
        editedAt: DateTime.utc(2027, 3, day, 9),
      );

  final Transaction fridge = expense('fridge', 12000000, 'visa', 15);
  final Transaction lunch = expense('lunch', 500000, 'visa', 16);
  final Transaction cashBuy = expense('cash', 300000, 'vi', 16);

  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  /// The edit history entries on the server.
  int get historyEntries =>
      server.paths.where((path) => path.contains('/history/')).length;

  LedgerSnapshot get snapshot => store.current.snapshot;

  Future<Result<InstallmentPlan, Failure>> attach(String id, int n) =>
      useCases.attach(snapshot: snapshot, transactionId: id, n: n);

  /// Attaches 6 parts to the fridge and returns the plan as stored.
  Future<InstallmentPlan> attached({int n = 6}) async {
    final result = await attach('fridge', n);
    expect(result.isOk, isTrue, reason: '$result');
    return snapshot.planOfTransaction('fridge')!;
  }
}

void main() {
  late _Env env;
  final today = CalendarDay(2027, 3, 25);

  setUp(() async {
    env = _Env();
    await env.loaded();
  });

  group('attachableExpenses', () {
    test('lists the card expenses without a plan, newest first', () {
      final visa = env.snapshot.account('visa')!;
      expect(attachableExpenses(visa, env.snapshot).map((e) => e.id), [
        'lunch',
        'fridge',
      ]);
    });

    test('is empty for a card without a statement day or a cash account', () {
      expect(
        attachableExpenses(env.snapshot.account('visa-open')!, env.snapshot),
        isEmpty,
      );
      expect(
        attachableExpenses(env.snapshot.account('vi')!, env.snapshot),
        isEmpty,
      );
    });

    test('leaves out an expense that has a live plan', () async {
      await env.attached();
      final visa = env.snapshot.account('visa')!;
      expect(attachableExpenses(visa, env.snapshot).map((e) => e.id), [
        'lunch',
      ]);
    });
  });

  group('AttachInstallment', () {
    test('writes the plan and the unchanged expense in one batch', () async {
      final plan = await env.attached();
      expect(env.writer.writes, 1);
      expect(plan.n, 6);
      expect(plan.partAmount, vnd(2000000));
      expect(plan.startCycle, CalendarDay(2027, 3, 20));
      final fridge = env.snapshot.transaction('fridge')! as Expense;
      expect(fridge.amount, vnd(12000000));
      expect(fridge.occurredOn, CalendarDay(2027, 3, 15));
      final doc = env.server.document(
        'households/h1/installment_plans/$_planId',
      );
      expect(doc!['write_id'], isNotNull);
      expect(doc['settle_cycle'], isNull);
    });

    test('puts an entry in the edit history of the expense', () async {
      await env.attached();
      expect(env.historyEntries, 1);
    });

    test('the paid part comes from the closed cycles, not from the user', () {
      return env.attached().then((plan) {
        final progress = installmentProgress(plan, vnd(12000000), 20, today);
        expect(progress.paid, 1);
        expect(progress.remaining, vnd(10000000));
      });
    });

    test('Số phải trả takes the part due, not the whole expense', () async {
      await env.attached();
      final statement = creditCardStatement(
        env.snapshot.account('visa')!,
        env.snapshot,
        today,
      )!;
      expect(statement.amountDue, vnd(2500000));
    });

    final invalid = <String, (String, int)>{
      'fewer than 2 months': ('fridge', 1),
      'more than 60 months': ('fridge', 61),
      'a cash expense': ('cash', 6),
      'an unknown expense': ('nope', 6),
    };
    for (final MapEntry(key: name, value: (id, n)) in invalid.entries) {
      test('$name: InvalidDataFailure, nothing written', () async {
        final result = await env.attach(id, n);
        expect(
          result,
          const Err<InstallmentPlan, Failure>(InvalidDataFailure()),
        );
        expect(env.writer.writes, 0);
        expect(env.snapshot.installmentPlans, isEmpty);
      });
    }

    test('an expense that has a plan already is refused', () async {
      await env.attached();
      final result = await env.attach('fridge', 3);
      expect(result.isErr, isTrue);
      expect(env.writer.writes, 1);
    });
  });

  group('ChangeInstallmentCount', () {
    Future<Result<InstallmentPlan, Failure>> change(int n, {CalendarDay? on}) =>
        env.useCases.change(
          snapshot: env.snapshot,
          planId: _planId,
          n: n,
          today: on ?? today,
        );

    test('changes n, the part and the history; the expense stays', () async {
      await env.attached();
      final result = await change(12);
      expect(result.isOk, isTrue, reason: '$result');
      final plan = env.snapshot.planOfTransaction('fridge')!;
      expect(plan.n, 12);
      expect(plan.partAmount, vnd(1000000));
      expect(plan.startCycle, CalendarDay(2027, 3, 20));
      expect(
        (env.snapshot.transaction('fridge')! as Expense).amount,
        vnd(12000000),
      );
      expect(env.historyEntries, 2);
    });

    test('keeps the parts of closed cycles paid', () async {
      await env.attached();
      await change(12);
      final progress = installmentProgress(
        env.snapshot.planOfTransaction('fridge')!,
        vnd(12000000),
        20,
        today,
      );
      expect(progress.paid, 1);
      expect(progress.n, 12);
    });

    test('refuses n at or below the parts already paid', () async {
      await env.attached();
      // On 25/5 the cycles of 20/3, 20/4 and 20/5 have closed: 3 paid.
      final result = await change(3, on: CalendarDay(2027, 5, 25));
      expect(result.isErr, isTrue);
      expect(env.writer.writes, 1);
    });

    test('refuses an invalid or unchanged count', () async {
      await env.attached();
      expect((await change(1)).isErr, isTrue);
      expect((await change(61)).isErr, isTrue);
      expect((await change(6)).isErr, isTrue);
      expect(env.writer.writes, 1);
    });

    test('refuses an unknown plan', () async {
      final result = await env.useCases.change(
        snapshot: env.snapshot,
        planId: 'nope',
        n: 3,
        today: today,
      );
      expect(result.isErr, isTrue);
    });
  });

  group('SettleInstallmentEarly', () {
    Future<Result<InstallmentPlan, Failure>> settle({CalendarDay? on}) => env
        .useCases
        .settle(snapshot: env.snapshot, planId: _planId, today: on ?? today);

    test('moves every open part into the next statement cycle', () async {
      await env.attached();
      final result = await settle();
      expect(result.isOk, isTrue, reason: '$result');
      final plan = env.snapshot.planOfTransaction('fridge')!;
      expect(plan.settleCycle, CalendarDay(2027, 4, 20));
      final statement = creditCardStatement(
        env.snapshot.account('visa')!,
        env.snapshot,
        CalendarDay(2027, 4, 25),
      )!;
      // Cycle 20/4: the lunch is in March, so only the settled 10,000,000.
      expect(statement.spend, vnd(10000000));
    });

    test('the expense and its amount stay, the history records it', () async {
      await env.attached();
      await settle();
      expect(
        (env.snapshot.transaction('fridge')! as Expense).amount,
        vnd(12000000),
      );
      expect(env.historyEntries, 2);
    });

    test('is done once the settle cycle closes', () async {
      await env.attached();
      await settle();
      final entry = cardInstallmentOf(
        env.snapshot.planOfTransaction('fridge')!,
        env.snapshot,
        CalendarDay(2027, 4, 21),
      )!;
      expect(entry.progress.isDone, isTrue);
    });

    test('refuses a plan with nothing after the next cycle', () async {
      await env.attached(n: 2);
      final result = await settle();
      expect(result, const Err<InstallmentPlan, Failure>(InvalidDataFailure()));
      expect(env.writer.writes, 1);
    });

    test('refuses a plan that is done', () async {
      await env.attached();
      final result = await settle(on: CalendarDay(2028, 1, 1));
      expect(result.isErr, isTrue);
    });

    test('a new count after settling starts the schedule over', () async {
      await env.attached();
      await settle();
      final result = await env.useCases.change(
        snapshot: env.snapshot,
        planId: _planId,
        n: 8,
        today: today,
      );
      expect(result.isOk, isTrue, reason: '$result');
      expect(env.snapshot.planOfTransaction('fridge')!.settleCycle, isNull);
    });
  });
}
