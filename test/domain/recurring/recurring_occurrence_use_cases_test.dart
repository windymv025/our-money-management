import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/generate_recurring.dart';
import 'package:our_money/domain/recurring/recurring_occurrence_use_cases.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/recurring/recurring_use_cases.dart';
import 'package:our_money/domain/recurring/upcoming_occurrences.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const String _owner = 'owner-uid';

const Err<void, Failure> _invalid = Err(InvalidDataFailure());

CalendarDay _day(int m, int d) => CalendarDay(2026, m, d);

String _id(String ruleId, CalendarDay day) =>
    recurringOccurrenceId(ruleId, day.iso);

/// One device of user `u1` on a memory server.
final class _Env {
  new() {
    for (final a in [
      account('wallet', name: 'Ví', type: AccountType.cash),
      account('bank', name: 'Bank'),
      account('usd', name: 'USD', initialBalance: usd(0)),
    ]) {
      seedAccount(server, a, householdId: 'h1');
    }
    seedCategory(server, category('food', name: 'Chợ'), householdId: 'h1');
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final RecurringOccurrenceUseCases useCases;
  late final GenerateRecurringTransactions generator;
  late final RecurringRuleUseCases ruleUseCases;

  Future<void> open() async {
    const scope = LedgerScope(householdId: 'h1', uid: 'u1', membershipId: 'm1');
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(scope));
    final writer = OptimisticLedgerWriter(
      backend.writer(scope, (id) => store.current.snapshot.account(id)),
      store,
    );
    useCases = RecurringOccurrenceUseCases(
      writer,
      uid: 'u1',
      mainCurrency: 'VND',
    );
    generator = GenerateRecurringTransactions(
      writer,
      uid: 'u1',
      mainCurrency: 'VND',
    );
    ruleUseCases = RecurringRuleUseCases(
      writer,
      clock: () => DateTime(2026, 3, 10, 12),
    );
    await pumpEventQueue();
  }

  LedgerSnapshot get snapshot => store.current.snapshot;

  Map<String, Object?>? doc(String id) =>
      server.document('households/h1/transactions/$id');

  Future<void> generate(CalendarDay today) async {
    await generator(snapshot: snapshot, today: today, periodStartDay: 1);
    await pumpEventQueue();
  }

  Future<Result<void, Failure>> skip(
    CalendarDay day, {
    String ruleId = 'r1',
    LedgerSnapshot? snapshot,
  }) => useCases.skip(
    snapshot: snapshot ?? this.snapshot,
    ruleId: ruleId,
    day: day,
  );

