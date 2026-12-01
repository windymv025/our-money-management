import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

import '../../support/ledger_fixtures.dart';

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

/// The use cases on a memory backend, through the app's optimistic writer.
final class _Env {
  new() {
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
    useCases = AccountUseCases(writer, newId: () => 'id${++count}');
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final _RecordingWriter writer;
  late final AccountUseCases useCases;

  LedgerSnapshot get snapshot => store.current.snapshot;

  Map<String, Object?>? doc(String path) =>
      server.document('households/h1/$path');

  /// The changes of the last write.
  List<LedgerChange> get lastChanges => [
    for (final operation in writer.calls.last) ...operation.changes,
  ];

  Future<Result<void, Failure>> save(AccountDraft draft, {String? accountId}) =>
      useCases.saveAccount(
        snapshot: snapshot,
        draft: draft,
        mainCurrency: 'VND',
        accountId: accountId,
      );

  /// Creates an account through the use case and returns its ID.
  Future<String> create(AccountDraft draft) async {
    expect(await save(draft), const Ok<void, Failure>(null));
    return (lastChanges.last as AccountChange).after.id;
  }
}

AccountDraft _bank(
  String name, {
  int balance = 0,
  GroupChoice group = const NewDefaultGroup('Ngân hàng'),
}) => AccountDraft(
  type: AccountType.bank,
  name: name,
  initialBalance: balance,
  group: group,
);

void main() {
  late _Env env;

  setUp(() => env = _Env());
  tearDown(() => env.store.dispose());

  group('SaveAccount', () {
    test('the first bank account creates its default group first, in the '
        'same write', () async {
      final id = await env.create(_bank('  Techcombank ', balance: 1000000));
      expect(env.writer.calls, hasLength(1));
      final changes = env.lastChanges;
      expect(changes.map((c) => c.runtimeType), [
        AccountGroupChange,
        AccountChange,
      ]);
      final groupId = changes.first.id;
      final group = env.doc('account_groups/$groupId')!;
      expect(group['name'], 'Ngân hàng');
      expect(group['default_for_type'], 'bank');
      expect(group['sort_order'], 0);
      final stored = env.doc('accounts/$id')!;
      expect(stored['name'], 'Techcombank');
      expect(stored['group_id'], groupId);
      expect(stored['sort_order'], 0);
      expect(stored['initial_balance'], 1000000);
      expect(stored['currency'], 'VND');
      expect(stored['include_in_total'], isTrue);
      expect(stored['hidden'], isFalse);
      final layout = accountLayout(env.snapshot, 'VND');
      expect(layout.sections.single.group!.name, 'Ngân hàng');
      expect(layout.total, vnd(1000000));
    });

    test('a second bank account joins the default group last, with no new '
        'group', () async {
      final first = await env.create(_bank('Techcombank'));
      final groupId = env.snapshot.account(first)!.groupId!;
      final second = await env.create(_bank('Vietcombank'));
      expect(env.lastChanges, hasLength(1));
      expect(env.snapshot.account(second)!.groupId, groupId);
      expect(env.snapshot.account(second)!.sortOrder, 1);
      expect(env.snapshot.accountGroups, hasLength(1));
    });

    test('each type gets its own default group; any live group can be '
        'chosen', () async {
      final bank = await env.create(_bank('Techcombank'));
      final cash = await env.create(
        const AccountDraft(
          type: AccountType.cash,
          name: 'Ví',
          group: NewDefaultGroup('Tiền mặt'),
        ),
      );
      final bankGroup = env.snapshot.account(bank)!.groupId!;
      final cashGroup = env.snapshot.account(cash)!.groupId!;
      expect(cashGroup, isNot(bankGroup));
      expect(env.snapshot.accountGroup(cashGroup)!.sortOrder, 1);
      expect(
        env.snapshot.accountGroup(cashGroup)!.defaultForType,
        AccountType.cash,
      );
      final wallet = await env.create(
        AccountDraft(
          type: AccountType.eWallet,
          name: 'MoMo',
          group: ExistingGroup(cashGroup),
        ),
      );
      expect(env.snapshot.account(wallet)!.groupId, cashGroup);
      expect(env.snapshot.account(wallet)!.sortOrder, 1);
      expect(env.snapshot.accountGroups, hasLength(2));
    });

    test('a debit card: linked to a bank, the bank currency, balance 0, in '
        'the total, its own default group', () async {
      final bank = await env.create(_bank('Techcombank'));
      final card = await env.create(
        AccountDraft(
          type: AccountType.debitCard,
          name: 'Thẻ TCB',
          group: const NewDefaultGroup('Thẻ ghi nợ'),
          linkedAccountId: bank,
          initialBalance: 500,
          includeInTotal: false,
        ),
      );
      final stored = env.snapshot.account(card)!;
      expect(stored.linkedAccountId, bank);
      expect(stored.initialBalance, vnd(0));
      expect(stored.includeInTotal, isTrue);
      final group = env.snapshot.accountGroup(stored.groupId!)!;
      expect(group.name, 'Thẻ ghi nợ');
      expect(group.defaultForType, AccountType.debitCard);
      expect(env.doc('accounts/$card')!['linked_account_id'], bank);
    });

    test(
      'a debit card needs a live, shared, not hidden bank account',
      () async {
        AccountDraft card(String? linked) => AccountDraft(
          type: AccountType.debitCard,
          name: 'Thẻ',
          group: const NewDefaultGroup('Thẻ ghi nợ'),
          linkedAccountId: linked,
        );
        expect(
          await env.save(card(null)),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(
          await env.save(card('nope')),
          const Err<void, Failure>(NotFoundFailure()),
        );
        final cash = await env.create(
          const AccountDraft(
            type: AccountType.cash,
            name: 'Ví',
            group: NewDefaultGroup('Tiền mặt'),
          ),
        );
        expect(
          await env.save(card(cash)),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        final hidden = await env.create(
          const AccountDraft(
            type: AccountType.bank,
            name: 'Ẩn',
            group: NewDefaultGroup('Ngân hàng'),
            hidden: true,
          ),
        );
        final calls = env.writer.calls.length;
        expect(
          await env.save(card(hidden)),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(env.writer.calls, hasLength(calls));
      },
    );

    test('the card linked to a bank that got hidden still saves', () async {
      final bank = await env.create(_bank('Techcombank'));
      final card = await env.create(
        AccountDraft(
          type: AccountType.debitCard,
          name: 'Thẻ',
          group: const NewDefaultGroup('Thẻ ghi nợ'),
          linkedAccountId: bank,
        ),
      );
      expect(
        await env.useCases.setHidden(env.snapshot, bank, hidden: true),
        const Ok<void, Failure>(null),
      );
      final stored = env.snapshot.account(card)!;
      expect(
        await env.save(
          AccountDraft(
            type: AccountType.debitCard,
            name: 'Thẻ mới',
            group: ExistingGroup(stored.groupId!),
            linkedAccountId: bank,
          ),
          accountId: card,
        ),
        const Ok<void, Failure>(null),
      );
      expect(env.snapshot.account(card)!.name, 'Thẻ mới');
    });

    test('refuses a bad name or group name, and writes nothing', () async {
      for (final draft in [
        _bank('   '),
        _bank('x' * (accountNameMaxLength + 1)),
        _bank('Ok', group: const NewDefaultGroup('  ')),
      ]) {
        expect(
          await env.save(draft),
          const Err<void, Failure>(InvalidDataFailure()),
        );
      }
      expect(
        await env.save(_bank('Ok', group: const ExistingGroup('missing'))),
        const Err<void, Failure>(NotFoundFailure()),
      );
      expect(env.writer.calls, isEmpty);
      expect(
        await env.save(_bank('x' * accountNameMaxLength)),
        isA<Ok<void, Failure>>(),
      );
    });

    test('an edit keeps the type and currency, writes only a real change, '
        'and a new group puts the account last there', () async {
      final a = await env.create(_bank('A', balance: 10));
      final b = await env.create(_bank('B'));
      final groupId = env.snapshot.account(a)!.groupId!;
      expect(
        await env.save(
          const AccountDraft(
            type: AccountType.cash,
            name: 'A',
            group: NewDefaultGroup('Tiền mặt'),
          ),
          accountId: a,
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.save(_bank('A'), accountId: 'missing'),
        const Err<void, Failure>(NotFoundFailure()),
      );
      final calls = env.writer.calls.length;
      expect(
        await env.save(
          _bank('A', balance: 10, group: ExistingGroup(groupId)),
          accountId: a,
        ),
        const Ok<void, Failure>(null),
      );
      expect(env.writer.calls, hasLength(calls), reason: 'nothing changed');

      await env.useCases.createGroup(env.snapshot, 'Khác');
      final other = env.lastChanges.single.id;
      expect(
        await env.save(
          _bank('A2', balance: -300000, group: ExistingGroup(other)),
          accountId: a,
        ),
        const Ok<void, Failure>(null),
      );
      final edited = env.snapshot.account(a)!;
      expect(edited.name, 'A2');
      expect(edited.groupId, other);
      expect(edited.sortOrder, 0);
      expect(edited.initialBalance, vnd(-300000));
      expect(edited.currency, 'VND');
      expect(env.snapshot.account(b)!.sortOrder, 1);
    });
  });

  group('shared funds', () {
    AccountDraft fund(String name, {int balance = 0, bool hidden = false}) =>
        AccountDraft(
          type: AccountType.fund,
          name: name,
          initialBalance: balance,
          group: const NewDefaultGroup('Quỹ'),
          hidden: hidden,
        );

    test('the fund type is offered last', () {
      expect(creatableAccountTypes.last, AccountType.fund);
    });

    test('the first fund creates the "Quỹ" group (default for fund) before '
        'the account, in the same write', () async {
      await env.create(_bank('Techcombank'));
      final id = await env.create(fund('Quỹ chi tiêu nhà', balance: 500000));
      final changes = env.lastChanges;
      expect(changes.map((c) => c.runtimeType), [
        AccountGroupChange,
        AccountChange,
      ]);
      final groupId = changes.first.id;
      final group = env.doc('account_groups/$groupId')!;
      expect(group['name'], 'Quỹ');
      expect(group['default_for_type'], 'fund');
      expect(group['sort_order'], 1);
      final stored = env.doc('accounts/$id')!;
      expect(stored['type'], 'fund');
      expect(stored['group_id'], groupId);
      expect(stored['sort_order'], 0);
      expect(stored['initial_balance'], 500000);
      expect(stored['hidden'], isFalse);
      expect(stored['include_in_total'], isTrue);
      final layout = fundLayout(env.snapshot, 'VND');
      expect(layout.active.single.account.id, id);
      expect(layout.total, vnd(500000));
    });

    test(
      'a second fund joins the "Quỹ" group last, with no new group',
      () async {
        final first = await env.create(fund('Quỹ chi tiêu nhà'));
        final groupId = env.snapshot.account(first)!.groupId!;
        final second = await env.create(fund('Quỹ du lịch'));
        expect(env.lastChanges, hasLength(1));
        expect(env.snapshot.account(second)!.groupId, groupId);
        expect(env.snapshot.account(second)!.sortOrder, 1);
        expect(env.snapshot.accountGroups, hasLength(1));
      },
    );

    test('archive and unarchive through SetAccountHidden', () async {
      final id = await env.create(fund('Quỹ du lịch', balance: 200000));
      expect(pickableAccounts(env.snapshot).map((a) => a.id), [id]);
      expect(
        await env.useCases.setHidden(env.snapshot, id, hidden: true),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('accounts/$id')!['hidden'], isTrue);
      expect(pickableAccounts(env.snapshot), isEmpty);
      final archived = fundLayout(env.snapshot, 'VND');
      expect(archived.active, isEmpty);
      expect(archived.archived!.entries.single.balance, vnd(200000));
      expect(
        await env.useCases.setHidden(env.snapshot, id, hidden: false),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('accounts/$id')!['hidden'], isFalse);
      expect(pickableAccounts(env.snapshot).map((a) => a.id), [id]);
      expect(fundLayout(env.snapshot, 'VND').archived, isNull);
    });
  });

  group('groups', () {
    test('create, rename and delete an empty group', () async {
      await env.create(_bank('Techcombank'));
      expect(
        await env.useCases.createGroup(env.snapshot, '  Tiết kiệm  '),
        const Ok<void, Failure>(null),
      );
      final id = env.lastChanges.single.id;
      final created = env.snapshot.accountGroup(id)!;
      expect(created.name, 'Tiết kiệm');
      expect(created.sortOrder, 1);
      expect(created.defaultForType, isNull);
      expect(
        await env.useCases.renameGroup(env.snapshot, id, 'Để dành'),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('account_groups/$id')!['name'], 'Để dành');
      expect(
        await env.useCases.deleteGroup(env.snapshot, id),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('account_groups/$id')!['deleted_at'], isA<DateTime>());
      expect(
        accountLayout(env.snapshot, 'VND').sections.map((s) => s.key),
        isNot(contains(id)),
      );
    });

    test(
      'a group with a live account, hidden ones too, is not deleted',
      () async {
        final id = await env.create(_bank('Techcombank'));
        final groupId = env.snapshot.account(id)!.groupId!;
        await env.useCases.setHidden(env.snapshot, id, hidden: true);
        final calls = env.writer.calls.length;
        expect(
          await env.useCases.deleteGroup(env.snapshot, groupId),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(env.writer.calls, hasLength(calls));
      },
    );

    test(
      'names of 1 to 40 characters; missing or deleted groups refused',
      () async {
        for (final name in ['', '   ', 'x' * (accountGroupNameMaxLength + 1)]) {
          expect(
            await env.useCases.createGroup(env.snapshot, name),
            const Err<void, Failure>(InvalidDataFailure()),
          );
        }
        expect(
          await env.useCases.renameGroup(env.snapshot, 'missing', 'X'),
          const Err<void, Failure>(NotFoundFailure()),
        );
        expect(
          await env.useCases.deleteGroup(env.snapshot, 'missing'),
          const Err<void, Failure>(NotFoundFailure()),
        );
        await env.useCases.createGroup(
          env.snapshot,
          'x' * accountGroupNameMaxLength,
        );
        final id = env.lastChanges.single.id;
        await env.useCases.deleteGroup(env.snapshot, id);
        expect(
          await env.useCases.renameGroup(env.snapshot, id, 'Y'),
          const Err<void, Failure>(InvalidDataFailure()),
        );
      },
    );

    test('renaming keeps the default type', () async {
      final id = await env.create(_bank('Techcombank'));
      final groupId = env.snapshot.account(id)!.groupId!;
      await env.useCases.renameGroup(env.snapshot, groupId, 'Bank');
      expect(
        env.snapshot.accountGroup(groupId)!.defaultForType,
        AccountType.bank,
      );
      final next = await env.create(_bank('Vietcombank'));
      expect(env.snapshot.account(next)!.groupId, groupId);
    });
  });

  group('hide, move and reorder', () {
    test('hide and unhide: the group stays, nothing else changes', () async {
      final id = await env.create(_bank('MoMo', balance: 50));
      final groupId = env.snapshot.account(id)!.groupId;
      await env.useCases.setHidden(env.snapshot, id, hidden: true);
      expect(env.doc('accounts/$id')!['hidden'], isTrue);
      expect(pickableAccounts(env.snapshot), isEmpty);
      final calls = env.writer.calls.length;
      await env.useCases.setHidden(env.snapshot, id, hidden: true);
      expect(env.writer.calls, hasLength(calls));
      await env.useCases.setHidden(env.snapshot, id, hidden: false);
      final shown = env.snapshot.account(id)!;
      expect(shown.hidden, isFalse);
      expect(shown.groupId, groupId);
      expect(shown.initialBalance, vnd(50));
    });

    test(
      'move to another group: last there; a deleted group is refused',
      () async {
        final a = await env.create(_bank('A'));
        final cash1 = await env.create(
          const AccountDraft(
            type: AccountType.cash,
            name: 'Ví 1',
            group: NewDefaultGroup('Tiền mặt'),
          ),
        );
        final cashGroup = env.snapshot.account(cash1)!.groupId!;
        await env.create(
          AccountDraft(
            type: AccountType.cash,
            name: 'Ví 2',
            group: ExistingGroup(cashGroup),
          ),
        );
        expect(
          await env.useCases.moveToGroup(env.snapshot, a, cashGroup),
          const Ok<void, Failure>(null),
        );
        expect(env.doc('accounts/$a')!['group_id'], cashGroup);
        expect(env.doc('accounts/$a')!['sort_order'], 2);
        await env.useCases.createGroup(env.snapshot, 'Cũ');
        final old = env.lastChanges.single.id;
        await env.useCases.deleteGroup(env.snapshot, old);
        expect(
          await env.useCases.moveToGroup(env.snapshot, a, old),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(
          await env.useCases.moveToGroup(env.snapshot, 'missing', cashGroup),
          const Err<void, Failure>(NotFoundFailure()),
        );
      },
    );

    test(
      'moving the second account up writes only the two that moved',
      () async {
        final a = await env.create(_bank('A'));
        final b = await env.create(_bank('B'));
        final c = await env.create(_bank('C'));
        final groupId = env.snapshot.account(a)!.groupId!;
        expect(
          await env.useCases.reorderAccounts(env.snapshot, groupId, [b, a, c]),
          const Ok<void, Failure>(null),
        );
        expect(env.lastChanges.map((change) => change.id).toSet(), {a, b});
        expect(env.doc('accounts/$b')!['sort_order'], 0);
        expect(env.doc('accounts/$a')!['sort_order'], 1);
        expect(env.doc('accounts/$c')!['sort_order'], 2);
        final section = accountLayout(env.snapshot, 'VND').sections.single;
        expect([for (final e in section.entries) e.account.id], [b, a, c]);
      },
    );

    test(
      'a reorder must name exactly the shown accounts of the section',
      () async {
        final a = await env.create(_bank('A'));
        final b = await env.create(_bank('B'));
        final h = await env.create(_bank('H'));
        final groupId = env.snapshot.account(a)!.groupId!;
        await env.useCases.setHidden(env.snapshot, h, hidden: true);
        for (final ids in [
          [a],
          [a, b, h],
          [a, a],
          [a, b, 'x'],
        ]) {
          expect(
            await env.useCases.reorderAccounts(env.snapshot, groupId, ids),
            const Err<void, Failure>(InvalidDataFailure()),
          );
        }
        expect(
          await env.useCases.reorderAccounts(env.snapshot, groupId, [b, a]),
          const Ok<void, Failure>(null),
        );
      },
    );

    test('accounts with no group reorder under the "no group" key', () async {
      await env.create(_bank('In a group'));
      final server = env.server;
      // Two accounts whose group is missing, as another device might leave.
      for (final id in ['o1', 'o2']) {
        expect(
          await env.writer.write([
            LedgerOperation(
              AccountChange.create(account(id, name: id, groupId: 'gone')),
            ),
          ]),
          isA<Ok<List<LedgerBatch>, Failure>>(),
        );
      }
      expect(server.document('households/h1/accounts/o1'), isNotNull);
      expect(
        await env.useCases.reorderAccounts(env.snapshot, ungroupedSectionKey, [
          'o2',
          'o1',
        ]),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('accounts/o2')!['sort_order'], 0);
      expect(env.doc('accounts/o1')!['sort_order'], 1);
      expect(env.doc('accounts/o1')!['group_id'], 'gone');
    });

    test('groups reorder the same way', () async {
      for (final name in ['A', 'B', 'C']) {
        await env.useCases.createGroup(env.snapshot, name);
      }
      final ids = [for (final g in liveGroupsInOrder(env.snapshot)) g.id];
      expect(
        await env.useCases.reorderGroups(env.snapshot, [
          ids[1],
          ids[0],
          ids[2],
        ]),
        const Ok<void, Failure>(null),
      );
      expect(env.lastChanges.map((change) => change.id).toSet(), {
        ids[0],
        ids[1],
      });
      expect(
        [for (final g in liveGroupsInOrder(env.snapshot)) g.id],
        [ids[1], ids[0], ids[2]],
      );
      expect(
        await env.useCases.reorderGroups(env.snapshot, [ids[0], ids[1]]),
        const Err<void, Failure>(InvalidDataFailure()),
      );
    });
  });
}
