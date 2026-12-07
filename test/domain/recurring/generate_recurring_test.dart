import 'dart:async';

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
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/generate_recurring.dart';
import 'package:our_money/domain/recurring/recurrence.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

/// The creator of the rules the tests seed: not the user on the device.
const String _owner = 'owner-uid';

/// One device of a user on a server: a store and the optimistic writer.
final class _Device {
  new(this.server, {String uid = 'u1', String membershipId = 'm1'})
    : _scope = LedgerScope(
        householdId: 'h1',
        uid: uid,
        membershipId: membershipId,
      ) {
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    final inner = backend.writer(
      _scope,
      (id) => store.current.snapshot.account(id),
    );
    writer = _ProbeWriter(OptimisticLedgerWriter(inner, store));
    generate = GenerateRecurringTransactions(
      writer,
      uid: uid,
      mainCurrency: 'VND',
    );
  }

  final MemoryLedgerServer server;
  final LedgerScope _scope;
  late final LedgerStore store;
  late final _ProbeWriter writer;
  late final GenerateRecurringTransactions generate;

  LedgerSnapshot get snapshot => store.current.snapshot;

  Future<Result<int, Failure>> run(
    CalendarDay today, {
    int periodStartDay = 1,
    Map<String, String> rates = const {},
    LedgerSnapshot? snapshot,
  }) => generate(
    snapshot: snapshot ?? this.snapshot,
    today: today,
    periodStartDay: periodStartDay,
    rates: rates,
  );
}

/// Seeds accounts and categories on a server: a shared wallet, a bank, a
/// USD account, a deleted account, and categories.
MemoryLedgerServer _seededServer() {
  final server = MemoryLedgerServer();
  for (final a in [
    account('wallet', name: 'Ví', type: AccountType.cash),
    account('bank', name: 'Bank'),
    account('usd', name: 'USD', initialBalance: usd(0)),
    account('gone', name: 'Cũ', deletedAt: fixedMoment),
  ]) {
    seedAccount(server, a, householdId: 'h1');
  }
  for (final c in [
    category('food', name: 'Chợ'),
    category('salary', name: 'Lương', kind: CategoryKind.income),
    category('old', name: 'Cũ', hidden: true),
  ]) {
    seedCategory(server, c, householdId: 'h1');
  }
  return server;
}

/// Records the writes and fails those of the rules named in [failing].
final class _ProbeWriter implements LedgerWriter {
  new(this._inner);

  final LedgerWriter _inner;
  final Set<String> failing = {};
  final List<List<LedgerOperation>> calls = [];

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) {
    calls.add(operations);
    final change = operations.single.primary;
    if (change is TransactionChange && failing.contains(change.after.ruleId)) {
      return Future.value(const Err(SyncRejectedFailure()));
    }
    return _inner.write(operations);
  }
}

Map<String, Object?>? _doc(MemoryLedgerServer server, String id) =>
    server.document('households/h1/transactions/$id');

String _id(String ruleId, String day) => recurringOccurrenceId(ruleId, day);

