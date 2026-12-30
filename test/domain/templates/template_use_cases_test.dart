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
import 'package:our_money/domain/templates/template_use_cases.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

/// The use cases on a memory backend, through the app's optimistic writer,
/// with accounts and categories already on the server.
final class _Env {
  new() {
    for (final a in [
      account('wallet', name: 'Ví', type: AccountType.cash),
      account('bank', name: 'Bank'),
      account('fund', name: 'Quỹ chung', type: AccountType.fund),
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
    useCases = TemplateUseCases(writer, newId: () => 't${++count}');
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final TemplateUseCases useCases;

  LedgerSnapshot get snapshot => store.current.snapshot;

  Map<String, Object?>? doc(String id) =>
      server.document('households/h1/templates/$id');

  /// Template [id] in the private zone of the signed-in member.
  Map<String, Object?>? privateDoc(String id) =>
      server.document('households/h1/private/m1/templates/$id');

  Future<Result<void, Failure>> save(
    TemplateDraft draft, {
    String? templateId,
  }) => useCases.save(snapshot: snapshot, draft: draft, templateId: templateId);
}

const TemplateDraft _market = TemplateDraft(
  kind: TransactionKind.expense,
  name: '  Đi chợ ',
  accountId: 'wallet',
  categoryId: 'food',
  note: ' sáng ',
  tags: ['chợ', ' chợ', ''],
);

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await pumpEventQueue();
  });
  tearDown(() => env.store.dispose());

