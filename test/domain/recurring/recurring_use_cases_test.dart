import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/account_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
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
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/recurring/recurring_use_cases.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

/// "Today" for the schedule changes: a local moment, so the local day is
/// 2026-12-07.
final DateTime _today = DateTime(2026, 12, 7, 12);

/// The use cases on a memory backend, through the app's optimistic writer,
/// with accounts and categories already on the server.
final class _Env {
  new() {
    for (final a in [
      account('wallet', name: 'Ví', type: AccountType.cash),
      account('bank', name: 'Bank'),
      account('hidden', name: 'Ẩn', hidden: true),
      account('gone', name: 'Cũ', deletedAt: fixedMoment),
      account('usd', name: 'USD', initialBalance: usd(0)),
    ]) {
      seedAccount(server, a, householdId: 'h1');
    }
    // The writer's own private fund, in its private zone.
    server.serverWrite(
      'households/h1/private/m1/accounts/mine',
      AccountDto.fromAccount(
        account(
          'mine',
          name: 'Tài khoản riêng',
          type: AccountType.fund,
          visibility: const AccountVisibility.private('m1'),
        ),
        stamp: WriteStamp(
          writeOp: WriteOp.create,
          writeId: 'seed-mine',
          editedAt: seededAt,
          updatedBy: 'u1',
        ),
        createdBy: 'u1',
        createdAt: seededAt,
      ).toMap()..remove(LedgerFields.serverUpdatedAt),
    );
    // Another member's fund, in their zone: never in this member's ledger.
    seedPrivateAccount(
      server,
      account(
        'theirs',
        name: 'Quỹ của người khác',
        type: AccountType.fund,
        visibility: const AccountVisibility.private('m2'),
      ),
      membershipId: 'm2',
      householdId: 'h1',
    );
    for (final c in [
      category('food', name: 'Chợ'),
      category('salary', name: 'Lương', kind: CategoryKind.income),
      category('old', name: 'Cũ', hidden: true),
    ]) {
      seedCategory(server, c, householdId: 'h1');
    }
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    final writer = OptimisticLedgerWriter(
      backend.writer(_scope, (id) => store.current.snapshot.account(id)),
      store,
    );
    var count = 0;
    useCases = RecurringRuleUseCases(
      writer,
      newId: () => 'r${++count}',
      clock: () => _today,
    );
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final RecurringRuleUseCases useCases;

  LedgerSnapshot get snapshot => store.current.snapshot;

  Map<String, Object?>? doc(String id) =>
      server.document('households/h1/recurring_rules/$id');

  /// Rule [id] in the private zone of the signed-in member.
  Map<String, Object?>? privateDoc(String id) =>
      server.document('households/h1/private/m1/recurring_rules/$id');

  Future<Result<void, Failure>> save(
    RecurringRuleDraft draft, {
    String? ruleId,
  }) => useCases.save(snapshot: snapshot, draft: draft, ruleId: ruleId);
}

RecurringRuleDraft _tuition({
  String accountId = 'wallet',
  int interval = 1,
  RecurrenceUnit unit = RecurrenceUnit.month,
  CalendarDay? startOn,
  RecurrenceShowMode showMode = RecurrenceShowMode.onDay,
  Money? amount,
  String note = ' học phí ',
  TransactionKind kind = TransactionKind.expense,
  String? categoryId = 'food',
  String? toAccountId,
}) => RecurringRuleDraft(
  kind: kind,
  amount: amount ?? vnd(2000000),
  accountId: accountId,
  categoryId: categoryId,
  toAccountId: toAccountId,
  note: note,
  tags: const ['trường', ' trường', ''],
  interval: interval,
  unit: unit,
  startOn: startOn ?? CalendarDay(2026, 1, 5),
  showMode: showMode,
);

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await pumpEventQueue();
  });
  tearDown(() => env.store.dispose());

  group('SaveRecurringRule', () {
    test('creates an expense in the shared book with version 1 and '
        'effective_from = the start day, through the writer', () async {
      expect(await env.save(_tuition()), const Ok<void, Failure>(null));
      final doc = env.doc('r1')!;
      expect(doc['kind'], 'expense');
      expect(doc['amount'], 2000000);
      expect(doc['currency'], 'VND');
      expect(doc['account_id'], 'wallet');
      expect(doc['to_account_id'], isNull);
      expect(doc['category_id'], 'food');
      expect(doc['note'], 'học phí');
      expect(doc['tags'], ['trường']);
      expect(doc['interval'], 1);
      expect(doc['unit'], 'month');
      expect(doc['start_on'], '2026-01-05');
      expect(doc['show_mode'], 'on_day');
      expect(doc['effective_from'], '2026-01-05');
      expect(doc['version'], 1);
      expect(doc['created_by'], 'u1');
      expect(doc['write_op'], 'create');
      final rule = env.snapshot.recurringRule('r1')!;
      expect(rule.amount, vnd(2000000));
      expect(rule.createdBy, 'u1');
    });

    test('creates an income and a transfer; a transfer keeps both sides and '
        'no category', () async {
      expect(
        await env.save(
          _tuition(
            kind: TransactionKind.income,
            categoryId: 'salary',
            accountId: 'bank',
          ),
        ),
        isA<Ok<void, Failure>>(),
      );
      expect(env.doc('r1')!['kind'], 'income');
      expect(
        await env.save(
          _tuition(
            kind: TransactionKind.transfer,
            accountId: 'bank',
            toAccountId: 'wallet',
          ),
        ),
        isA<Ok<void, Failure>>(),
      );
      final doc = env.doc('r2')!;
      expect(doc['account_id'], 'bank');
      expect(doc['to_account_id'], 'wallet');
      expect(doc['category_id'], isNull);
    });

    test('an own private fund puts the rule in the private zone; no pf: '
        'alias, no shared copy', () async {
      expect(
        await env.save(_tuition(accountId: 'mine')),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('r1'), isNull);
      final doc = env.privateDoc('r1')!;
      expect(doc['account_id'], 'mine');
      expect(env.snapshot.recurringRule('r1')!.accountId, 'mine');

      await env.save(
        _tuition(kind: TransactionKind.transfer, toAccountId: 'mine'),
      );
      expect(env.privateDoc('r2')!['to_account_id'], 'mine');
    });

    test("another member's private fund is refused, nothing written", () async {
      expect(
        await env.save(_tuition(accountId: 'theirs')),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(env.snapshot.recurringRules, isEmpty);
    });

    test('refuses what is not valid, writing nothing', () async {
      Future<void> refused(RecurringRuleDraft draft, String why) async {
        expect(
          await env.save(draft),
          const Err<void, Failure>(InvalidDataFailure()),
          reason: why,
        );
      }

      await refused(_tuition(interval: 0), 'interval 0');
      await refused(_tuition(interval: 1000), 'interval 1000');
      await refused(_tuition(amount: vnd(0)), 'zero amount');
      await refused(_tuition(amount: usd(100)), 'currency of the account');
      await refused(_tuition(categoryId: null), 'no category');
      await refused(_tuition(categoryId: 'salary'), 'income category');
      await refused(_tuition(categoryId: 'old'), 'hidden category');
      await refused(_tuition(accountId: 'hidden'), 'hidden account');
      await refused(_tuition(accountId: 'gone'), 'deleted account');
      await refused(_tuition(accountId: 'nope'), 'unknown account');
      await refused(
        _tuition(
          kind: TransactionKind.transfer,
          toAccountId: 'wallet',
          categoryId: null,
        ),
        'same source and destination',
      );
      await refused(
        _tuition(kind: TransactionKind.transfer, categoryId: null),
        'no destination',
      );
      await refused(
        _tuition(
          kind: TransactionKind.transfer,
          accountId: 'bank',
          toAccountId: 'usd',
          categoryId: null,
        ),
        'destination in another currency',
      );
      await refused(
        _tuition(
          kind: TransactionKind.transfer,
          accountId: 'bank',
          toAccountId: 'wallet',
          categoryId: null,
          amount: vnd(-1),
        ),
        'negative transfer',
      );
      expect(env.snapshot.recurringRules, isEmpty);
    });

    test('an edit of the schedule adds 1 to the version and sets '
        'effective_from to today', () async {
      await env.save(_tuition());
      expect(
        await env.save(_tuition(unit: RecurrenceUnit.week), ruleId: 'r1'),
        const Ok<void, Failure>(null),
      );
      var doc = env.doc('r1')!;
      expect(doc['unit'], 'week');
      expect(doc['version'], 2);
      expect(doc['effective_from'], '2026-12-07');
      expect(doc['start_on'], '2026-01-05');
      expect(doc['write_op'], 'update');

      await env.save(
        _tuition(unit: RecurrenceUnit.week, interval: 2),
        ruleId: 'r1',
      );
      doc = env.doc('r1')!;
      expect(doc['interval'], 2);
      expect(doc['version'], 3);

      await env.save(
        _tuition(
          unit: RecurrenceUnit.week,
          interval: 2,
          showMode: RecurrenceShowMode.fromPeriodStart,
        ),
        ruleId: 'r1',
      );
      expect(env.doc('r1')!['version'], 4);

      await env.save(
        _tuition(
          unit: RecurrenceUnit.week,
          interval: 2,
          showMode: RecurrenceShowMode.fromPeriodStart,
          startOn: CalendarDay(2026, 2, 5),
        ),
        ruleId: 'r1',
      );
      expect(env.doc('r1')!['version'], 5);
      expect(env.doc('r1')!['start_on'], '2026-02-05');
    });

    test('an edit of the content keeps version and effective_from', () async {
      await env.save(_tuition());
      expect(
        await env.save(
          _tuition(note: 'Điện', amount: vnd(2500000)),
          ruleId: 'r1',
        ),
        const Ok<void, Failure>(null),
      );
      final doc = env.doc('r1')!;
      expect(doc['note'], 'Điện');
      expect(doc['amount'], 2500000);
      expect(doc['version'], 1);
      expect(doc['effective_from'], '2026-01-05');
      expect(doc['created_by'], 'u1');
    });

    test('nothing changed writes nothing', () async {
      await env.save(_tuition());
      final before = env.doc('r1')!['write_id'];
      expect(
        await env.save(_tuition(note: 'học phí'), ruleId: 'r1'),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('r1')!['write_id'], before);
    });

    test('the kind cannot change', () async {
      await env.save(_tuition());
      expect(
        await env.save(
          _tuition(kind: TransactionKind.income, categoryId: 'salary'),
          ruleId: 'r1',
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(env.doc('r1')!['kind'], 'expense');
    });

    test('an edit that changes the zone deletes the rule and creates a new '
        'one in the other zone, in one write', () async {
      await env.save(_tuition());
      expect(
        await env.save(_tuition(accountId: 'mine'), ruleId: 'r1'),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('r1')!['deleted_at'], isNotNull);
      final moved = env.privateDoc('r2')!;
      expect(moved['account_id'], 'mine');
      expect(moved['version'], 1);
      expect(
        moved['effective_from'],
        '2026-12-07',
        reason: 'the old rule already made the past occurrences',
      );
      expect(moved['deleted_at'], isNull);
      expect(env.snapshot.recurringRule('r1')!.deletedAt, isNotNull);
      expect(liveRecurringRules(env.snapshot).map((r) => r.id), ['r2']);

      // And back to the shared book.
      expect(
        await env.save(_tuition(accountId: 'bank'), ruleId: 'r2'),
        const Ok<void, Failure>(null),
      );
      expect(env.privateDoc('r2')!['deleted_at'], isNotNull);
      expect(env.doc('r3')!['account_id'], 'bank');
    });

    test('an edit may keep an account hidden since, as long as it is not '
        'deleted', () async {
      await env.save(_tuition(accountId: 'bank'));
      // Hide the account after the rule exists.
      seedAccount(
        env.server,
        account('bank', name: 'Bank', hidden: true),
        householdId: 'h1',
      );
      await pumpEventQueue();
      expect(
        await env.save(
          _tuition(accountId: 'bank', note: 'khác'),
          ruleId: 'r1',
        ),
        const Ok<void, Failure>(null),
      );
    });

    test('an unknown or deleted rule cannot be edited', () async {
      expect(
        await env.save(_tuition(), ruleId: 'x'),
        const Err<void, Failure>(NotFoundFailure()),
      );
      await env.save(_tuition());
      await env.useCases.delete(snapshot: env.snapshot, ruleId: 'r1');
      expect(
        await env.save(_tuition(note: 'sửa'), ruleId: 'r1'),
        const Err<void, Failure>(InvalidDataFailure()),
      );
    });
  });

  group('DeleteRecurringRule', () {
    test('soft-deletes a live rule', () async {
      await env.save(_tuition());
      expect(
        await env.useCases.delete(snapshot: env.snapshot, ruleId: 'r1'),
        const Ok<void, Failure>(null),
      );
      final doc = env.doc('r1')!;
      expect(doc['write_op'], 'delete');
      expect(doc['deleted_at'], isA<DateTime>());
      expect(doc['amount'], 2000000, reason: 'only deleted_at changes');
      expect(liveRecurringRules(env.snapshot), isEmpty);
    });

    test('soft-deletes a rule of the private zone there', () async {
      await env.save(_tuition(accountId: 'mine'));
      await env.useCases.delete(snapshot: env.snapshot, ruleId: 'r1');
      expect(env.privateDoc('r1')!['deleted_at'], isA<DateTime>());
      expect(env.doc('r1'), isNull);
    });

    test('refuses an unknown or already deleted rule', () async {
      expect(
        await env.useCases.delete(snapshot: env.snapshot, ruleId: 'x'),
        const Err<void, Failure>(NotFoundFailure()),
      );
      await env.save(_tuition());
      await env.useCases.delete(snapshot: env.snapshot, ruleId: 'r1');
      expect(
        await env.useCases.delete(snapshot: env.snapshot, ruleId: 'r1'),
        const Err<void, Failure>(InvalidDataFailure()),
      );
    });
  });

  group('liveRecurringRules', () {
    test('leaves out deleted rules and orders by start day, then ID', () {
      final snapshot = LedgerSnapshot(
        recurringRules: [
          recurringRule('c', startOn: CalendarDay(2026, 3, 1)),
          recurringRule('b', startOn: CalendarDay(2026, 1, 1)),
          recurringRule('a', startOn: CalendarDay(2026, 1, 1)),
          recurringRule(
            'gone',
            startOn: CalendarDay(2025, 1, 1),
            deletedAt: fixedMoment,
          ),
        ],
      );
      expect(liveRecurringRules(snapshot).map((r) => r.id), ['a', 'b', 'c']);
    });
  });
}