void main() {
  late MemoryLedgerServer server;
  late _Device device;
  final march10 = CalendarDay(2026, 3, 10);

  Future<_Device> open({String uid = 'u1', String membershipId = 'm1'}) async {
    final next = _Device(server, uid: uid, membershipId: membershipId);
    await pumpEventQueue();
    return next;
  }

  setUp(() async {
    server = _seededServer();
    device = await open();
  });
  tearDown(() async {
    await device.store.dispose();
  });

  void seedRule(RecurringRule rule) {
    seedRecurringRule(server, rule, householdId: 'h1');
  }

  Future<void> sync() async {
    await pumpEventQueue();
  }

  group('GenerateRecurringTransactions', () {
    test('every due occurrence becomes a transaction with its own day, an '
        'ID from the rule and the day, one batch each', () async {
      seedRule(
        recurringRule(
          'r1',
          createdBy: _owner,
          note: 'học phí',
          tags: const ['trường'],
          version: 3,
        ),
      );
      await sync();
      expect(await device.run(march10), const Ok<int, Failure>(3));
      await sync();
      expect(device.writer.calls, hasLength(3));
      final writeIds = <Object?>{};
      for (final day in ['2026-01-05', '2026-02-05', '2026-03-05']) {
        final doc = _doc(server, _id('r1', day))!;
        expect(doc['origin'], 'recurring');
        expect(doc['kind'], 'expense');
        expect(doc['occurred_on'], day);
        expect(doc['occurred_at'], DateTime.parse('${day}T12:00:00Z'));
        expect(doc['amount'], 2000000);
        expect(doc['currency'], 'VND');
        expect(doc['account_id'], 'wallet');
        expect(doc['category_id'], 'food');
        expect(doc['note'], 'học phí');
        expect(doc['tags'], ['trường']);
        expect(doc['rule_id'], 'r1');
        expect(doc['rule_version'], 3);
        expect(doc['created_by'], _owner);
        expect(doc['generated_by'], 'u1');
        expect(doc['updated_by'], 'u1');
        expect(doc['write_op'], 'create');
        expect(doc['fx_to_main'], isNull);
        writeIds.add(doc['write_id']);
      }
      expect(writeIds, hasLength(3), reason: 'one batch per occurrence');
      final shown = device.snapshot.transaction(_id('r1', '2026-02-05'))!;
      expect(shown.origin, TransactionOrigin.recurring);
      expect(shown.createdBy, _owner);
      expect(shown.generatedByOrNull, 'u1');
    });

    test('runs again with nothing to do: nothing is written', () async {
      seedRule(recurringRule('r1', createdBy: _owner));
      await sync();
      await device.run(march10);
      await sync();
      device.writer.calls.clear();
      expect(await device.run(march10), const Ok<int, Failure>(0));
      expect(device.writer.calls, isEmpty);
      // The next day the next occurrence only.
      expect(
        await device.run(CalendarDay(2026, 4, 5)),
        const Ok<int, Failure>(1),
      );
      expect(device.writer.calls, hasLength(1));
    });

    test(
      'missed occurrences from a long gap each keep their own day',
      () async {
        seedRule(
          recurringRule(
            'r1',
            createdBy: _owner,
            startOn: CalendarDay(2025, 1, 31),
          ),
        );
        await sync();
        expect(
          await device.run(CalendarDay(2026, 3, 10)),
          const Ok<int, Failure>(14),
        );
        await sync();
        expect(_doc(server, _id('r1', '2025-02-28')), isNotNull);
        expect(_doc(server, _id('r1', '2026-02-28')), isNotNull);
        expect(_doc(server, _id('r1', '2026-03-31')), isNull);
      },
    );

    test('an occurrence already in the snapshot, deleted or not, is never '
        'generated again', () async {
      seedRule(recurringRule('r1', createdBy: _owner));
      seedTransaction(
        server,
        expense(
          _id('r1', '2026-02-05'),
          amount: vnd(1),
          account: owned('wallet'),
          deletedAt: fixedMoment,
        ),
        householdId: 'h1',
      );
      seedTransaction(
        server,
        expense(
          _id('r1', '2026-01-05'),
          amount: vnd(1),
          account: owned('wallet'),
        ),
        householdId: 'h1',
      );
      await sync();
      expect(await device.run(march10), const Ok<int, Failure>(1));
      await sync();
      expect(device.writer.calls, hasLength(1));
      expect(_doc(server, _id('r1', '2026-03-05')), isNotNull);
      expect(_doc(server, _id('r1', '2026-02-05'))!['deleted_at'], isNotNull);
    });

    test('from the first day of the period: an occurrence later in the '
        'period is generated now, on its own day', () async {
      seedRule(
        recurringRule(
          'r1',
          createdBy: _owner,
          startOn: CalendarDay(2026, 1, 25),
          showMode: RecurrenceShowMode.fromPeriodStart,
        ),
      );
      await sync();
      expect(await device.run(march10), const Ok<int, Failure>(3));
      await sync();
      expect(
        _doc(server, _id('r1', '2026-03-25'))!['occurred_on'],
        '2026-03-25',
      );
      // The same rule on the exact day waits for the 25th.
      seedRule(
        recurringRule(
          'r2',
          createdBy: _owner,
          startOn: CalendarDay(2026, 1, 25),
        ),
      );
      await sync();
      expect(await device.run(march10), const Ok<int, Failure>(2));
    });

    test('a schedule edit: only days from effective_from on, with the new '
        'version; older transactions are left', () async {
      seedRule(
        recurringRule(
          'r1',
          createdBy: _owner,
          startOn: CalendarDay(2026, 1, 5),
          effectiveFrom: CalendarDay(2026, 3, 1),
          version: 2,
        ),
      );
      seedTransaction(
        server,
        expense(
          _id('r1', '2026-01-05'),
          amount: vnd(1),
          account: owned('wallet'),
        ),
        householdId: 'h1',
      );
      await sync();
      expect(await device.run(march10), const Ok<int, Failure>(1));
      await sync();
      expect(_doc(server, _id('r1', '2026-02-05')), isNull);
      expect(_doc(server, _id('r1', '2026-03-05'))!['rule_version'], 2);
      expect(_doc(server, _id('r1', '2026-01-05'))!['rule_version'], isNull);
    });

    test(
      'an income and a transfer carry their own sides and category',
      () async {
        seedRule(
          recurringRule(
            'in',
            createdBy: _owner,
            kind: TransactionKind.income,
            categoryId: 'salary',
            accountId: 'bank',
          ),
        );
        seedRule(
          recurringRule(
            'tr',
            createdBy: _owner,
            kind: TransactionKind.transfer,
            accountId: 'bank',
            toAccountId: 'wallet',
          ),
        );
        await sync();
        expect(
          await device.run(CalendarDay(2026, 1, 20)),
          const Ok<int, Failure>(2),
        );
        await sync();
        final income = _doc(server, _id('in', '2026-01-05'))!;
        expect(income['kind'], 'income');
        expect(income['category_id'], 'salary');
        final transfer = _doc(server, _id('tr', '2026-01-05'))!;
        expect(transfer['kind'], 'transfer');
        expect(transfer['account_id'], 'bank');
        expect(transfer['to_account_id'], 'wallet');
        expect(transfer['category_id'], isNull);
        expect(transfer['created_by'], _owner);
      },
    );

    test('a currency other than the main one stores its current rate; no '
        'rate, no occurrence', () async {
      seedRule(
        recurringRule(
          'r1',
          createdBy: _owner,
          accountId: 'usd',
          amount: usd(1000),
        ),
      );
      await sync();
      expect(
        await device.run(CalendarDay(2026, 1, 20)),
        const Ok<int, Failure>(0),
      );
      expect(device.writer.calls, isEmpty);
      expect(
        await device.run(
          CalendarDay(2026, 1, 20),
          rates: const {'USD': '25000'},
        ),
        const Ok<int, Failure>(1),
      );
      await sync();
      expect(_doc(server, _id('r1', '2026-01-05'))!['fx_to_main'], '25000');
    });

    test('rules that cannot generate are skipped without a word: deleted, '
        'account deleted or unknown (a fund of another member), amount in '
        'another currency, category hidden or of the other kind', () async {
      seedRule(recurringRule('del', createdBy: _owner, deletedAt: fixedMoment));
      seedRule(recurringRule('gone', createdBy: _owner, accountId: 'gone'));
      seedRule(recurringRule('theirs', createdBy: _owner, accountId: 'x-fund'));
      seedRule(recurringRule('cur', createdBy: _owner, amount: usd(5)));
      seedRule(recurringRule('hid', createdBy: _owner, categoryId: 'old'));
      seedRule(recurringRule('kind', createdBy: _owner, categoryId: 'salary'));
      seedRule(
        recurringRule(
          'to-gone',
          createdBy: _owner,
          kind: TransactionKind.transfer,
          toAccountId: 'gone',
        ),
      );
      seedRule(recurringRule('ok', createdBy: _owner));
      await sync();
      expect(await device.run(march10), const Ok<int, Failure>(3));
      expect(device.writer.calls, hasLength(3));
      for (final call in device.writer.calls) {
        expect((call.single.primary as TransactionChange).after.ruleId, 'ok');
      }
    });

    test('a write that fails stops that rule only; the others still run and '
        'the first failure shows only when nothing was written', () async {
      seedRule(recurringRule('bad', createdBy: _owner));
      seedRule(recurringRule('good', createdBy: _owner));
      await sync();
      device.writer.failing.add('bad');
      expect(await device.run(march10), const Ok<int, Failure>(3));
      await sync();
      expect(_doc(server, _id('bad', '2026-01-05')), isNull);
      expect(_doc(server, _id('good', '2026-03-05')), isNotNull);
      // Only one try of the failing rule: it stopped at its first write.
      expect(
        device.writer.calls
            .where(
              (call) =>
                  (call.single.primary as TransactionChange).after.ruleId ==
                  'bad',
            )
            .length,
        1,
      );
      final onlyBad = await _openWith(
        server,
        failing: {'bad'},
        rules: [recurringRule('bad', createdBy: _owner)],
      );
      expect(
        await onlyBad.run(march10),
        const Err<int, Failure>(SyncRejectedFailure()),
      );
      await onlyBad.store.dispose();
    });

    test(
      'at most 1000 new occurrences per rule per run; the rest next run',
      () async {
        seedRule(
          recurringRule(
            'daily',
            createdBy: _owner,
            unit: RecurrenceUnit.day,
            startOn: CalendarDay(2023, 1, 1),
          ),
        );
        await sync();
        final today = CalendarDay(2026, 12, 7);
        expect(
          await device.run(today),
          const Ok<int, Failure>(maxOccurrencesPerRun),
        );
        await sync();
        final second = await device.run(today);
        expect(second, isA<Ok<int, Failure>>());
        expect((second as Ok<int, Failure>).value, greaterThan(0));
        expect(
          second.value + maxOccurrencesPerRun,
          occurrenceDays(
            recurringRule(
              'daily',
              unit: RecurrenceUnit.day,
              startOn: CalendarDay(2023, 1, 1),
            ),
            today,
          ).length.clamp(0, 2 * maxOccurrencesPerRun),
        );
      },
    );

    test('two devices that generate the same occurrence leave one '
        'transaction, and the second one counts it as taken', () async {
      seedRule(recurringRule('r1', createdBy: _owner));
      await sync();
      final other = await open(uid: 'u2', membershipId: 'm2');
      // Both see the same snapshot: neither has the occurrence yet.
      final staleOfOther = other.snapshot;
      expect(await device.run(march10), const Ok<int, Failure>(3));
      await sync();
      expect(
        await other.run(march10, snapshot: staleOfOther),
        const Ok<int, Failure>(3),
      );
      await sync();
      final ids = server.paths
          .where((path) => path.startsWith('households/h1/transactions/'))
          .toList();
      expect(ids, hasLength(3));
      // The first device's documents stand; the second one's were refused
      // as already there, which the writer reports as success.
      expect(_doc(server, _id('r1', '2026-01-05'))!['generated_by'], 'u1');
      await other.store.dispose();
    });

    test('the memory writer: the same create from two writers is one '
        'document, and both batches are confirmed', () async {
      seedRule(recurringRule('r1', createdBy: _owner));
      await sync();
      final other = await open(uid: 'u2', membershipId: 'm2');
      final id = _id('r1', '2026-01-05');
      Transaction build(String uid) => Transaction.expense(
        id: id,
        amount: vnd(2000000),
        occurredOn: CalendarDay(2026, 1, 5),
        occurredAt: DateTime.utc(2026, 1, 5, 12),
        account: owned('wallet'),
        categoryId: 'food',
        createdBy: _owner,
        createdAt: DateTime.utc(2026, 1, 5, 12),
        updatedBy: uid,
        editedAt: DateTime.utc(2026, 1, 5, 12),
        origin: TransactionOrigin.recurring,
        ruleId: 'r1',
        ruleVersion: 1,
        generatedBy: uid,
      );
      final first = await device.writer.write([
        LedgerOperation(TransactionChange.create(build('u1'))),
      ]);
      final second = await other.writer.write([
        LedgerOperation(TransactionChange.create(build('u2'))),
      ]);
      for (final result in [first, second]) {
        final batch = (result as Ok<List<LedgerBatch>, Failure>).value.single;
        expect(await batch.confirmed, const Ok<void, Failure>(null));
      }
      expect(_doc(server, id)!['generated_by'], 'u1');
      expect(_doc(server, id)!['created_by'], _owner);
      await other.store.dispose();
    });

    test('the server refuses a recurring create that names no rule creator '
        'or another generator', () async {
      final writer = MemoryLedgerWriter(
        server: server,
        householdId: 'h1',
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: (id) => device.snapshot.account(id),
      );
      Transaction build({String? generatedBy, String? ruleId = 'r1'}) =>
          Transaction.expense(
            id: newId(),
            amount: vnd(5),
            occurredOn: CalendarDay(2026, 1, 5),
            occurredAt: DateTime.utc(2026, 1, 5, 12),
            account: owned('wallet'),
            categoryId: 'food',
            createdBy: _owner,
            createdAt: DateTime.utc(2026, 1, 5, 12),
            updatedBy: 'u1',
            editedAt: DateTime.utc(2026, 1, 5, 12),
            origin: TransactionOrigin.recurring,
            ruleId: ruleId,
            ruleVersion: 1,
            generatedBy: generatedBy,
          );
      Future<Result<void, Failure>> send(Transaction t) async {
        final result = await writer.write([
          LedgerOperation(TransactionChange.create(t)),
        ]);
        return await (result as Ok<List<LedgerBatch>, Failure>)
            .value
            .single
            .confirmed;
      }

      expect(await send(build(generatedBy: 'u1')), isA<Ok<void, Failure>>());
      expect(await send(build(generatedBy: 'u2')), isA<Err<void, Failure>>());
      expect(await send(build()), isA<Err<void, Failure>>());
      expect(
        await send(build(generatedBy: 'u1', ruleId: null)),
        isA<Err<void, Failure>>(),
      );
    });
  });

  group('RecurringGenerator', () {
    test(
      'runs once the channels are from the server, under the device lock '
      'and writes what is due; a run when nothing is due writes nothing',
      () async {
        seedRule(recurringRule('r1', createdBy: _owner));
        final lock = InProcessDeviceLock();
        final runner = BackgroundTaskRunner(
          store: device.store,
          lock: lock,
          householdId: 'h1',
        );
        final runs = Completer<void>();
        var count = 0;
        final generator = RecurringGenerator(
          store: device.store,
          runner: runner,
          delay: const Duration(milliseconds: 10),
          generate: () async {
            count++;
            final result = await device.run(march10);
            if (count > 1 && !runs.isCompleted) runs.complete();
            expect(result, isA<Ok<int, Failure>>());
          },
        );
        await runs.future.timeout(const Duration(seconds: 5));
        await pumpEventQueue();
        expect(
          server.paths.where((p) => p.contains('/transactions/')),
          hasLength(3),
        );
        await generator.dispose();
      },
    );

    test('a generate that throws never reaches the caller', () async {
      final runner = BackgroundTaskRunner(
        store: device.store,
        lock: InProcessDeviceLock(),
        householdId: 'h1',
      );
      final ran = Completer<void>();
      final generator = RecurringGenerator(
        store: device.store,
        runner: runner,
        delay: const Duration(milliseconds: 10),
        generate: () async {
          if (!ran.isCompleted) ran.complete();
          throw StateError('boom');
        },
      );
      await ran.future.timeout(const Duration(seconds: 5));
      await pumpEventQueue();
      await generator.dispose();
    });
  });
}

/// A device whose writer fails for the rules in [failing], with [rules]
/// already on the server.
Future<_Device> _openWith(
  MemoryLedgerServer server, {
  required Set<String> failing,
  required List<RecurringRule> rules,
}) async {
  for (final rule in rules) {
    seedRecurringRule(server, rule, householdId: 'h1');
  }
  final device = _Device(server);
  device.writer.failing.addAll(failing);
  await pumpEventQueue();
  return device;
}

extension on Transaction {
  String? get generatedByOrNull => switch (this) {
    Income(:final generatedBy) ||
    Expense(:final generatedBy) ||
    Transfer(:final generatedBy) => generatedBy,
  };
}
