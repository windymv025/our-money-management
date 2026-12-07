import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/account_group_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/category_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/template_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../support/ledger_fixtures.dart';

/// One backend under the `LedgerStore` contract (AD-14, AD-21): the store
/// of a fresh household whose owner is [uid] with membership
/// [membershipId], the writer of the app ([OptimisticLedgerWriter] on the
/// backend's writer, finding accounts in the store), and a way to reach
/// the server around them.
abstract interface class LedgerStoreHarness {
  /// The store under test.
  LedgerStore get store;

  /// The writer of the app, which shows each batch in [store] at once.
  LedgerWriter get writer;

  /// The uid of the signed-in user.
  String get uid;

  /// The membership of the signed-in user.
  String get membershipId;

  /// Another active membership of the same household.
  String get otherMembershipId;

  /// Cuts the device off the server.
  Future<void> goOffline();

  /// Connects the device to the server again.
  Future<void> goOnline();

  /// Merges [fields] into the server document at [path] (relative to the
  /// household, for example `transactions/t1`), skipping every check, and
  /// stamps `server_updated_at` with the server time, as another device
  /// would.
  Future<void> serverWrite(String path, Map<String, Object?> fields);

  /// The document at [path] (relative to the household) as the server has
  /// it, moments as UTC `DateTime`s; `null` when there is none.
  Future<Map<String, Object?>?> serverDoc(String path);

  /// The first state of [store] that matches [predicate], waiting at most
  /// [timeout].
  Future<LedgerState> waitFor(
    bool Function(LedgerState state) predicate, {
    Duration timeout,
  });

  /// Sets the device clock of [writer].
  void setClock(DateTime now);

  /// Opens a second store of the same household and membership, as on
  /// another device of the same user (Story 6.1). [dispose] disposes it.
  Future<LedgerStore> openSecondStore();

  /// Disposes [store] and leaves the backend as it was (online).
  Future<void> dispose();
}

/// Makes a fresh harness; with [startOffline] the device is cut off the
/// server before the store starts.
typedef LedgerStoreHarnessFactory = Future<LedgerStoreHarness> Function({
  bool startOffline,
});

/// Defines one test of the contract; `test` on `memory/`, `testWidgets` on
/// the Emulator.
typedef StoreContractTest = void Function(
  String description,
  Future<void> Function() body,
);

void _defaultTest(String description, Future<void> Function() body) =>
    test(description, body);

/// The first state of [store] that matches [predicate], waiting at most
/// [timeout]. Harnesses implement `waitFor` with it.
Future<LedgerState> waitForLedger(
  LedgerStore store,
  bool Function(LedgerState state) predicate, {
  Duration timeout = const Duration(seconds: 10),
}) => store.watch().firstWhere(predicate).timeout(timeout);

