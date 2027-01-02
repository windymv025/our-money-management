import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/accounts/private_funds.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';

import '../../support/fake_private_receiving_publisher.dart';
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

/// The use cases on a memory backend, through the app's optimistic writer;
/// `seed` puts documents on the server first.
final class _Env {
  new({void Function(MemoryLedgerServer server)? seed}) {
    seed?.call(server);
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
    useCases = AccountUseCases(
      writer,
      membershipId: _scope.membershipId,
      receiving: receiving,
      newId: () => 'id${++count}',
    );
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  final FakePrivateReceivingPublisher receiving =
      FakePrivateReceivingPublisher();
  late final LedgerStore store;
  late final _RecordingWriter writer;
  late final AccountUseCases useCases;

  LedgerSnapshot get snapshot => store.current.snapshot;

  /// What [receiving] was told once the pending work settled (the use
  /// cases publish without awaiting it).
  Future<List<PublishedReceiving>> published() async {
    await pumpEventQueue();
    return receiving.calls;
  }

  /// Waits for the first snapshot of every collection.
  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  /// The stored transaction documents, by path.
  Map<String, Map<String, Object?>> get transactionDocs => {
    for (final path in server.paths)
      if (path.startsWith('households/h1/transactions/'))
        path: Map.of(server.document(path)!),
  };

  Map<String, Object?>? doc(String path) =>
      server.document('households/h1/$path');

  /// The changes of the last write.
  List<LedgerChange> get lastChanges => [
    for (final operation in writer.calls.last) ...operation.changes,
  ];

  Future<Result<void, Failure>> save(
    AccountDraft draft, {
    String? accountId,
    Map<String, String> rates = const {},
    Map<String, GoldType> goldTypes = const {},
  }) => useCases.saveAccount(
    snapshot: snapshot,
    draft: draft,
    mainCurrency: 'VND',
    rates: rates,
    goldTypes: goldTypes,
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

/// A writer that applies every operation on the device, then hears the
/// server refused it.
final class _RefusingWriter implements LedgerWriter {
  const new();

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async => Ok([
    LedgerBatch(
      writeId: 'w-refused',
      editedAt: DateTime.utc(2026, 12),
      changes: [for (final operation in operations) ...operation.changes],
      confirmed: Future.value(const Err(SyncRejectedFailure())),
    ),
  ]);
}

/// A publisher whose every call fails.
final class _ThrowingPublisher implements PrivateReceivingPublisher {
  const new();

  @override
  Future<void> publish({required bool accepts, String? currency}) =>
      Future.error(StateError('offline'));
}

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

    group('a credit card (Story 7.1)', () {
      AccountDraft card(
        String? paying, {
        int? statementDay = 20,
        int? dueDay = 5,
        bool includeInTotal = true,
      }) => AccountDraft(
        type: AccountType.creditCard,
        name: 'Visa',
        group: const NewDefaultGroup('Thẻ tín dụng'),
        payingAccountId: paying,
        statementDay: statementDay,
        dueDay: dueDay,
        includeInTotal: includeInTotal,
      );

      test('is saved shared, in the main currency, with its three fields '
          'and its own default group', () async {
        final bank = await env.create(_bank('Techcombank'));
        final id = await env.create(card(bank, includeInTotal: false));
        final stored = env.snapshot.account(id)!;
        expect(stored.type, AccountType.creditCard);
        expect(stored.payingAccountId, bank);
        expect(stored.statementDay, 20);
        expect(stored.dueDay, 5);
        expect(stored.currency, 'VND');
        expect(stored.visibility, isA<SharedVisibility>());
        expect(stored.includeInTotal, isFalse);
        expect(
          env.snapshot.accountGroup(stored.groupId!)!.defaultForType,
          AccountType.creditCard,
        );
        final doc = env.doc('accounts/$id')!;
        expect(doc['paying_account_id'], bank);
        expect(doc['statement_day'], 20);
        expect(doc['due_day'], 5);
      });

      test('needs a paying account and days from 1 to 31', () async {
        final bank = await env.create(_bank('Techcombank'));
        final calls = env.writer.calls.length;
        for (final draft in [
          card(null),
          card(bank, statementDay: null),
          card(bank, statementDay: 0),
          card(bank, dueDay: 32),
          card(bank, dueDay: null),
        ]) {
          expect(
            await env.save(draft),
            const Err<void, Failure>(InvalidDataFailure()),
          );
        }
        expect(env.writer.calls, hasLength(calls));
      });

      test('refuses a paying account that is unknown, a fund, deleted or '
          'hidden', () async {
        expect(
          await env.save(card('nope')),
          const Err<void, Failure>(NotFoundFailure()),
        );
        final fund = await env.create(
          const AccountDraft(
            type: AccountType.fund,
            name: 'Quỹ',
            group: NewDefaultGroup('Quỹ'),
          ),
        );
        expect(
          await env.save(card(fund)),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        final bank = await env.create(_bank('Techcombank'));
        final groupId = env.snapshot.account(bank)!.groupId!;
        final gone = await env.create(
          _bank('Cũ', group: ExistingGroup(groupId)),
        );
        expect(
          await env.useCases.deleteAccount(env.snapshot, gone),
          const Ok<void, Failure>(null),
        );
        expect(
          await env.save(card(gone)),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        final hidden = await env.create(
          AccountDraft(
            type: AccountType.bank,
            name: 'Ẩn',
            group: ExistingGroup(groupId),
            hidden: true,
          ),
        );
        expect(
          await env.save(card(hidden)),
          const Err<void, Failure>(InvalidDataFailure()),
        );
      });

      test('an edit changes the paying account and the days, not the '
          'type', () async {
        final bank = await env.create(_bank('Techcombank'));
        final cash = await env.create(
          const AccountDraft(
            type: AccountType.cash,
            name: 'Ví',
            group: NewDefaultGroup('Tiền mặt'),
          ),
        );
        final id = await env.create(card(bank));
        final groupId = env.snapshot.account(id)!.groupId!;
        expect(
          await env.save(
            AccountDraft(
              type: AccountType.creditCard,
              name: 'Visa',
              group: ExistingGroup(groupId),
              payingAccountId: cash,
              statementDay: 31,
              dueDay: 15,
            ),
            accountId: id,
          ),
          const Ok<void, Failure>(null),
        );
        final stored = env.snapshot.account(id)!;
        expect(stored.payingAccountId, cash);
        expect(stored.statementDay, 31);
        expect(stored.dueDay, 15);
        expect(
          await env.save(
            AccountDraft(
              type: AccountType.bank,
              name: 'Visa',
              group: ExistingGroup(groupId),
            ),
            accountId: id,
          ),
          const Err<void, Failure>(InvalidDataFailure()),
        );
      });

      test('keeps its statement day while a plan runs on it', () async {
        final bank = await env.create(_bank('Techcombank'));
        final id = await env.create(card(bank));
        final groupId = env.snapshot.account(id)!.groupId!;
        seedInstallmentPlan(
          env.server,
          InstallmentPlan(
            id: 'plan1',
            transactionId: 'tx1',
            cardAccountId: id,
            n: 6,
            startCycle: CalendarDay(2027, 3, 20),
            partAmount: const Money(2000000, 'VND'),
          ),
          householdId: 'h1',
        );
        await env.store.watch().firstWhere(
          (state) => state.snapshot.installmentPlans.isNotEmpty,
        );
        AccountDraft withDay(int day) => AccountDraft(
          type: AccountType.creditCard,
          name: 'Visa',
          group: ExistingGroup(groupId),
          payingAccountId: bank,
          statementDay: day,
          dueDay: 5,
        );
        expect(
          await env.save(withDay(25), accountId: id),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(
          await env.save(withDay(20), accountId: id),
          const Ok<void, Failure>(null),
        );
      });

      test('is never private', () async {
        final bank = await env.create(_bank('Techcombank'));
        final calls = env.writer.calls.length;
        expect(
          await env.save(
            AccountDraft(
              type: AccountType.creditCard,
              name: 'Visa',
              group: const NewDefaultGroup('Thẻ tín dụng'),
              payingAccountId: bank,
              statementDay: 20,
              dueDay: 5,
              private: true,
            ),
          ),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(env.writer.calls, hasLength(calls));
      });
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

    test('an edit keeps the currency, writes only a real change, '
        'and a new group puts the account last there', () async {
      final a = await env.create(_bank('A', balance: 10));
      final b = await env.create(_bank('B'));
      final groupId = env.snapshot.account(a)!.groupId!;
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

  group('changing the type', () {
    const fund = AccountDraft(
      type: AccountType.fund,
      name: 'A',
      initialBalance: 10,
      group: NewDefaultGroup('Quỹ'),
    );

    test('an account becomes a shared fund, and an account again, with its '
        'balance and transactions', () async {
      final env = _Env(
        seed: (server) => seedAccount(
          server,
          account('a', name: 'A', initialBalance: vnd(10)),
          householdId: 'h1',
        ),
      );
      await env.loaded();
      expect(
        await env.save(fund, accountId: 'a'),
        const Ok<void, Failure>(null),
      );
      final changed = env.snapshot.account('a')!;
      expect(changed.type, AccountType.fund);
      expect(changed.visibility, const AccountVisibility.shared());
      expect(changed.initialBalance, vnd(10));
      expect(env.snapshot.accountGroup(changed.groupId!)!.name, 'Quỹ');
      expect(env.doc('accounts/a')!['type'], 'fund');

      expect(
        await env.save(_bank('A', balance: 10), accountId: 'a'),
        const Ok<void, Failure>(null),
      );
      expect(env.snapshot.account('a')!.type, AccountType.bank);
    });

    test('is refused to a card or gold, and to a private account from a '
        'shared one', () async {
      final id = await env.create(_bank('A'));
      for (final draft in [
        const AccountDraft(type: AccountType.gold, name: 'A', group: NoGroup()),
        const AccountDraft(
          type: AccountType.creditCard,
          name: 'A',
          group: NoGroup(),
        ),
        const AccountDraft(
          type: AccountType.fund,
          name: 'A',
          group: NoGroup(),
          private: true,
        ),
      ]) {
        expect(
          await env.save(draft, accountId: id),
          const Err<void, Failure>(InvalidDataFailure()),
        );
      }
    });

    test('a bank with a debit card keeps its type, even when the card is '
        'deleted; the account that pays a credit card keeps a type that '
        'can', () {
      final bank = account('bank');
      final wallet = account('wallet', type: AccountType.eWallet);
      final snapshot = LedgerSnapshot(
        accounts: [
          bank,
          wallet,
          account(
            'debit',
            type: AccountType.debitCard,
            linkedAccountId: 'bank',
            deletedAt: fixedMoment,
          ),
          account(
            'credit',
            type: AccountType.creditCard,
            payingAccountId: 'wallet',
          ),
        ],
      );
      expect(typesAfterEdit(snapshot, bank), {AccountType.bank});
      expect(typesAfterEdit(snapshot, wallet), payingAccountTypes);
      // Changing it would drop its past transfers from the reports.
      expect(
        typesAfterEdit(
          snapshot,
          account('i', type: AccountType.savings, transferAsExpense: true),
        ),
        accountTypesCountingTransfers,
      );
      expect(typesAfterEdit(snapshot, snapshot.account('credit')!), {
        AccountType.creditCard,
      });
    });
  });

  group('groupByType', () {
    test('puts accounts without a group, hidden ones too, in the group of '
        'their type, making the missing ones once', () async {
      final env = _Env(
        seed: (server) {
          for (final entry in [
            account('b1'),
            account('b2', sortOrder: 1, hidden: true),
            account('c1', type: AccountType.cash),
            account('kept', type: AccountType.cash, groupId: 'mine'),
          ]) {
            seedAccount(server, entry, householdId: 'h1');
          }
          seedGroup(
            server,
            accountGroup('mine', name: 'Của tôi', sortOrder: 4),
            householdId: 'h1',
          );
        },
      );
      await env.loaded();
      expect(
        await env.useCases.groupByType(env.snapshot, (type) => type.name),
        const Ok<void, Failure>(null),
      );
      String? groupOf(String id) =>
          env.snapshot.accountGroup(env.snapshot.account(id)!.groupId!)?.name;
      expect(groupOf('b1'), 'bank');
      expect(groupOf('b2'), 'bank');
      expect(groupOf('c1'), 'cash');
      expect(groupOf('kept'), 'Của tôi');
      expect(env.snapshot.accountGroups, hasLength(3));
      expect(
        {for (final group in env.snapshot.accountGroups) group.sortOrder},
        {4, 5, 6},
      );
      expect(ungroupedAccounts(env.snapshot, AccountScope.shared), isEmpty);
    });
  });

  group('private groups (Story 24.19)', () {
    const mine = AccountVisibility.private('m1');
    const private = AccountScope.private;
    const ok = Ok<void, Failure>(null);
    const invalid = Err<void, Failure>(InvalidDataFailure());

    /// The shared group "Ngân hàng" holds the shared S and the private P1, P2
    /// and the hidden PH; PC (cash) is in no group.
    Future<_Env> seeded() async {
      final env = _Env(
        seed: (server) {
          seedGroup(
            server,
            accountGroup(
              'G',
              name: 'Ngân hàng',
              defaultForType: AccountType.bank,
            ),
            householdId: 'h1',
          );
          seedAccount(server, account('S', groupId: 'G'), householdId: 'h1');
          for (final own in [
            account('P1', groupId: 'G', visibility: mine, sortOrder: 2),
            account('P2', groupId: 'G', visibility: mine, sortOrder: 1),
            account(
              'PH',
              groupId: 'G',
              visibility: mine,
              sortOrder: 3,
              hidden: true,
            ),
            account('PC', type: AccountType.cash, visibility: mine),
          ]) {
            seedPrivateAccount(
              server,
              own,
              membershipId: 'm1',
              householdId: 'h1',
            );
          }
        },
      );
      await env.loaded();
      return env;
    }

    List<String> ownGroups(_Env env) => [
      for (final group in liveGroupsInOrder(env.snapshot, scope: private))
        group.id,
    ];

    test('adopt: a private copy of the shared group takes the accounts in '
        'their order; the shared book does not change', () async {
      final env = await seeded();
      expect(await env.useCases.adoptGroups(env.snapshot), ok);

      final id = ownGroups(env).single;
      final copy = env.snapshot.accountGroup(id)!;
      expect(copy.name, 'Ngân hàng');
      expect(copy.defaultForType, AccountType.bank);
      expect(env.doc('account_groups/$id'), isNull);
      expect(env.doc('private/m1/account_groups/$id'), isNotNull);
      final layout = accountLayout(env.snapshot, 'VND', scope: private);
      expect(layout.sections.map((section) => section.key), [
        id,
        typeSectionKey(AccountType.cash),
      ]);
      expect(
        [for (final entry in layout.sections.first.entries) entry.account.id],
        ['P2', 'P1'],
      );
      expect(env.snapshot.account('PH')!.groupId, id);
      expect(env.snapshot.account('S')!.groupId, 'G');

      final writes = env.writer.calls.length;
      expect(await env.useCases.adoptGroups(env.snapshot), ok);
      expect(env.writer.calls, hasLength(writes));
    });

    test('adopt: a live private group with the same name takes them, and '
        'another name makes a new one', () async {
      final env = await seeded();
      await env.useCases.createGroup(env.snapshot, 'Ngân hàng', scope: private);
      expect(await env.useCases.adoptGroups(env.snapshot), ok);
      expect(ownGroups(env), hasLength(1));

      final other = await seeded();
      expect(
        await other.useCases.adoptGroups(
          other.snapshot,
          names: {'G': ' Của tôi '},
        ),
        ok,
      );
      expect(
        other.snapshot.accountGroup(ownGroups(other).single)!.name,
        'Của tôi',
      );
      expect(other.snapshot.accountGroup('G')!.name, 'Ngân hàng');
    });

    test('create, reorder, rename, move and delete stay in the zone', () async {
      final env = await seeded();
      for (final name in ['A', 'B']) {
        await env.useCases.createGroup(env.snapshot, name, scope: private);
      }
      final [a, b] = ownGroups(env);
      expect(
        await env.useCases.reorderGroups(env.snapshot, [b, a], scope: private),
        ok,
      );
      expect(ownGroups(env), [b, a]);
      expect(await env.useCases.renameGroup(env.snapshot, a, 'C'), ok);
      expect(env.doc('private/m1/account_groups/$a')!['name'], 'C');

      for (final id in ['P1', 'P2']) {
        expect(await env.useCases.moveToGroup(env.snapshot, id, a), ok);
      }
      expect(
        await env.useCases.reorderAccounts(env.snapshot, a, [
          'P2',
          'P1',
        ], scope: private),
        ok,
      );
      expect(env.snapshot.account('P2')!.sortOrder, 0);

      expect(await env.useCases.deleteGroup(env.snapshot, a), invalid);
      expect(await env.useCases.deleteGroup(env.snapshot, b), ok);
      expect(ownGroups(env), [a]);
      // Only G, as seeded.
      expect(
        env.server.paths.where(
          (path) => path.startsWith('households/h1/account_groups/'),
        ),
        hasLength(1),
      );
    });

    test('accounts and groups of different scopes never mix', () async {
      final env = await seeded();
      await env.useCases.createGroup(env.snapshot, 'A', scope: private);
      final a = ownGroups(env).single;
      expect(await env.useCases.moveToGroup(env.snapshot, 'S', a), invalid);
      expect(await env.useCases.moveToGroup(env.snapshot, 'PC', 'G'), invalid);
      expect(await env.useCases.reorderGroups(env.snapshot, ['G', a]), invalid);
      expect(
        [
          for (final g in accountLayout(
            env.snapshot,
            'VND',
            scope: AccountScope.shared,
          ).sections)
            g.key,
        ],
        ['G'],
      );
    });

    test('by type: the private accounts with no group get private default '
        'groups', () async {
      final env = await seeded();
      expect(
        await env.useCases.groupByType(
          env.snapshot,
          (type) => type.name,
          scope: private,
        ),
        ok,
      );
      final group = env.snapshot.accountGroup(ownGroups(env).single)!;
      expect(group.name, 'cash');
      expect(env.snapshot.account('PC')!.groupId, group.id);
      expect(env.snapshot.account('P1')!.groupId, 'G');
    });
  });

  group('Story 7.5 account types', () {
    const newTypes = [
      AccountType.loan,
      AccountType.overdraft,
      AccountType.savings,
      AccountType.investment,
      AccountType.insurance,
      AccountType.realEstate,
      AccountType.lent,
      AccountType.borrowed,
    ];

    test('wire names round trip', () {
      const wire = {
        AccountType.loan: 'loan',
        AccountType.overdraft: 'overdraft',
        AccountType.savings: 'savings',
        AccountType.investment: 'investment',
        AccountType.insurance: 'insurance',
        AccountType.realEstate: 'real_estate',
        AccountType.lent: 'lent',
        AccountType.borrowed: 'borrowed',
      };
      for (final type in newTypes) {
        expect(type.wireName, wire[type]);
        expect(AccountType.fromWire(wire[type]), type);
      }
      expect(AccountType.fromWire('nonsense'), isNull);
    });

    test('the form offers every new type before the fund', () {
      expect(creatableAccountTypes, containsAll(newTypes));
      expect(creatableAccountTypes.last, AccountType.fund);
    });

    for (final type in newTypes) {
      test('${type.wireName} saves in its default group with a negative '
          'opening balance that counts in the total', () async {
        final id = await env.create(
          AccountDraft(
            type: type,
            name: 'A',
            initialBalance: -50000000,
            group: const NewDefaultGroup('G'),
          ),
        );
        final stored = env.doc('accounts/$id')!;
        expect(stored['type'], type.wireName);
        final groupId = stored['group_id']! as String;
        expect(
          env.doc('account_groups/$groupId')!['default_for_type'],
          type.wireName,
        );
        expect(accountBalances(env.snapshot)[id]!.minor, -50000000);
      });
    }

    test('an empty name is refused', () async {
      final result = await env.save(
        const AccountDraft(
          type: AccountType.loan,
          name: '  ',
          group: NewDefaultGroup('G'),
        ),
      );
      expect(result, isA<Err<void, Failure>>());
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
      expect(accountLayout(env.snapshot, 'VND').total, vnd(500000));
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
      final hidden = accountLayout(env.snapshot, 'VND').hidden!;
      expect(hidden.entries.single.balance, vnd(200000));
      expect(
        await env.useCases.setHidden(env.snapshot, id, hidden: false),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('accounts/$id')!['hidden'], isFalse);
      expect(pickableAccounts(env.snapshot).map((a) => a.id), [id]);
      expect(accountLayout(env.snapshot, 'VND').hidden, isNull);
    });
  });

  group('private funds (Story 6.1)', () {
    AccountDraft private(
      String name, {
      int balance = 0,
      bool hidden = false,
      bool makeDefault = false,
      String? newDefaultId,
      GroupChoice group = const NoGroup(),
    }) => AccountDraft(
      type: AccountType.fund,
      name: name,
      initialBalance: balance,
      group: group,
      hidden: hidden,
      private: true,
      makeDefault: makeDefault,
      newDefaultId: newDefaultId,
    );

    /// Creates a private fund and returns its ID.
    Future<String> createPrivate(AccountDraft draft) async {
      expect(await env.save(draft), const Ok<void, Failure>(null));
      return env.lastChanges.whereType<AccountChange>().last.after.id;
    }

    Map<String, Object?>? zone() => env.doc('private/m1');
    Map<String, Object?>? fund(String id) => env.doc('private/m1/accounts/$id');

    test('never makes a shared group, which would name its type', () async {
      final id = await createPrivate(
        const AccountDraft(
          type: AccountType.borrowed,
          name: 'A',
          group: NewDefaultGroup('Đi vay'),
          private: true,
        ),
      );
      final group = env.snapshot.accountGroups.single;
      expect(group.visibility, const AccountVisibility.private('m1'));
      expect(fund(id)!['group_id'], group.id);
      expect(
        env.doc('private/m1/account_groups/${group.id}')!['name'],
        'Đi vay',
      );
      expect(env.doc('account_groups/${group.id}'), isNull);
    });

    test('the first private fund: the fund and the zone document naming it, '
        'in one batch; published as taking VND', () async {
      final id = await createPrivate(private('Tiết kiệm', balance: 500000));
      expect(env.writer.calls, hasLength(1));
      final operation = env.writer.calls.single.single;
      expect(operation.primary, isA<AccountChange>());
      expect(operation.companions.single, isA<PrivateZoneChange>());
      expect(operation.companions.single.op, WriteOp.create);
      final stored = fund(id)!;
      expect(stored['type'], 'fund');
      expect(stored['currency'], 'VND');
      expect(stored['initial_balance'], 500000);
      expect(stored['group_id'], isNull);
      expect(env.doc('accounts/$id'), isNull);
      expect(zone()!['default_receiving_fund_id'], id);
      expect(zone()!['write_id'], stored['write_id']);
      expect(await env.published(), [(accepts: true, currency: 'VND')]);
      final account = env.snapshot.account(id)!;
      expect(account.visibility, const AccountVisibility.private('m1'));
      expect(receivingFundOf(env.snapshot)?.id, id);
      expect(
        accountLayout(env.snapshot, 'VND', scope: AccountScope.private).total,
        vnd(500000),
      );
    });

    test('a second fund with the switch off: only the fund, the default '
        'stays, nothing published', () async {
      final a = await createPrivate(private('A'));
      final b = await createPrivate(private('B'));
      expect(env.writer.calls.last.single.companions, isEmpty);
      expect(zone()!['default_receiving_fund_id'], a);
      expect(receivingFundOf(env.snapshot)?.id, a);
      expect(fund(b), isNotNull);
      expect(await env.published(), hasLength(1));
    });

    test('a second fund with the switch on: the fund and the zone update in '
        'one batch; nothing published (same currency)', () async {
      await createPrivate(private('A'));
      final b = await createPrivate(private('B', makeDefault: true));
      final operation = env.writer.calls.last.single;
      expect(operation.companions.single, isA<PrivateZoneChange>());
      expect(operation.companions.single.op, WriteOp.update);
      expect(zone()!['default_receiving_fund_id'], b);
      expect(zone()!['write_id'], fund(b)!['write_id']);
      expect(await env.published(), hasLength(1));
    });

    test('turning the switch on alone writes the zone document only', () async {
      await createPrivate(private('A'));
      final b = await createPrivate(private('B'));
      expect(
        await env.save(private('B', makeDefault: true), accountId: b),
        const Ok<void, Failure>(null),
      );
      final operation = env.writer.calls.last.single;
      expect(operation.primary, isA<PrivateZoneChange>());
      expect(operation.companions, isEmpty);
      expect(zone()!['default_receiving_fund_id'], b);
    });

    test('archiving the default fund with another one left needs the new '
        'default: missing or wrong, nothing is written', () async {
      final a = await createPrivate(private('A'));
      final b = await createPrivate(private('B'));
      final calls = env.writer.calls.length;
      for (final newDefault in [null, a, 'missing']) {
        expect(
          await env.useCases.setHidden(
            env.snapshot,
            a,
            hidden: true,
            newDefaultId: newDefault,
          ),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(
          await env.save(
            private('A', hidden: true, newDefaultId: newDefault),
            accountId: a,
          ),
          const Err<void, Failure>(InvalidDataFailure()),
        );
      }
      expect(env.writer.calls, hasLength(calls));
      expect(
        await env.useCases.setHidden(
          env.snapshot,
          a,
          hidden: true,
          newDefaultId: b,
        ),
        const Ok<void, Failure>(null),
      );
      final operation = env.writer.calls.last.single;
      expect(operation.companions.single, isA<PrivateZoneChange>());
      expect(fund(a)!['hidden'], isTrue);
      expect(zone()!['default_receiving_fund_id'], b);
      expect(await env.published(), hasLength(1));
    });

    test('archiving the only fund: the default becomes empty, published as '
        'not taking; unarchiving makes it the default again', () async {
      final a = await createPrivate(private('A'));
      expect(
        await env.useCases.setHidden(env.snapshot, a, hidden: true),
        const Ok<void, Failure>(null),
      );
      expect(zone()!['default_receiving_fund_id'], isNull);
      expect(receivingFundOf(env.snapshot), isNull);
      expect((await env.published()).last, (accepts: false, currency: null));
      expect(
        await env.useCases.setHidden(env.snapshot, a, hidden: false),
        const Ok<void, Failure>(null),
      );
      expect(zone()!['default_receiving_fund_id'], a);
      expect((await env.published()).last, (accepts: true, currency: 'VND'));
    });

    test('deleting the only fund: the default becomes empty; restoring it '
        'makes it the default again', () async {
      final a = await createPrivate(private('A'));
      expect(
        await env.useCases.deleteAccount(env.snapshot, a),
        const Ok<void, Failure>(null),
      );
      expect(fund(a)!['deleted_at'], isNotNull);
      expect(zone()!['default_receiving_fund_id'], isNull);
      expect((await env.published()).last, (accepts: false, currency: null));
      expect(
        await env.useCases.restoreAccount(env.snapshot, a),
        const Ok<void, Failure>(null),
      );
      expect(fund(a)!['deleted_at'], isNull);
      expect(zone()!['default_receiving_fund_id'], a);
      expect((await env.published()).last, (accepts: true, currency: 'VND'));
    });

    test('deleting the default fund with another one left needs the new '
        'default', () async {
      final a = await createPrivate(private('A'));
      final b = await createPrivate(private('B'));
      expect(
        await env.useCases.deleteAccount(env.snapshot, a),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(fund(a)!['deleted_at'], isNull);
      expect(
        await env.useCases.deleteAccount(env.snapshot, a, newDefaultId: b),
        const Ok<void, Failure>(null),
      );
      expect(zone()!['default_receiving_fund_id'], b);
    });

    test('archiving or deleting a fund that is not the default changes no '
        'default', () async {
      final a = await createPrivate(private('A'));
      final b = await createPrivate(private('B'));
      expect(
        await env.useCases.setHidden(env.snapshot, b, hidden: true),
        const Ok<void, Failure>(null),
      );
      expect(env.writer.calls.last.single.companions, isEmpty);
      expect(
        await env.useCases.deleteAccount(env.snapshot, b),
        const Ok<void, Failure>(null),
      );
      expect(env.writer.calls.last.single.companions, isEmpty);
      expect(zone()!['default_receiving_fund_id'], a);
    });

    test('a zone document naming a fund that is no longer valid counts as '
        'no default: the next fund saved becomes it', () async {
      await env.store.dispose();
      env = _Env(
        seed: (server) {
          seedPrivateAccount(
            server,
            account(
              'gone',
              type: AccountType.fund,
              deletedAt: DateTime.utc(2026, 11),
              visibility: const AccountVisibility.private('m1'),
            ),
            membershipId: 'm1',
            householdId: 'h1',
          );
          seedPrivateZone(
            server,
            'gone',
            membershipId: 'm1',
            householdId: 'h1',
          );
        },
      );
      await env.loaded();
      expect(env.snapshot.privateZone?.defaultReceivingFundId, 'gone');
      expect(receivingFundOf(env.snapshot), isNull);
      final id = await createPrivate(private('Mới'));
      expect(env.writer.calls.last.single.companions.single.op, WriteOp.update);
      expect(zone()!['default_receiving_fund_id'], id);
      expect(await env.published(), [(accepts: true, currency: 'VND')]);
    });

    test('restoring the fund the zone document still names makes it the '
        'default again: nothing to write to the zone, published', () async {
      await env.store.dispose();
      env = _Env(
        seed: (server) {
          seedPrivateAccount(
            server,
            account(
              'gone',
              type: AccountType.fund,
              deletedAt: DateTime.utc(2026, 11),
              visibility: const AccountVisibility.private('m1'),
            ),
            membershipId: 'm1',
            householdId: 'h1',
          );
          seedPrivateZone(
            server,
            'gone',
            membershipId: 'm1',
            householdId: 'h1',
          );
        },
      );
      await env.loaded();
      expect(
        await env.useCases.restoreAccount(env.snapshot, 'gone'),
        const Ok<void, Failure>(null),
      );
      expect(env.writer.calls.last.single.companions, isEmpty);
      expect(receivingFundOf(env.snapshot)?.id, 'gone');
      expect(await env.published(), [(accepts: true, currency: 'VND')]);
    });

    test('the scope never changes, and a private account is not a card, a '
        'loan or a gold account', () async {
      final shared = await env.create(
        const AccountDraft(
          type: AccountType.fund,
          name: 'Quỹ chung',
          group: NewDefaultGroup('Quỹ'),
        ),
      );
      final a = await createPrivate(private('A'));
      final calls = env.writer.calls.length;
      expect(
        await env.save(private('Quỹ chung'), accountId: shared),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.save(
          const AccountDraft(
            type: AccountType.fund,
            name: 'A',
            group: NoGroup(),
          ),
          accountId: a,
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      for (final type in AccountType.values) {
        if (privateAccountTypes.contains(type)) continue;
        expect(
          await env.save(
            AccountDraft(
              type: type,
              name: 'Riêng',
              group: const NoGroup(),
              private: true,
            ),
          ),
          isA<Err<void, Failure>>(),
          reason: type.name,
        );
      }
      expect(env.writer.calls, hasLength(calls));
    });

    test('every ordinary type can be private, and its type can change later; '
        'the first one that can receive money is the default', () async {
      AccountDraft of(AccountType type, String name) => AccountDraft(
        type: type,
        name: name,
        group: const NoGroup(),
        private: true,
      );
      final first = await createPrivate(of(AccountType.investment, 'Cổ phiếu'));
      expect(fund(first)!['type'], 'investment');
      expect(env.snapshot.privateZone?.defaultReceivingFundId, isNull);
      final wallet = await createPrivate(of(AccountType.cash, 'Ví riêng'));
      expect(fund(wallet)!['type'], 'cash');
      expect(zone()!['default_receiving_fund_id'], wallet);
      expect(
        await env.save(of(AccountType.savings, 'Ví riêng'), accountId: wallet),
        const Ok<void, Failure>(null),
      );
      expect(fund(wallet)!['type'], 'savings');
      expect(env.doc('accounts/$wallet'), isNull);
      for (final type in privateAccountTypes) {
        await createPrivate(of(type, type.name));
      }
    });

    test('without the membership, a private fund is not saved', () async {
      final useCases = AccountUseCases(env.writer);
      expect(
        await useCases.saveAccount(
          snapshot: env.snapshot,
          draft: private('A'),
          mainCurrency: 'VND',
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(env.writer.calls, isEmpty);
    });

    test(
      'the zone document of another member is refused by the writer',
      () async {
        expect(
          await env.writer.write([
            const LedgerOperation(
              PrivateZoneChange.create(PrivateZone(membershipId: 'm2')),
            ),
          ]),
          isA<Err<List<LedgerBatch>, Failure>>().having(
            (result) => result.error,
            'error',
            const PermissionDeniedFailure(),
          ),
        );
      },
    );

    test(
      'a private fund does not join a group of the shared book, but keeps the '
      'one it was in before Story 24.19',
      () async {
        await env.create(
          const AccountDraft(
            type: AccountType.fund,
            name: 'Quỹ chung',
            group: NewDefaultGroup('Quỹ'),
          ),
        );
        final groupId = defaultGroupFor(AccountType.fund, env.snapshot)!.id;
        final draft = private('Tiết kiệm', group: ExistingGroup(groupId));
        expect(
          await env.save(draft),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        seedPrivateAccount(
          env.server,
          account(
            'old',
            type: AccountType.fund,
            visibility: const AccountVisibility.private('m1'),
            groupId: groupId,
          ),
          membershipId: 'm1',
          householdId: 'h1',
        );
        await pumpEventQueue();
        expect(
          await env.save(draft, accountId: 'old'),
          const Ok<void, Failure>(null),
        );
        expect(fund('old')!['name'], 'Tiết kiệm');
        expect(fund('old')!['group_id'], groupId);
      },
    );

    test('publishes before the server answers, and publishes the previous '
        'state back when it refuses the batch', () async {
      final useCases = AccountUseCases(
        const _RefusingWriter(),
        membershipId: 'm1',
        receiving: env.receiving,
      );
      expect(
        await useCases.saveAccount(
          snapshot: env.snapshot,
          draft: private('A'),
          mainCurrency: 'VND',
        ),
        const Ok<void, Failure>(null),
      );
      expect(await env.published(), [
        (accepts: true, currency: 'VND'),
        (accepts: false, currency: null),
      ]);
    });

    test('a publisher that fails does not fail the use case', () async {
      final useCases = AccountUseCases(
        env.writer,
        membershipId: 'm1',
        receiving: const _ThrowingPublisher(),
      );
      expect(
        await useCases.saveAccount(
          snapshot: env.snapshot,
          draft: private('A'),
          mainCurrency: 'VND',
        ),
        const Ok<void, Failure>(null),
      );
      expect(receivingFundOf(env.snapshot), isNotNull);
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

    test('a group that only a private account uses is deleted; the account '
        'keeps its balance and shows under its type', () async {
      await env.useCases.createGroup(env.snapshot, 'Để dành');
      final groupId = env.lastChanges.single.id;
      const id = 'old';
      seedPrivateAccount(
        env.server,
        account(
          id,
          groupId: groupId,
          visibility: const AccountVisibility.private('m1'),
          initialBalance: vnd(500),
        ),
        membershipId: 'm1',
        householdId: 'h1',
      );
      await pumpEventQueue();
      expect(
        await env.useCases.deleteGroup(env.snapshot, groupId),
        const Ok<void, Failure>(null),
      );
      final section = accountLayout(
        env.snapshot,
        'VND',
        scope: AccountScope.private,
      ).sections.singleWhere((s) => s.entries.isNotEmpty);
      expect(section.key, typeSectionKey(AccountType.bank));
      expect(section.entries.single.account.id, id);
      expect(section.total, vnd(500));
    });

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

  group('delete and restore (Story 3.16)', () {
    final earlier = DateTime.utc(2026, 10);

    /// Cash C (3 expenses, 1 income, a transfer to bank B with a fee),
    /// bank N with a live debit card D (one expense) and a card D2 deleted
    /// before, and an account deleted 400 days ago.
    void seedLedger(MemoryLedgerServer server) {
      for (final item in [
        account(
          'C',
          name: 'Tiền mặt',
          type: AccountType.cash,
          initialBalance: vnd(1000000),
        ),
        account(
          'B',
          name: 'Ngân hàng B',
          sortOrder: 1,
          initialBalance: vnd(500000),
        ),
        account(
          'N',
          name: 'Ngân hàng N',
          sortOrder: 2,
          initialBalance: vnd(2000000),
        ),
        account(
          'D',
          name: 'Thẻ D',
          type: AccountType.debitCard,
          linkedAccountId: 'N',
        ),
        account(
          'D2',
          name: 'Thẻ D2',
          type: AccountType.debitCard,
          linkedAccountId: 'N',
          deletedAt: earlier,
        ),
        account(
          'old',
          name: 'Cũ',
          deletedAt: DateTime.now().toUtc().subtract(const Duration(days: 400)),
        ),
      ]) {
        seedAccount(server, item, householdId: 'h1');
      }
      for (final item in [
        for (var i = 0; i < 3; i++)
          expense('e$i', amount: vnd(10000), account: owned('C')),
        income('i1', amount: vnd(50000), account: owned('C')),
        transfer('t1', amount: vnd(1000000), from: owned('C'), to: owned('B')),
        fee('t1-fee', transferId: 't1', amount: vnd(3300), account: owned('C')),
        expense('d1', amount: vnd(200000), account: owned('D')),
      ]) {
        seedTransaction(server, item, householdId: 'h1');
      }
    }

    setUp(() async {
      await env.store.dispose();
      env = _Env(seed: seedLedger);
      await env.loaded();
    });

    ({int income, int expense}) totals() => incomeExpenseTotals(
      env.snapshot,
      from: fixedDay,
      to: fixedDay,
      mainCurrency: 'VND',
    );

    Set<String> bookIds() => {
      for (final day in bookDays(
        env.snapshot,
        from: fixedDay,
        to: fixedDay,
        mainCurrency: 'VND',
      ))
        for (final entry in day.entries) ...[
          entry.transaction.id,
          ?entry.fee?.id,
        ],
    };

    int balanceOf(String id) => accountBalances(env.snapshot)[id]!.minor;

    test('deleting an account with a transfer: one write of the account '
        'only; its income and expenses leave the book and the totals, the '
        'transfer stays on the other side with its balance; restoring '
        'brings them back', () async {
      final docs = env.transactionDocs;
      expect(totals(), (income: 50000, expense: 233300));
      expect(bookIds(), {'e0', 'e1', 'e2', 'i1', 't1', 't1-fee', 'd1'});
      expect(balanceOf('B'), 1500000);

      expect(
        await env.useCases.deleteAccount(env.snapshot, 'C'),
        const Ok<void, Failure>(null),
      );
      expect(env.writer.calls, hasLength(1));
      expect(env.lastChanges, hasLength(1));
      expect(env.lastChanges.single.op, WriteOp.delete);
      expect(env.lastChanges.single.id, 'C');
      final stored = env.doc('accounts/C')!;
      expect(stored['deleted_at'], isA<DateTime>());
      expect(stored['write_op'], 'delete');
      expect(stored['name'], 'Tiền mặt');
      expect(env.snapshot.account('C')!.deletedAt, isNotNull);
      // Nothing is written to a transaction (AD-11).
      expect(env.transactionDocs, docs);
      expect(totals(), (income: 0, expense: 200000));
      expect(bookIds(), {'t1', 'd1'});
      expect(balanceOf('B'), 1500000);

      expect(
        await env.useCases.restoreAccount(env.snapshot, 'C'),
        const Ok<void, Failure>(null),
      );
      expect(env.writer.calls, hasLength(2));
      expect(env.lastChanges.single.op, WriteOp.restore);
      expect(env.doc('accounts/C')!['deleted_at'], isNull);
      expect(env.doc('accounts/C')!['write_op'], 'restore');
      expect(env.transactionDocs, docs);
      expect(totals(), (income: 50000, expense: 233300));
      expect(bookIds(), {'e0', 'e1', 'e2', 'i1', 't1', 't1-fee', 'd1'});
      expect(balanceOf('B'), 1500000);
    });

    test('a bank account goes with its live debit card in one batch, the '
        'same deletedAt; the card deleted before stays as it was; restoring '
        'the bank brings back only that card', () async {
      final d2 = env.doc('accounts/D2');
      expect(
        await env.useCases.deleteAccount(env.snapshot, 'N'),
        const Ok<void, Failure>(null),
      );
      expect(env.writer.calls, hasLength(1));
      expect(env.writer.calls.single, hasLength(1));
      expect(
        [for (final change in env.lastChanges) (change.op, change.id)],
        [(WriteOp.delete, 'N'), (WriteOp.delete, 'D')],
      );
      final bank = env.doc('accounts/N')!;
      final card = env.doc('accounts/D')!;
      expect(bank['deleted_at'], isA<DateTime>());
      expect(card['deleted_at'], bank['deleted_at']);
      expect(card['write_id'], bank['write_id']);
      expect(env.doc('accounts/D2'), d2);
      // The card's expense hides with it.
      expect(totals().expense, 33300);
      expect(bookIds(), isNot(contains('d1')));

      expect(
        await env.useCases.restoreAccount(env.snapshot, 'N'),
        const Ok<void, Failure>(null),
      );
      expect(
        [for (final change in env.lastChanges) (change.op, change.id)],
        [(WriteOp.restore, 'N'), (WriteOp.restore, 'D')],
      );
      expect(env.doc('accounts/N')!['deleted_at'], isNull);
      expect(env.doc('accounts/D')!['deleted_at'], isNull);
      expect(env.doc('accounts/D2'), d2);
      expect(totals().expense, 233300);
    });

    test('a debit card deleted alone: its expense hides and its bank goes '
        'up by it', () async {
      expect(balanceOf('N'), 1800000);
      expect(
        await env.useCases.deleteAccount(env.snapshot, 'D'),
        const Ok<void, Failure>(null),
      );
      expect(env.lastChanges.map((change) => change.id), ['D']);
      expect(balanceOf('N'), 2000000);
      expect(
        await env.useCases.restoreAccount(env.snapshot, 'D'),
        const Ok<void, Failure>(null),
      );
      expect(balanceOf('N'), 1800000);
    });

    test('a card deleted for good stays so: the bank comes back without '
        'it, and it cannot be restored alone', () async {
      await env.useCases.deleteAccount(env.snapshot, 'N');
      final before = env.snapshot;
      final snapshot = LedgerSnapshot(
        accounts: [
          before.account('N')!,
          before.account('D')!.copyWith(purgedAt: earlier),
        ],
      );
      expect(
        await env.useCases.restoreAccount(snapshot, 'N'),
        const Ok<void, Failure>(null),
      );
      expect([for (final change in env.lastChanges) change.id], ['N']);
      expect(
        await env.useCases.restoreAccount(
          LedgerSnapshot(accounts: [snapshot.account('D')!]),
          'D',
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
    });

    test('a card waits for its deleted bank', () async {
      await env.useCases.deleteAccount(env.snapshot, 'N');
      final calls = env.writer.calls.length;
      expect(
        await env.useCases.restoreAccount(env.snapshot, 'D'),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.useCases.restoreAccount(env.snapshot, 'D2'),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(env.writer.calls, hasLength(calls));
      expect(env.doc('accounts/D')!['deleted_at'], isA<DateTime>());
    });

    test('a hidden account is deleted as usual', () async {
      await env.useCases.setHidden(env.snapshot, 'B', hidden: true);
      expect(env.snapshot.account('B')!.hidden, isTrue);
      expect(
        await env.useCases.deleteAccount(env.snapshot, 'B'),
        const Ok<void, Failure>(null),
      );
      expect(env.snapshot.account('B')!.deletedAt, isNotNull);
      expect(env.doc('accounts/B')!['write_op'], 'delete');
    });

    test('restores an account deleted 400 days ago', () async {
      expect(
        await env.useCases.restoreAccount(env.snapshot, 'old'),
        const Ok<void, Failure>(null),
      );
      expect(env.doc('accounts/old')!['deleted_at'], isNull);
      expect(env.snapshot.account('old')!.deletedAt, isNull);
    });

    test('the wrong state writes nothing', () async {
      expect(
        await env.useCases.deleteAccount(env.snapshot, 'D2'),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.useCases.deleteAccount(env.snapshot, 'missing'),
        const Err<void, Failure>(NotFoundFailure()),
      );
      expect(
        await env.useCases.restoreAccount(env.snapshot, 'C'),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.useCases.restoreAccount(env.snapshot, 'missing'),
        const Err<void, Failure>(NotFoundFailure()),
      );
      expect(env.writer.calls, isEmpty);
    });
  });

  group('transfer as expense (Story 7.7)', () {
    test('is saved for insurance and dropped for a bank account', () async {
      final env = _Env();
      final insurance = await env.create(
        const AccountDraft(
          type: AccountType.insurance,
          name: 'Bảo hiểm',
          group: NewDefaultGroup('Bảo hiểm'),
          transferAsExpense: true,
        ),
      );
      final bank = await env.create(
        const AccountDraft(
          type: AccountType.bank,
          name: 'Bank',
          group: NewDefaultGroup('Ngân hàng'),
          transferAsExpense: true,
        ),
      );
      expect(env.doc('accounts/$insurance')!['transfer_as_expense'], isTrue);
      expect(env.doc('accounts/$bank')!['transfer_as_expense'], isFalse);
    });
  });

  group('secondary currency (Story 7.8)', () {
    const usd = AccountDraft(
      type: AccountType.cash,
      name: 'Ví đô',
      group: NewDefaultGroup('Tiền mặt'),
      initialBalance: 15000,
      currency: 'USD',
    );

    test('a new account keeps the current rate beside its currency', () async {
      final env = _Env();
      expect(
        await env.save(usd, rates: {'USD': '25000.5'}),
        const Ok<void, Failure>(null),
      );
      final account = (env.lastChanges.last as AccountChange).after;
      expect(account.currency, 'USD');
      expect(account.initialFxToMain, '25000.5');
      final stored = env.doc('accounts/${account.id}')!;
      expect(stored['currency'], 'USD');
      expect(stored['initial_balance'], 15000);
      expect(stored['initial_fx_to_main'], '25000.5');
    });

    test('a currency without a rate is refused and writes nothing', () async {
      final env = _Env();
      expect(
        await env.save(usd),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(env.writer.calls, isEmpty);
    });

    test('an unknown currency is refused', () async {
      final env = _Env();
      final result = await env.save(
        const AccountDraft(
          type: AccountType.cash,
          name: 'Ví',
          group: NewDefaultGroup('Tiền mặt'),
          currency: 'JPY',
        ),
        rates: {'JPY': '170'},
      );
      expect(result, const Err<void, Failure>(InvalidDataFailure()));
    });

    test('the main currency is a plain account with no rate', () async {
      final env = _Env();
      final id = await env.create(
        const AccountDraft(
          type: AccountType.cash,
          name: 'Ví',
          group: NewDefaultGroup('Tiền mặt'),
          currency: 'VND',
        ),
      );
      expect(env.doc('accounts/$id')!['currency'], 'VND');
      expect(env.doc('accounts/$id')!['initial_fx_to_main'], isNull);
    });

    test('a fund ignores the currency', () async {
      final env = _Env();
      final result = await env.save(
        const AccountDraft(
          type: AccountType.fund,
          name: 'Quỹ',
          group: NewDefaultGroup('Quỹ'),
          currency: 'USD',
        ),
        rates: {'USD': '25000'},
      );
      expect(result, const Ok<void, Failure>(null));
      final fund = (env.lastChanges.last as AccountChange).after;
      expect(fund.currency, 'VND');
      expect(fund.initialFxToMain, isNull);
    });

    test('editing keeps the currency and the rate of creation', () async {
      final env = _Env();
      await env.save(usd, rates: {'USD': '25000'});
      final id = (env.lastChanges.last as AccountChange).after.id;
      expect(
        await env.save(
          const AccountDraft(
            type: AccountType.cash,
            name: 'Ví đô mới',
            group: NewDefaultGroup('Tiền mặt'),
            initialBalance: 20000,
            currency: 'EUR',
          ),
          accountId: id,
          rates: {'USD': '26000', 'EUR': '27000'},
        ),
        const Ok<void, Failure>(null),
      );
      final after = env.snapshot.account(id)!;
      expect(after.currency, 'USD');
      expect(after.initialFxToMain, '25000');
      expect(after.initialBalance.minor, 20000);
    });
  });

  group('gold accounts and private gold funds (Story 16.2)', () {
    const sharedCode = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';
    const privateCode = 'XAU-GRAM-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2c';
    const othersCode = 'XAU-GRAM-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2d';
    const shared = GoldType(
      code: sharedCode,
      label: 'SJC miếng',
      unit: GoldUnit.chi,
      fxToMain: '8520000',
      visibility: GoldTypeVisibility.shared(),
    );
    const own = GoldType(
      code: privateCode,
      label: 'Nhẫn cưới',
      unit: GoldUnit.gram,
      fxToMain: '2000000',
      visibility: GoldTypeVisibility.private('m1'),
    );
    const others = GoldType(
      code: othersCode,
      label: 'Của người khác',
      unit: GoldUnit.gram,
      fxToMain: '2000000',
      visibility: GoldTypeVisibility.private('m2'),
    );
    final types = {
      for (final t in [shared, own, others]) t.code: t,
    };

    AccountDraft gold({String? code = sharedCode, int quantity = 1000}) =>
        AccountDraft(
          type: AccountType.gold,
          name: 'Vàng nhà',
          initialBalance: quantity,
          group: const NewDefaultGroup('Vàng'),
          currency: code,
        );

    test('creates a gold account with the type code and its price', () async {
      final env = _Env();
      await env.loaded();
      final id = (
        await env.save(gold(), goldTypes: types),
        env.lastChanges,
      ).$2.whereType<AccountChange>().last.after.id;
      final account = env.snapshot.account(id)!;
      expect(account.type, AccountType.gold);
      expect(account.currency, sharedCode);
      expect(account.initialBalance, const Money(1000, sharedCode));
      expect(account.initialFxToMain, '8520000');
      expect(account.visibility, const AccountVisibility.shared());
      expect(creatableAccountTypes, contains(AccountType.gold));
    });

    test('refuses a missing, unknown or private gold type', () async {
      final env = _Env();
      await env.loaded();
      for (final code in [null, 'XAU-CHI-nope', privateCode, 'USD']) {
        expect(
          await env.save(gold(code: code), goldTypes: types),
          const Err<void, Failure>(InvalidDataFailure()),
          reason: '$code',
        );
      }
      expect(env.writer.calls, isEmpty);
    });

    test('a private fund counts gold of a Household or own private type, '
        'and is never the default receiving fund', () async {
      final env = _Env();
      await env.loaded();
      for (final code in [sharedCode, privateCode]) {
        final draft = AccountDraft(
          type: AccountType.fund,
          name: 'Vàng của Lan',
          initialBalance: 300,
          group: const NoGroup(),
          private: true,
          makeDefault: true,
          currency: code,
        );
        expect(
          await env.save(draft, goldTypes: types),
          const Ok<void, Failure>(null),
        );
        final fund = (env.lastChanges.first as AccountChange).after;
        expect(fund.currency, code);
        expect(fund.visibility, const AccountVisibility.private('m1'));
        expect(env.doc('private/m1/accounts/${fund.id}'), isNotNull);
        expect(env.doc('accounts/${fund.id}'), isNull);
        expect(isGoldFund(fund), isTrue);
      }
      expect(env.snapshot.privateZone, isNull);
      expect(receivingFundOf(env.snapshot), isNull);
    });

    test("a private fund refuses another member's private gold type", () async {
      final env = _Env();
      await env.loaded();
      const draft = AccountDraft(
        type: AccountType.fund,
        name: 'Vàng',
        group: NoGroup(),
        private: true,
        currency: othersCode,
      );
      expect(
        await env.save(draft, goldTypes: types),
        const Err<void, Failure>(InvalidDataFailure()),
      );
    });

    test(
      'a shared fund and a gold account never take a private flag',
      () async {
        final env = _Env();
        await env.loaded();
        const draft = AccountDraft(
          type: AccountType.gold,
          name: 'Vàng',
          group: NoGroup(),
          private: true,
          currency: sharedCode,
        );
        expect(
          await env.save(draft, goldTypes: types),
          const Err<void, Failure>(InvalidDataFailure()),
        );
      },
    );
  });
}