  group('SaveTemplate', () {
    test('creates an expense template without an amount, last, in the '
        'shared book, through the writer', () async {
      expect(await env.save(_market), const Ok<void, Failure>(null));
      final doc = env.doc('t1')!;
      expect(doc['kind'], 'expense');
      expect(doc['name'], 'Đi chợ');
      expect(doc['amount'], isNull);
      expect(doc['currency'], isNull);
      expect(doc['account_id'], 'wallet');
      expect(doc['to_account_id'], isNull);
      expect(doc['category_id'], 'food');
      expect(doc['note'], 'sáng');
      expect(doc['tags'], ['chợ']);
      expect(doc['sort_order'], 0);
      expect(doc['write_op'], 'create');
      expect(doc['created_by'], 'u1');

      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.income,
            name: 'Lương',
            amount: Money(20000000, 'VND'),
            accountId: 'bank',
            categoryId: 'salary',
          ),
        ),
        isA<Ok<void, Failure>>(),
      );
      expect(env.doc('t2')!['sort_order'], 1);
      expect(env.doc('t2')!['amount'], 20000000);
      expect(env.doc('t2')!['currency'], 'VND');
      expect(env.snapshot.template('t2')!.amount, vnd(20000000));
    });

    test('a new template goes after every live one; a deleted one does not '
        'count', () async {
      await env.save(_market);
      await env.save(_market);
      await env.useCases.delete(snapshot: env.snapshot, templateId: 't2');
      await env.save(_market);
      expect(env.snapshot.template('t3')!.sortOrder, 1);
    });

    test('a transfer template keeps the source and the destination, no '
        'category', () async {
      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.transfer,
            name: 'Rút tiền',
            amount: Money(2000000, 'VND'),
            accountId: 'bank',
            toAccountId: 'wallet',
            categoryId: 'food',
          ),
        ),
        isA<Ok<void, Failure>>(),
      );
      final doc = env.doc('t1')!;
      expect(doc['kind'], 'transfer');
      expect(doc['account_id'], 'bank');
      expect(doc['to_account_id'], 'wallet');
      expect(doc['category_id'], isNull);
    });

    test('a shared fund may be the account', () async {
      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.expense,
            name: 'Quỹ',
            accountId: 'fund',
            categoryId: 'food',
          ),
        ),
        isA<Ok<void, Failure>>(),
      );
    });

    test('an own private fund may be the account or a side: the template '
        'lives in the private zone (Story 6.2)', () async {
      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.expense,
            name: 'Tài khoản riêng',
            accountId: 'mine',
            categoryId: 'food',
          ),
        ),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('t1'), isNull);
      final doc = env.privateDoc('t1')!;
      expect(doc['account_id'], 'mine');
      expect(doc['write_op'], 'create');
      expect(env.snapshot.template('t1')!.accountId, 'mine');

      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.transfer,
            name: 'Để dành',
            accountId: 'wallet',
            toAccountId: 'mine',
          ),
        ),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('t2'), isNull);
      expect(env.privateDoc('t2')!['account_id'], 'wallet');
      expect(env.privateDoc('t2')!['to_account_id'], 'mine');
      expect(env.privateDoc('t2')!['sort_order'], 1);
    });

    test('an edit that changes the zone deletes the template and creates a '
        'new one in the other zone, in one write', () async {
      await env.save(_market);
      await env.save(
        const TemplateDraft(
          kind: TransactionKind.expense,
          name: 'Cà phê',
          accountId: 'wallet',
          categoryId: 'food',
        ),
      );
      // Shared t2 onto the own fund: t2 deleted, t3 created in the zone.
      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.expense,
            name: 'Cà phê riêng',
            accountId: 'mine',
            categoryId: 'food',
          ),
          templateId: 't2',
        ),
        const Ok<void, Failure>(null),
      );
      final deleted = env.doc('t2')!;
      expect(deleted['write_op'], 'delete');
      expect(deleted['deleted_at'], isA<DateTime>());
      expect(deleted['name'], 'Cà phê');
      expect(env.privateDoc('t2'), isNull);
      final created = env.privateDoc('t3')!;
      expect(created['write_op'], 'create');
      expect(created['write_id'], deleted['write_id']);
      expect(created['name'], 'Cà phê riêng');
      expect(created['account_id'], 'mine');
      expect(created['sort_order'], 1);
      expect(env.snapshot.template('t2')!.deletedAt, isNotNull);
      expect(env.snapshot.template('t3')!.sortOrder, 1);

      // And back: private t3 deleted, shared t4 created at the same place.
      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.expense,
            name: 'Cà phê',
            accountId: 'bank',
            categoryId: 'food',
          ),
          templateId: 't3',
        ),
        const Ok<void, Failure>(null),
      );
      expect(env.privateDoc('t3')!['write_op'], 'delete');
      expect(env.privateDoc('t3')!['deleted_at'], isA<DateTime>());
      final back = env.doc('t4')!;
      expect(back['write_op'], 'create');
      expect(back['write_id'], env.privateDoc('t3')!['write_id']);
      expect(back['account_id'], 'bank');
      expect(back['sort_order'], 1);
      expect(env.doc('t3'), isNull);
    });

    test('an edit that keeps the private zone stays an update', () async {
      await env.save(
        const TemplateDraft(
          kind: TransactionKind.transfer,
          name: 'Để dành',
          accountId: 'wallet',
          toAccountId: 'mine',
        ),
      );
      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.transfer,
            name: 'Để dành',
            accountId: 'mine',
            toAccountId: 'bank',
          ),
          templateId: 't1',
        ),
        const Ok<void, Failure>(null),
      );
      final doc = env.privateDoc('t1')!;
      expect(doc['write_op'], 'update');
      expect(doc['account_id'], 'mine');
      expect(doc['to_account_id'], 'bank');
      expect(env.snapshot.templates.map((template) => template.id), ['t1']);
    });

    test('refuses what is not valid, writing nothing', () async {
      Future<void> refused(TemplateDraft draft) async {
        expect(
          await env.save(draft),
          const Err<void, Failure>(InvalidDataFailure()),
          reason: draft.name,
        );
      }

      TemplateDraft with_({
        TransactionKind kind = TransactionKind.expense,
        String name = 'x',
        Money? amount,
        String accountId = 'wallet',
        String? toAccountId,
        String? categoryId = 'food',
      }) => TemplateDraft(
        kind: kind,
        name: name,
        amount: amount,
        accountId: accountId,
        toAccountId: toAccountId,
        categoryId: categoryId,
      );
      await refused(with_(name: ' '));
      await refused(with_(name: 'a' * 51));
      await refused(with_(categoryId: null));
      await refused(with_(categoryId: 'salary'));
      await refused(with_(categoryId: 'old'));
      await refused(with_(accountId: 'hidden'));
      await refused(with_(accountId: 'gone'));
      // Another member's fund: the snapshot does not have it.
      await refused(with_(accountId: 'theirs'));
      await refused(with_(accountId: 'nope'));
      await refused(with_(amount: vnd(0)));
      await refused(with_(amount: usd(100)));
      await refused(with_(kind: TransactionKind.transfer, categoryId: null));
      await refused(
        with_(
          kind: TransactionKind.transfer,
          categoryId: null,
          toAccountId: 'wallet',
        ),
      );
      await refused(
        with_(
          kind: TransactionKind.transfer,
          categoryId: null,
          toAccountId: 'usd',
        ),
      );
      await refused(
        with_(
          kind: TransactionKind.transfer,
          categoryId: null,
          toAccountId: 'bank',
          amount: vnd(-1),
        ),
      );
      expect(env.snapshot.templates, isEmpty);
    });

    test('an edit keeps the kind and the place; nothing changed writes '
        'nothing', () async {
      await env.save(_market);
      await env.save(_market);
      final before = env.doc('t1')!['write_id'];
      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.expense,
            name: 'Đi chợ sáng',
            amount: Money(350000, 'VND'),
            accountId: 'wallet',
            categoryId: 'food',
          ),
          templateId: 't1',
        ),
        isA<Ok<void, Failure>>(),
      );
      final doc = env.doc('t1')!;
      expect(doc['write_op'], 'update');
      expect(doc['name'], 'Đi chợ sáng');
      expect(doc['amount'], 350000);
      expect(doc['sort_order'], 0);
      expect(doc['kind'], 'expense');
      expect(doc['write_id'], isNot(before));

      final unchanged = env.doc('t1')!['write_id'];
      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.expense,
            name: 'Đi chợ sáng',
            amount: Money(350000, 'VND'),
            accountId: 'wallet',
            categoryId: 'food',
          ),
          templateId: 't1',
        ),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('t1')!['write_id'], unchanged);
    });

    test('an edit that drops the amount clears it on the server', () async {
      await env.save(
        const TemplateDraft(
          kind: TransactionKind.expense,
          name: 'Cà phê',
          amount: Money(45000, 'VND'),
          accountId: 'wallet',
          categoryId: 'food',
        ),
      );
      await env.save(
        const TemplateDraft(
          kind: TransactionKind.expense,
          name: 'Cà phê',
          accountId: 'wallet',
          categoryId: 'food',
        ),
        templateId: 't1',
      );
      expect(env.doc('t1')!['amount'], isNull);
      expect(env.doc('t1')!['currency'], isNull);
      expect(env.snapshot.template('t1')!.amount, isNull);
    });

    test('an edit may keep a category or account hidden since', () async {
      await env.save(_market);
      // Hidden on another device: still the template's own.
      seedCategory(
        env.server,
        category('food', name: 'Chợ', hidden: true),
        householdId: 'h1',
      );
      seedAccount(
        env.server,
        account('wallet', name: 'Ví', type: AccountType.cash, hidden: true),
        householdId: 'h1',
      );
      await pumpEventQueue();
      expect(env.snapshot.account('wallet')!.hidden, isTrue);
      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.expense,
            name: 'Chợ 2',
            accountId: 'wallet',
            categoryId: 'food',
          ),
          templateId: 't1',
        ),
        isA<Ok<void, Failure>>(),
      );
      expect(env.doc('t1')!['name'], 'Chợ 2');
      expect(env.doc('t1')!['account_id'], 'wallet');
      expect(env.doc('t1')!['write_op'], 'update');

      // Another hidden account is still refused.
      expect(
        await env.save(
          const TemplateDraft(
            kind: TransactionKind.expense,
            name: 'Chợ 2',
            accountId: 'hidden',
            categoryId: 'food',
          ),
          templateId: 't1',
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(env.doc('t1')!['account_id'], 'wallet');
    });

    test(
      'an edit may swap a source hidden since into the destination',
      () async {
        const transfer = TemplateDraft(
          kind: TransactionKind.transfer,
          name: 'Rút tiền',
          accountId: 'bank',
          toAccountId: 'wallet',
        );
        await env.save(transfer);
        seedAccount(
          env.server,
          account('bank', name: 'Bank', hidden: true),
          householdId: 'h1',
        );
        await pumpEventQueue();
        expect(
          await env.save(
            const TemplateDraft(
              kind: TransactionKind.transfer,
              name: 'Rút tiền',
              accountId: 'wallet',
              toAccountId: 'bank',
            ),
            templateId: 't1',
          ),
          isA<Ok<void, Failure>>(),
        );
        expect(env.doc('t1')!['account_id'], 'wallet');
        expect(env.doc('t1')!['to_account_id'], 'bank');
      },
    );

    test(
      'refuses to change the kind, and an unknown or deleted template',
      () async {
        await env.save(_market);
        expect(
          await env.save(
            const TemplateDraft(
              kind: TransactionKind.income,
              name: 'x',
              accountId: 'wallet',
              categoryId: 'salary',
            ),
            templateId: 't1',
          ),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(
          await env.save(_market, templateId: 'nope'),
          const Err<void, Failure>(NotFoundFailure()),
        );
        await env.useCases.delete(snapshot: env.snapshot, templateId: 't1');
        expect(
          await env.save(_market, templateId: 't1'),
          const Err<void, Failure>(InvalidDataFailure()),
        );
      },
    );
  });

  group('DeleteTemplate', () {
    test('soft-deletes a live template', () async {
      await env.save(_market);
      expect(
        await env.useCases.delete(snapshot: env.snapshot, templateId: 't1'),
        const Ok<void, Failure>(null),
      );
      final doc = env.doc('t1')!;
      expect(doc['write_op'], 'delete');
      expect(doc['deleted_at'], isA<DateTime>());
      expect(doc['name'], 'Đi chợ', reason: 'only deleted_at changes');
      expect(env.snapshot.template('t1')!.deletedAt, isNotNull);
    });

    test('refuses an unknown or already deleted template', () async {
      expect(
        await env.useCases.delete(snapshot: env.snapshot, templateId: 'x'),
        const Err<void, Failure>(NotFoundFailure()),
      );
      await env.save(_market);
      await env.useCases.delete(snapshot: env.snapshot, templateId: 't1');
      expect(
        await env.useCases.delete(snapshot: env.snapshot, templateId: 't1'),
        const Err<void, Failure>(InvalidDataFailure()),
      );
    });
  });

  test('nextTemplateOrder is 0 with no template', () {
    expect(nextTemplateOrder(env.snapshot), 0);
    expect(
      nextTemplateOrder(
        LedgerSnapshot(
          templates: [
            template('a', sortOrder: 4),
            template('b', sortOrder: 9, deletedAt: fixedMoment),
          ],
        ),
      ),
      5,
    );
  });
}