/// The `LedgerStore` contract: the rows of the I/O matrix of Story 3.3 up
/// to the soft delete, and `serverSynced`. Each case gets a fresh harness
/// from [create].
void ledgerStoreContract(
  LedgerStoreHarnessFactory create, {
  StoreContractTest define = _defaultTest,
}) {
  group('LedgerStore contract', () {
    define('a write made offline shows in the store at once', () async {
      final h = await create();
      addTearDown(h.dispose);
      await h.goOffline();
      final incomeId = newId();
      _batches(
        await h.writer.write([
          LedgerOperation(AccountChange.create(account('A'))),
        ]),
      );
      _batches(
        await h.writer.write([
          LedgerOperation(
            TransactionChange.create(
              income(incomeId, amount: vnd(250000), createdBy: h.uid),
            ),
          ),
        ]),
      );

      // At once, without waiting for anything.
      final snapshot = h.store.current.snapshot;
      expect(snapshot.account('A')?.name, 'Account A');
      final shown = snapshot.transaction(incomeId);
      expect(shown, isA<Income>());
      expect((shown! as Income).account, owned('A'));
      expect(shown.amount, vnd(250000));
      await h.goOnline();
    });

    define('back online the writes reach the server, one per ID', () async {
      final h = await create();
      addTearDown(h.dispose);
      // The account first, online: the Firestore Emulator may check two
      // queued batches out of order (an income before its account), which
      // the real server never does.
      await _addAccount(h, account('A'));
      await h.goOffline();
      final incomeId = newId();
      final expenseId = newId();
      final incomeBatch = _batches(
        await h.writer.write([
          LedgerOperation(
            TransactionChange.create(
              income(incomeId, amount: vnd(250000), createdBy: h.uid),
            ),
          ),
        ]),
      ).single;
      final expenseBatch = _batches(
        await h.writer.write([
          LedgerOperation(
            TransactionChange.create(
              expense(expenseId, amount: vnd(30000), createdBy: h.uid),
            ),
          ),
        ]),
      ).single;
      expect(h.store.current.snapshot.transaction(expenseId), isNotNull);

      await h.goOnline();
      expect(await incomeBatch.confirmed, const Ok<void, Failure>(null));
      expect(await expenseBatch.confirmed, const Ok<void, Failure>(null));
      final stored = await h.serverDoc('transactions/$incomeId');
      expect(stored?['write_id'], incomeBatch.writeId);
      expect(
        (await h.serverDoc('transactions/$expenseId'))?['write_id'],
        expenseBatch.writeId,
      );
      final state = await h.waitFor(
        (state) =>
            state.snapshot.transaction(incomeId)?.editedAt ==
                incomeBatch.editedAt &&
            state.snapshot.transaction(expenseId) != null,
      );
      expect(state.snapshot.accounts.map((a) => a.id), ['A']);
      expect(state.snapshot.transactions.map((t) => t.id).toSet(), {
        incomeId,
        expenseId,
      });
      expect(state.snapshot.transactions, hasLength(2));
      expect(state.snapshot.transaction(incomeId)!.createdBy, h.uid);
    });

    define('a private fund and its zone document written here show in '
        'another store of the same member (Story 6.1)', () async {
      final h = await create();
      addTearDown(h.dispose);
      final fund = account(
        'F',
        type: AccountType.fund,
        visibility: AccountVisibility.private(h.membershipId),
      );
      final zone = PrivateZone(
        membershipId: h.membershipId,
        defaultReceivingFundId: 'F',
      );
      final batches = _batches(
        await h.writer.write([
          LedgerOperation(
            AccountChange.create(fund),
            companions: [PrivateZoneChange.create(zone)],
          ),
        ]),
      );
      // At once in this store.
      expect(h.store.current.snapshot.privateZone, zone);
      for (final batch in batches) {
        expect(await batch.confirmed, const Ok<void, Failure>(null));
      }
      final other = await h.openSecondStore();
      final state = await waitForLedger(
        other,
        (state) => state.snapshot.privateZone?.defaultReceivingFundId == 'F',
      );
      expect(state.snapshot.privateZone, zone);
      expect(
        state.snapshot.account('F')?.visibility,
        AccountVisibility.private(h.membershipId),
      );
    });

    define('a write from another device shows within 5 seconds', () async {
      final h = await create();
      addTearDown(h.dispose);
      await _addAccount(h, account('A'));
      final id = newId();
      final started = DateTime.now();
      await h.serverWrite(
        'transactions/$id',
        _sharedDoc(
          expense(id, amount: vnd(392000), createdBy: 'other-device'),
          accountId: 'A',
        ),
      );
      final state = await h.waitFor(
        (state) => state.snapshot.transaction(id) != null,
        timeout: const Duration(seconds: 5),
      );
      // ignore: avoid_print, the time NFR-2 asks for, as Story 2.8 prints it.
      print('another device: ${DateTime.now().difference(started)}');
      final shown = state.snapshot.transaction(id)! as Expense;
      expect(shown.amount, vnd(392000));
      expect(shown.account, owned('A'));
      expect(shown.createdBy, 'other-device');
      expect(
        state.snapshot.transactions.where((t) => t.id == id),
        hasLength(1),
      );
    });

    define(
      'a private fund and a transfer out of it to the shared book',
      () async {
        final h = await create();
        addTearDown(h.dispose);
        await _addAccount(h, account('A'));
        final fund = account(
          'F',
          type: AccountType.fund,
          visibility: AccountVisibility.private(h.membershipId),
        );
        await _addAccount(h, fund);
        expect(
          h.store.current.snapshot.account('F')?.visibility,
          AccountVisibility.private(h.membershipId),
        );
        final id = newId();
        final batch = _batches(
          await h.writer.write([
            LedgerOperation(
              TransactionChange.create(
                transfer(
                  id,
                  amount: vnd(100000),
                  from: owned('F'),
                  to: owned('A'),
                  createdBy: h.uid,
                ),
              ),
            ),
          ]),
        ).single;
        Transfer shownTransfer(LedgerState state) =>
            state.snapshot.transaction(id)! as Transfer;
        expect(shownTransfer(h.store.current).from, owned('F'));

        expect(await batch.confirmed, const Ok<void, Failure>(null));
        final stored = await h.serverDoc('transactions/$id');
        expect(stored?['account_id'], 'pf:${h.membershipId}');
        final side = await h.serverDoc(
          'private/${h.membershipId}/transfer_sides/$id',
        );
        expect(side?['fund_id'], 'F');
        // The transfer may come before its side, as `PrivateFundOf(me)`
        // for a moment (AD-4): wait for the side.
        final state = await h.waitFor(
          (state) =>
              state.snapshot.transaction(id) != null &&
              state.snapshot.account('F') != null &&
              shownTransfer(state).from == owned('F'),
        );
        expect(shownTransfer(state).from, owned('F'));
        expect(shownTransfer(state).to, owned('A'));
        expect(
          state.snapshot.account('F')!.visibility,
          AccountVisibility.private(h.membershipId),
        );
      },
    );

    define("a transfer into another member's fund", () async {
      final h = await create();
      addTearDown(h.dispose);
      await _addAccount(h, account('A'));
      final id = newId();
      await h.serverWrite(
        'transactions/$id',
        _sharedDoc(
          transfer(
            id,
            amount: vnd(500000),
            from: owned('A'),
            to: AccountRef.privateFundOf(h.otherMembershipId),
            createdBy: 'other-device',
          ),
          accountId: 'A',
          toAccountId: 'pf:${h.otherMembershipId}',
        ),
      );
      final state = await h.waitFor(
        (state) => state.snapshot.transaction(id) != null,
      );
      final shown = state.snapshot.transaction(id)! as Transfer;
      expect(shown.from, owned('A'));
      expect(shown.to, AccountRef.privateFundOf(h.otherMembershipId));
    });

    define('a refused older edit shows the server version', () async {
      final h = await create();
      addTearDown(h.dispose);
      final start = DateTime.now().toUtc();
      h.setClock(start);
      await _addAccount(h, account('A'));
      final id = newId();
      h.setClock(start.add(const Duration(seconds: 1)));
      final created = _batches(
        await h.writer.write([
          LedgerOperation(
            TransactionChange.create(
              expense(id, amount: vnd(50000), createdBy: h.uid, note: 'first'),
            ),
          ),
        ]),
      ).single;
      expect(await created.confirmed, const Ok<void, Failure>(null));
      final stored = (created.changes.single as TransactionChange).after;

      // Another device saved a later edit.
      await h.serverWrite('transactions/$id', {
        'note': 'server',
        LedgerFields.editedAt: start.add(const Duration(seconds: 10)),
        LedgerFields.writeId: newId(),
        LedgerFields.writeOp: WriteOp.update.wireName,
        LedgerFields.updatedBy: 'other-device',
      });
      await h.waitFor((state) => _noteOf(state, id) == 'server');

      // This device edits an older version.
      h.setClock(start.add(const Duration(seconds: 5)));
      final refused = _batches(
        await h.writer.write([
          LedgerOperation(
            TransactionChange.update(
              before: stored,
              after: stored.copyWith(note: 'mine'),
            ),
          ),
        ]),
      ).single;
      expect(
        await refused.confirmed,
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      final state = await h.waitFor((state) => _noteOf(state, id) == 'server');
      expect(state.snapshot.transaction(id)!.updatedBy, 'other-device');
    });

    define('a soft delete keeps the transaction with deleted_at', () async {
      final h = await create();
      addTearDown(h.dispose);
      await _addAccount(h, account('A'));
      final id = newId();
      final created = _batches(
        await h.writer.write([
          LedgerOperation(
            TransactionChange.create(
              expense(id, amount: vnd(50000), createdBy: h.uid),
            ),
          ),
        ]),
      ).single;
      expect(await created.confirmed, const Ok<void, Failure>(null));
      final stored = (created.changes.single as TransactionChange).after;

      final deleted = _batches(
        await h.writer.write([
          LedgerOperation(TransactionChange.delete(stored)),
        ]),
      ).single;
      expect(h.store.current.snapshot.transaction(id)?.deletedAt, isNotNull);
      expect(await deleted.confirmed, const Ok<void, Failure>(null));
      expect((await h.serverDoc('transactions/$id'))?['deleted_at'], isNotNull);
      final state = await h.waitFor(
        (state) =>
            state.snapshot.transaction(id)?.deletedAt == deleted.editedAt,
      );
      expect(state.snapshot.transaction(id)!.amount, vnd(50000));
    });

    define('a group and its account made offline show at once, then reach '
        'the server (Story 3.4)', () async {
      final h = await create();
      addTearDown(h.dispose);
      await h.goOffline();
      final groupId = newId();
      final group = accountGroup(
        groupId,
        name: 'Ngân hàng',
        defaultForType: AccountType.bank,
      );
      final batch = _batches(
        await h.writer.write([
          LedgerOperation(AccountGroupChange.create(group)),
          LedgerOperation(AccountChange.create(account('A', groupId: groupId))),
        ]),
      ).single;

      // At once, without waiting for anything.
      final snapshot = h.store.current.snapshot;
      expect(snapshot.accountGroup(groupId), group);
      expect(snapshot.account('A')?.groupId, groupId);

      await h.goOnline();
      expect(await batch.confirmed, const Ok<void, Failure>(null));
      final stored = await h.serverDoc('account_groups/$groupId');
      expect(stored?['name'], 'Ngân hàng');
      expect(stored?['default_for_type'], 'bank');
      final state = await h.waitFor(
        (state) =>
            state.snapshot.accountGroup(groupId) != null &&
            state.snapshot.accountGroups.length == 1,
      );
      expect(state.snapshot.accountGroup(groupId), group);
    });

    define('a group order from another device shows within 5 seconds '
        '(Story 3.4)', () async {
      final h = await create();
      addTearDown(h.dispose);
      final groupId = newId();
      final stamp = WriteStamp(
        writeOp: WriteOp.create,
        writeId: newId(),
        editedAt: DateTime.now().toUtc(),
        updatedBy: 'other-device',
      );
      await h.serverWrite(
        'account_groups/$groupId',
        AccountGroupDto.fromGroup(
          accountGroup(groupId, name: 'Tiền mặt', sortOrder: 4),
          stamp: stamp,
          createdBy: 'other-device',
          createdAt: stamp.editedAt,
        ).toMap()..remove(LedgerFields.serverUpdatedAt),
      );
      final state = await h.waitFor(
        (state) => state.snapshot.accountGroup(groupId) != null,
        timeout: const Duration(seconds: 5),
      );
      final shown = state.snapshot.accountGroup(groupId)!;
      expect(shown.name, 'Tiền mặt');
      expect(shown.sortOrder, 4);
      expect(shown.defaultForType, isNull);
    });

    define('a category made offline shows at once, then reaches the server '
        '(Story 3.6)', () async {
      final h = await create();
      addTearDown(h.dispose);
      await h.goOffline();
      final id = newId();
      final cat = category(id, name: 'Xăng xe', sortOrder: 13);
      final batch = _batches(
        await h.writer.write([LedgerOperation(CategoryChange.create(cat))]),
      ).single;

      // At once, without waiting for anything.
      expect(h.store.current.snapshot.category(id), cat);

      await h.goOnline();
      expect(await batch.confirmed, const Ok<void, Failure>(null));
      final stored = await h.serverDoc('categories/$id');
      expect(stored?['name'], 'Xăng xe');
      expect(stored?['kind'], 'expense');
      final state = await h.waitFor(
        (state) =>
            state.snapshot.category(id) != null &&
            state.snapshot.categories.length == 1,
      );
      expect(state.snapshot.category(id), cat);
    });

    define('a category order from another device shows within 5 seconds '
        '(Story 3.6)', () async {
      final h = await create();
      addTearDown(h.dispose);
      final id = newId();
      final stamp = WriteStamp(
        writeOp: WriteOp.create,
        writeId: newId(),
        editedAt: DateTime.now().toUtc(),
        updatedBy: 'other-device',
      );
      await h.serverWrite(
        'categories/$id',
        CategoryDto.fromCategory(
          category(id, name: 'Lương', kind: CategoryKind.income, sortOrder: 4),
          stamp: stamp,
          createdBy: 'other-device',
          createdAt: stamp.editedAt,
        ).toMap()..remove(LedgerFields.serverUpdatedAt),
      );
      final state = await h.waitFor(
        (state) => state.snapshot.category(id) != null,
        timeout: const Duration(seconds: 5),
      );
      final shown = state.snapshot.category(id)!;
      expect(shown.name, 'Lương');
      expect(shown.kind, CategoryKind.income);
      expect(shown.sortOrder, 4);
    });

    define('a category deleted with a receiver: one write, the transactions '
        'show under the receiver and the expense total does not change '
        '(Story 3.18)', () async {
      final h = await create();
      addTearDown(h.dispose);
      await _addAccount(h, account('A'));
      final foodId = newId();
      final coffeeId = newId();
      for (final cat in [
        category(foodId, name: 'Ăn uống'),
        category(coffeeId, name: 'Cà phê', parentId: foodId),
      ]) {
        final batch = _batches(
          await h.writer.write([LedgerOperation(CategoryChange.create(cat))]),
        ).single;
        expect(await batch.confirmed, const Ok<void, Failure>(null));
      }
      final spendId = newId();
      final created = _batches(
        await h.writer.write([
          LedgerOperation(
            TransactionChange.create(
              expense(
                spendId,
                amount: vnd(120000),
                categoryId: coffeeId,
                createdBy: h.uid,
              ),
            ),
          ),
        ]),
      ).single;
      expect(await created.confirmed, const Ok<void, Failure>(null));
      int total(LedgerState state) => state.snapshot.transactions
          .whereType<Expense>()
          .where(
            (expense) =>
                state.snapshot.category(expense.categoryId)?.deletedAt == null,
          )
          .fold(0, (sum, expense) => sum + expense.amount.minor);
      expect(total(h.store.current), 120000);

      final coffee = h.store.current.snapshot.category(coffeeId)!;
      final deleted = _batches(
        await h.writer.write([
          LedgerOperation(
            CategoryChange.delete(coffee.copyWith(replacedBy: foodId)),
          ),
        ]),
      ).single;
      // At once: the transaction shows under the receiver.
      final shown = h.store.current.snapshot.transaction(spendId)! as Expense;
      expect(shown.categoryId, foodId);
      expect(total(h.store.current), 120000);
      expect(await deleted.confirmed, const Ok<void, Failure>(null));

      // The server has the deleted category with its receiver and the
      // transaction as it was written: nothing of it was rewritten.
      final storedCategory = await h.serverDoc('categories/$coffeeId');
      expect(storedCategory?['deleted_at'], isNotNull);
      expect(storedCategory?['replaced_by'], foodId);
      final storedExpense = await h.serverDoc('transactions/$spendId');
      expect(storedExpense?['category_id'], coffeeId);

      // Another device that still files under the old category: it shows
      // under the receiver too.
      final lateId = newId();
      await h.serverWrite(
        'transactions/$lateId',
        _sharedDoc(
          expense(
            lateId,
            amount: vnd(30000),
            categoryId: coffeeId,
            createdBy: 'other-device',
          ),
          accountId: 'A',
        ),
      );
      final state = await h.waitFor(
        (state) => state.snapshot.transaction(lateId) != null,
      );
      expect(
        (state.snapshot.transaction(lateId)! as Expense).categoryId,
        foodId,
      );
      expect(total(state), 150000);
    });

    define('a template made offline shows at once, then reaches the server; '
        'a delete shows at once too (Story 3.14)', () async {
      final h = await create();
      addTearDown(h.dispose);
      await h.goOffline();
      final id = newId();
      final market = template(id, name: 'Đi chợ', accountId: 'A');
      final batches = [
        ..._batches(
          await h.writer.write([
            LedgerOperation(AccountChange.create(account('A'))),
          ]),
        ),
        ..._batches(
          await h.writer.write([
            LedgerOperation(TemplateChange.create(market)),
          ]),
        ),
      ];

      // At once, without waiting for anything.
      expect(h.store.current.snapshot.template(id), market);

      await h.goOnline();
      for (final batch in batches) {
        expect(await batch.confirmed, const Ok<void, Failure>(null));
      }
      final stored = await h.serverDoc('templates/$id');
      expect(stored?['name'], 'Đi chợ');
      expect(stored?['kind'], 'expense');
      final state = await h.waitFor(
        (state) =>
            state.snapshot.template(id) != null &&
            state.snapshot.templates.length == 1,
      );
      expect(state.snapshot.template(id), market);

      _batches(
        await h.writer.write([LedgerOperation(TemplateChange.delete(market))]),
      );
      expect(h.store.current.snapshot.template(id)?.deletedAt, isNotNull);
    });

    define('a recurring rule made offline shows at once, then reaches the '
        'server; a delete shows at once too (Story 8.1)', () async {
      final h = await create();
      addTearDown(h.dispose);
      await h.goOffline();
      final id = newId();
      final tuition = recurringRule(id, accountId: 'A');
      final batches = [
        ..._batches(
          await h.writer.write([
            LedgerOperation(AccountChange.create(account('A'))),
          ]),
        ),
        ..._batches(
          await h.writer.write([
            LedgerOperation(RecurringRuleChange.create(tuition)),
          ]),
        ),
      ];

      // At once, without waiting for anything.
      expect(h.store.current.snapshot.recurringRule(id)?.amount, vnd(2000000));

      await h.goOnline();
      for (final batch in batches) {
        expect(await batch.confirmed, const Ok<void, Failure>(null));
      }
      final stored = await h.serverDoc('recurring_rules/$id');
      expect(stored?['kind'], 'expense');
      expect(stored?['interval'], 1);
      final state = await h.waitFor(
        (state) =>
            state.snapshot.recurringRule(id) != null &&
            state.snapshot.recurringRules.length == 1,
      );
      expect(state.snapshot.recurringRule(id)?.version, 1);

      _batches(
        await h.writer.write([
          LedgerOperation(
            RecurringRuleChange.delete(state.snapshot.recurringRule(id)!),
          ),
        ]),
      );
      expect(h.store.current.snapshot.recurringRule(id)?.deletedAt, isNotNull);
    });

    define('a template from another device shows within 5 seconds '
        '(Story 3.14)', () async {
      final h = await create();
      addTearDown(h.dispose);
      final id = newId();
      final stamp = WriteStamp(
        writeOp: WriteOp.create,
        writeId: newId(),
        editedAt: DateTime.now().toUtc(),
        updatedBy: 'other-device',
      );
      await h.serverWrite(
        'templates/$id',
        TemplateDto.fromTemplate(
          template(id, name: 'Cà phê', amount: vnd(45000), sortOrder: 2),
          stamp: stamp,
          createdBy: 'other-device',
          createdAt: stamp.editedAt,
        ).toMap()..remove(LedgerFields.serverUpdatedAt),
      );
      final state = await h.waitFor(
        (state) => state.snapshot.template(id) != null,
        timeout: const Duration(seconds: 5),
      );
      final shown = state.snapshot.template(id)!;
      expect(shown.name, 'Cà phê');
      expect(shown.amount, vnd(45000));
      expect(shown.sortOrder, 2);
    });

    define('serverSynced waits offline and completes once online', () async {
      final h = await create(startOffline: true);
      addTearDown(h.dispose);
      var done = false;
      final synced = h.store
          .serverSynced({
            LedgerChannel.sharedTransactions,
            LedgerChannel.privateTransactions,
          })
          .then((value) {
            done = true;
            return value;
          });
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(done, isFalse);

      await h.goOnline();
      expect(await synced.timeout(const Duration(seconds: 10)), isTrue);
    });
  });
}

String? _noteOf(LedgerState state, String id) =>
    state.snapshot.transaction(id)?.note;

List<LedgerBatch> _batches(Result<List<LedgerBatch>, Failure> result) =>
    switch (result) {
      Ok(:final value) => value,
      Err(:final error) => fail('expected the write to be planned: $error'),
    };

/// Creates [account] through the writer and waits until the server took
/// it.
Future<void> _addAccount(LedgerStoreHarness h, Account account) async {
  final batch = _batches(
    await h.writer.write([LedgerOperation(AccountChange.create(account))]),
  ).single;
  expect(await batch.confirmed, const Ok<void, Failure>(null));
}

/// The shared-book document of [transaction] as another device writes it,
/// with stored sides [accountId] and [toAccountId]; `server_updated_at`
/// is left to the server.
Map<String, Object?> _sharedDoc(
  Transaction transaction, {
  required String accountId,
  String? toAccountId,
}) {
  final stamp = WriteStamp(
    writeOp: WriteOp.create,
    writeId: newId(),
    editedAt: DateTime.now().toUtc(),
    updatedBy: transaction.createdBy,
  );
  return TransactionDto.fromTransaction(
    transaction,
    accountId: accountId,
    toAccountId: toAccountId,
    stamp: stamp,
  ).toMap()..remove(LedgerFields.serverUpdatedAt);
}