  Future<Result<void, Failure>> edit(
    CalendarDay day, {
    String ruleId = 'r1',
    Money? amount,
    String note = 'đã sửa',
  }) => useCases.edit(
    snapshot: snapshot,
    ruleId: ruleId,
    day: day,
    amount: amount ?? vnd(2500000),
    note: note,
  );
}

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    // Monthly on the 5th from 2026-01-05, version 2.
    seedRecurringRule(
      env.server,
      recurringRule('r1', createdBy: _owner, note: 'học phí', version: 2),
      householdId: 'h1',
    );
    await env.open();
  });
  tearDown(() => env.store.dispose());

  group('SkipRecurringOccurrence', () {
    test(
      'creates the occurrence deleted, with its ID and rule fields',
      () async {
        expect(await env.skip(_day(6, 5)), const Ok<void, Failure>(null));
        await pumpEventQueue();
        final stored = env.doc(_id('r1', _day(6, 5)))!;
        expect(stored['origin'], 'recurring');
        expect(stored['occurred_on'], '2026-06-05');
        expect(stored['rule_id'], 'r1');
        expect(stored['rule_version'], 2);
        expect(stored['created_by'], _owner);
        expect(stored['generated_by'], 'u1');
        expect(stored['write_op'], 'create');
        expect(stored['deleted_at'], isNotNull);
        expect(stored['deleted_at'], stored['edited_at']);
        expect(
          env.snapshot.transaction(_id('r1', _day(6, 5)))!.deletedAt,
          isNotNull,
        );
      },
    );

    test('UJ-5: June has no tuition, July has it again', () async {
      expect(await env.skip(_day(6, 5)), isA<Ok<void, Failure>>());
      await pumpEventQueue();
      expect(
        upcomingOccurrences(env.snapshot, _day(5, 10)).map((o) => o.day.iso),
        ['2026-07-05', '2026-08-05', '2026-09-05'],
      );
      await env.generate(_day(7, 20));
      final live = env.snapshot.transactions
          .where((t) => t.deletedAt == null)
          .map((t) => t.occurredOn.iso);
      expect(live, isNot(contains('2026-06-05')));
      expect(live, contains('2026-05-05'));
      expect(live, contains('2026-07-05'));
    });

    test('a device that skipped it first is a success (same ID)', () async {
      final stale = env.snapshot;
      expect(await env.skip(_day(6, 5)), isA<Ok<void, Failure>>());
      await pumpEventQueue();
      expect(
        await env.skip(_day(6, 5), snapshot: stale),
        isA<Ok<void, Failure>>(),
      );
    });

    test(
      'a day that is not an occurrence, or already made, is refused',
      () async {
        expect(await env.skip(_day(6, 6)), _invalid);
        expect(await env.skip(_day(1, 4)), _invalid);
        expect(await env.skip(_day(6, 5)), isA<Ok<void, Failure>>());
        await pumpEventQueue();
        expect(await env.skip(_day(6, 5)), _invalid);
        expect(env.doc(_id('r1', _day(6, 6))), isNull);
        expect(env.doc(_id('r1', _day(1, 4))), isNull);
      },
    );

    test('an unknown rule is not found, a deleted rule is invalid', () async {
      expect(
        await env.skip(_day(6, 5), ruleId: 'nope'),
        const Err<void, Failure>(NotFoundFailure()),
      );
      seedRecurringRule(
        env.server,
        recurringRule('r2', createdBy: _owner, deletedAt: fixedMoment),
        householdId: 'h1',
      );
      await pumpEventQueue();
      expect(await env.skip(_day(6, 5), ruleId: 'r2'), _invalid);
    });

    test('a rule that cannot generate writes nothing', () async {
      // Its amount is in VND but its account is in USD.
      seedRecurringRule(
        env.server,
        recurringRule('r3', createdBy: _owner, accountId: 'usd'),
        householdId: 'h1',
      );
      await pumpEventQueue();
      expect(await env.skip(_day(6, 5), ruleId: 'r3'), _invalid);
      expect(env.doc(_id('r3', _day(6, 5))), isNull);
    });
  });

  group('EditRecurringOccurrence', () {
    test("creates the live occurrence; the others stay the rule's", () async {
      expect(await env.edit(_day(6, 5)), isA<Ok<void, Failure>>());
      await pumpEventQueue();
      final stored = env.doc(_id('r1', _day(6, 5)))!;
      expect(stored['amount'], 2500000);
      expect(stored['note'], 'đã sửa');
      expect(stored['rule_version'], 2);
      expect(stored['deleted_at'], isNull);
      expect(stored['origin'], 'recurring');
      await env.generate(_day(7, 20));
      final june = env.snapshot.transaction(_id('r1', _day(6, 5)))!;
      expect(june.amount, vnd(2500000));
      final july = env.snapshot.transaction(_id('r1', _day(7, 5)))!;
      expect(july.amount, vnd(2000000));
      expect(july.note, 'học phí');
      // It is made now: no longer upcoming, and not made twice.
      expect(
        upcomingOccurrences(env.snapshot, _day(5, 10)).map((o) => o.day.iso),
        isNot(contains('2026-06-05')),
      );
      expect(await env.edit(_day(6, 5)), _invalid);
    });

    test('refuses zero, another currency and a negative transfer', () async {
      expect(await env.edit(_day(6, 5), amount: vnd(0)), _invalid);
      expect(await env.edit(_day(6, 5), amount: usd(100)), _invalid);
      seedRecurringRule(
        env.server,
        recurringRule('t1', createdBy: _owner, kind: TransactionKind.transfer),
        householdId: 'h1',
      );
      await pumpEventQueue();
      expect(
        await env.edit(_day(6, 5), ruleId: 't1', amount: vnd(-5)),
        _invalid,
      );
      expect(env.doc(_id('r1', _day(6, 5))), isNull);
      expect(env.doc(_id('t1', _day(6, 5))), isNull);
    });
  });

  group('editing the schedule', () {
    test(
      'adds 1 to the version, applies from today, keeps made ones',
      () async {
        await env.generate(_day(3, 10));
        final before = env.snapshot.recurringRule('r1')!;
        final result = await env.ruleUseCases.save(
          snapshot: env.snapshot,
          ruleId: 'r1',
          draft: RecurringRuleDraft(
            kind: before.kind,
            amount: before.amount,
            accountId: before.accountId,
            categoryId: before.categoryId,
            interval: 2,
            unit: RecurrenceUnit.week,
            startOn: before.startOn,
          ),
        );
        expect(result, isA<Ok<void, Failure>>());
        await pumpEventQueue();
        final rule = env.snapshot.recurringRule('r1')!;
        expect(rule.version, before.version + 1);
        expect(rule.effectiveFrom, _day(3, 10));
        for (final day in [_day(1, 5), _day(2, 5), _day(3, 5)]) {
          expect(env.snapshot.transaction(_id('r1', day))!.ruleVersion, 2);
        }
        await env.generate(_day(3, 31));
        final fresh = env.snapshot.transactions
            .where((t) => t.ruleVersion == rule.version)
            .map((t) => t.occurredOn)
            .toList();
        expect(fresh, isNotEmpty);
        expect(fresh.every((d) => !d.isBefore(_day(3, 10))), isTrue);
        expect(
          env.snapshot.transactions.where((t) => t.ruleVersion == 2),
          hasLength(3),
        );
      },
    );
  });
}
