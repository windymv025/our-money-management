import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/gold_type_dto.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../support/ledger_fixtures.dart';

/// One backend under the `LedgerWriter` contract (AD-14): a writer signed
/// in as [uid] with membership [membershipId] as the owner of a fresh
/// household, and a way to read the server around it.
abstract interface class LedgerWriterHarness {
  /// The writer under test.
  LedgerWriter get writer;

  /// The uid of the writer.
  String get uid;

  /// The membership of the writer.
  String get membershipId;

  /// Another active membership of the same household.
  String get otherMembershipId;

  /// Makes [account] known to the writer's account lookup.
  void registerAccount(Account account);

  /// The document at [path] (relative to the household, for example
  /// `transactions/t1`) as the server has it, moments as UTC `DateTime`s;
  /// `null` when there is none.
  Future<Map<String, Object?>?> serverDoc(String path);

  /// Merges [fields] into the server document at [path] (relative to the
  /// household), skipping every check, as a Command or a newer app would.
  Future<void> patchServerDoc(String path, Map<String, Object?> fields);

  /// Sets the writer's device clock.
  void setClock(DateTime now);
}

/// Defines one test of the contract; `test` on `memory/`, `testWidgets` on
/// the Emulator.
typedef ContractTest = void Function(
  String description,
  Future<void> Function() body,
);

void _defaultTest(String description, Future<void> Function() body) =>
    test(description, body);

/// The `LedgerWriter` contract: the cases of the I/O matrix of Story 3.2
/// that reach the server. Each case gets a fresh harness from [create].
void ledgerWriterContract(
  Future<LedgerWriterHarness> Function() create, {
  ContractTest define = _defaultTest,
}) {
  group('LedgerWriter contract', () {
    define('records an income in the shared book', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      final id = newId();
      final batches = await _write(h, clock, [
        // The writer, not the use case, is the creator.
        _create(income(id, amount: vnd(250000), createdBy: 'someone-else')),
      ]);
      final batch = batches.single;
      final doc = await _doc(h, 'transactions/$id');
      expect(doc['kind'], 'income');
      expect(doc['account_id'], 'A');
      expect(doc['to_account_id'], isNull);
      expect(doc['amount'], 250000);
      expect(doc['currency'], 'VND');
      expect(doc['occurred_on'], fixedDay.iso);
      expect(doc['id'], id);
      expect(doc['created_by'], h.uid);
      expect(doc['created_at'], batch.editedAt);
      expect(doc['deleted_at'], isNull);
      _expectStamped(doc, h, batch, WriteOp.create);
      expect(
        await h.serverDoc('private/${h.membershipId}/transactions/$id'),
        isNull,
      );
      final written = (batch.changes.single as TransactionChange).after;
      expect(written.editedAt, batch.editedAt);
      expect(written.updatedBy, h.uid);
    });

    define('writes a transfer and its fee in one batch', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      await _addAccount(h, clock, account('B'));
      final transferId = newId();
      final feeId = newId();
      final batches = await _write(h, clock, [
        LedgerOperation(
          _change(transfer(transferId, amount: vnd(1000000), createdBy: h.uid)),
          companions: [
            _change(
              fee(
                feeId,
                transferId: transferId,
                amount: vnd(3300),
                createdBy: h.uid,
              ),
            ),
          ],
        ),
      ]);
      final batch = batches.single;
      final transferDoc = await _doc(h, 'transactions/$transferId');
      final feeDoc = await _doc(h, 'transactions/$feeId');
      expect(transferDoc['kind'], 'transfer');
      expect(transferDoc['account_id'], 'A');
      expect(transferDoc['to_account_id'], 'B');
      expect(feeDoc['kind'], 'expense');
      expect(feeDoc['fee_of'], transferId);
      expect(feeDoc['origin'], 'fee');
      _expectStamped(transferDoc, h, batch, WriteOp.create);
      _expectStamped(feeDoc, h, batch, WriteOp.create);
    });

    define('an update writes one history entry in the same batch', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      final id = newId();
      final created = await _write(h, clock, [
        _create(expense(id, amount: vnd(50000), createdBy: h.uid)),
      ]);
      final stored = _written(created);
      final updated = await _write(h, clock, [
        LedgerOperation(
          TransactionChange.update(
            before: stored,
            after: stored.copyWith(note: 'lunch'),
          ),
        ),
      ]);
      final batch = updated.single;
      expect(batch.writeId, isNot(created.single.writeId));
      final doc = await _doc(h, 'transactions/$id');
      expect(doc['note'], 'lunch');
      expect(doc['created_by'], h.uid);
      _expectStamped(doc, h, batch, WriteOp.update);
      final historyId = companionId(id, 'history:${batch.writeId}');
      final entry = await _doc(h, 'history/$historyId');
      expect(entry['id'], historyId);
      expect(entry['transaction_id'], id);
      _expectStamped(entry, h, batch, WriteOp.update);
      final before = entry['before']! as Map<String, Object?>;
      final after = entry['after']! as Map<String, Object?>;
      expect(before['note'], '');
      expect(after['note'], 'lunch');
      expect(after['account_id'], 'A');
      expect(after.containsKey('write_id'), isFalse);
      expect(after.containsKey('edited_at'), isFalse);
    });

    define('an edit older than the stored one is refused', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      final id = newId();
      final stored = _written(
        await _write(h, clock, [
          _create(expense(id, amount: vnd(50000), createdBy: h.uid)),
        ]),
      );
      final start = clock.now;
      clock.now = start.add(const Duration(seconds: 2));
      await _write(h, clock, [
        _update(stored, stored.copyWith(note: 'newer')),
      ], tick: false);
      clock.now = start.add(const Duration(seconds: 1));
      final result = await h.writer.write([
        _update(stored, stored.copyWith(note: 'older')),
      ]);
      final batch = _batches(result).single;
      expect(
        await batch.confirmed,
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      expect((await _doc(h, 'transactions/$id'))['note'], 'newer');
      final history = companionId(id, 'history:${batch.writeId}');
      expect(await h.serverDoc('history/$history'), isNull);
    });

    define(
      'a second create of the same ID keeps the first and is confirmed',
      () async {
        final h = await create();
        final clock = _Clock(h);
        await _addAccount(h, clock, account('A'));
        final id = newId();
        await _write(h, clock, [
          _create(
            expense(id, amount: vnd(50000), createdBy: h.uid, note: 'first'),
          ),
        ]);
        await _write(h, clock, [
          _create(
            expense(id, amount: vnd(70000), createdBy: h.uid, note: 'second'),
          ),
        ]);
        final doc = await _doc(h, 'transactions/$id');
        expect(doc['note'], 'first');
        expect(doc['amount'], 50000);
      },
    );

    define(
      'delete and restore change only deleted_at and the protocol',
      () async {
        final h = await create();
        final clock = _Clock(h);
        await _addAccount(h, clock, account('A'));
        final id = newId();
        final stored = _written(
          await _write(h, clock, [
            _create(expense(id, amount: vnd(50000), createdBy: h.uid)),
          ]),
        );
        final original = await _doc(h, 'transactions/$id');

        final deleted = await _write(h, clock, [
          LedgerOperation(TransactionChange.delete(stored)),
        ]);
        final deleteBatch = deleted.single;
        final deletedDoc = await _doc(h, 'transactions/$id');
        expect(deletedDoc['deleted_at'], deleteBatch.editedAt);
        _expectStamped(deletedDoc, h, deleteBatch, WriteOp.delete);
        expect(_withoutProtocol(deletedDoc), _withoutProtocol(original));
        final deleteEntry = await _doc(
          h,
          'history/${companionId(id, 'history:${deleteBatch.writeId}')}',
        );
        expect(deleteEntry['write_op'], 'delete');
        expect(
          (deleteEntry['after']! as Map<String, Object?>)['deleted_at'],
          deleteBatch.editedAt,
        );
        final deletedTransaction = _written(deleted);
        expect(deletedTransaction.deletedAt, deleteBatch.editedAt);

        clock.tick();
        final refused = _batches(
          await h.writer.write([
            _update(deletedTransaction, deletedTransaction.copyWith(note: 'x')),
          ]),
        );
        expect(
          await refused.single.confirmed,
          const Err<void, Failure>(SyncRejectedFailure()),
        );

        final restored = await _write(h, clock, [
          LedgerOperation(TransactionChange.restore(deletedTransaction)),
        ]);
        final restoredDoc = await _doc(h, 'transactions/$id');
        expect(restoredDoc['deleted_at'], isNull);
        _expectStamped(restoredDoc, h, restored.single, WriteOp.restore);
        expect(_withoutProtocol(restoredDoc), _withoutProtocol(original));
        expect(_written(restored).deletedAt, isNull);
      },
    );

    define('a private fund and its zone document go in one batch; the zone '
        'changes its fund later (Story 6.1)', () async {
      final h = await create();
      final clock = _Clock(h);
      final zone = PrivateZone(
        membershipId: h.membershipId,
        defaultReceivingFundId: 'F',
      );
      final created = (await _write(h, clock, [
        LedgerOperation(
          AccountChange.create(_privateFund(h, 'F')),
          companions: [PrivateZoneChange.create(zone)],
        ),
      ])).single;
      h.registerAccount(_privateFund(h, 'F'));
      final doc = await _doc(h, 'private/${h.membershipId}');
      expect(doc['id'], h.membershipId);
      expect(doc['default_receiving_fund_id'], 'F');
      expect(doc['created_by'], h.uid);
      expect(doc['deleted_at'], isNull);
      _expectStamped(doc, h, created, WriteOp.create);
      final updated = (await _write(h, clock, [
        LedgerOperation(
          PrivateZoneChange.update(
            before: zone,
            after: zone.copyWith(defaultReceivingFundId: null),
          ),
        ),
      ])).single;
      final after = await _doc(h, 'private/${h.membershipId}');
      expect(after['default_receiving_fund_id'], isNull);
      expect(after['created_at'], doc['created_at']);
      _expectStamped(after, h, updated, WriteOp.update);
      // Another member's zone document never reaches the server.
      expect(
        await h.writer.write([
          LedgerOperation(
            PrivateZoneChange.create(
              PrivateZone(membershipId: h.otherMembershipId),
            ),
          ),
        ]),
        const Err<List<LedgerBatch>, Failure>(PermissionDeniedFailure()),
      );
    });

    define(
      'an expense on an own private fund stays in the private zone',
      () async {
        final h = await create();
        final clock = _Clock(h);
        await _addAccount(h, clock, _privateFund(h, 'F'));
        final id = newId();
        final batch = (await _write(h, clock, [
          _create(
            expense(
              id,
              amount: vnd(50000),
              account: owned('F'),
              createdBy: h.uid,
            ),
          ),
        ])).single;
        final doc = await _doc(h, 'private/${h.membershipId}/transactions/$id');
        expect(doc['account_id'], 'F');
        _expectStamped(doc, h, batch, WriteOp.create);
        expect(await h.serverDoc('transactions/$id'), isNull);
      },
    );

    define(
      'a transfer from an own fund to a shared account uses the alias',
      () async {
        final h = await create();
        final clock = _Clock(h);
        await _addAccount(h, clock, _privateFund(h, 'F'));
        await _addAccount(h, clock, account('A'));
        final id = newId();
        final batch = (await _write(h, clock, [
          _create(
            transfer(
              id,
              amount: vnd(200000),
              from: owned('F'),
              to: owned('A'),
              createdBy: h.uid,
            ),
          ),
        ])).single;
        final doc = await _doc(h, 'transactions/$id');
        expect(doc['account_id'], 'pf:${h.membershipId}');
        expect(doc['to_account_id'], 'A');
        _expectStamped(doc, h, batch, WriteOp.create);
        final side = await _doc(
          h,
          'private/${h.membershipId}/transfer_sides/$id',
        );
        expect(side['id'], id);
        expect(side['side'], 'source');
        expect(side['fund_id'], 'F');
        _expectStamped(side, h, batch, WriteOp.create);
        expect(
          await h.serverDoc('private/${h.membershipId}/transactions/$id'),
          isNull,
        );
      },
    );

    define(
      'a transfer between two own funds stays private with real IDs',
      () async {
        final h = await create();
        final clock = _Clock(h);
        await _addAccount(h, clock, _privateFund(h, 'F1'));
        await _addAccount(h, clock, _privateFund(h, 'F2'));
        final id = newId();
        final batch = (await _write(h, clock, [
          _create(
            transfer(
              id,
              amount: vnd(200000),
              from: owned('F1'),
              to: owned('F2'),
              createdBy: h.uid,
            ),
          ),
        ])).single;
        final doc = await _doc(h, 'private/${h.membershipId}/transactions/$id');
        expect(doc['account_id'], 'F1');
        expect(doc['to_account_id'], 'F2');
        _expectStamped(doc, h, batch, WriteOp.create);
        expect(await h.serverDoc('transactions/$id'), isNull);
        expect(
          await h.serverDoc('private/${h.membershipId}/transfer_sides/$id'),
          isNull,
        );
      },
    );

    define("a transfer into another member's fund uses their alias", () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      final id = newId();
      final batch = (await _write(h, clock, [
        _create(
          transfer(
            id,
            amount: vnd(200000),
            from: owned('A'),
            to: AccountRef.privateFundOf(h.otherMembershipId),
            createdBy: h.uid,
          ),
        ),
      ])).single;
      final doc = await _doc(h, 'transactions/$id');
      expect(doc['account_id'], 'A');
      expect(doc['to_account_id'], 'pf:${h.otherMembershipId}');
      _expectStamped(doc, h, batch, WriteOp.create);
      expect(
        await h.serverDoc('private/${h.membershipId}/transfer_sides/$id'),
        isNull,
      );
    });

    define("pins a transfer another member made into the writer's fund, "
        'then repins it (Story 6.3)', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, _privateFund(h, 'F1'));
      await _addAccount(h, clock, _privateFund(h, 'F2'));
      final id = newId();
      final pin = TransferSidePin(
        transactionId: id,
        side: FundSide.dest,
        fundId: 'F1',
        createdBy: '',
        createdAt: DateTime.utc(2000),
      );
      final created = (await _write(h, clock, [
        LedgerOperation(TransferSideChange.create(pin)),
      ])).single;
      final path = 'private/${h.membershipId}/transfer_sides/$id';
      final doc = await _doc(h, path);
      expect(doc['side'], 'dest');
      expect(doc['fund_id'], 'F1');
      _expectStamped(doc, h, created, WriteOp.create);
      final stored = (created.changes.single as TransferSideChange).after;
      expect(stored.createdBy, h.uid);

      final repinned = (await _write(h, clock, [
        LedgerOperation(
          TransferSideChange.repin(
            before: stored,
            after: stored.repinned(fundId: 'F2'),
          ),
        ),
      ])).single;
      final after = await _doc(h, path);
      expect(after['fund_id'], 'F2');
      expect(after['side'], 'dest');
      expect(after['write_op'], WriteOp.repin.wireName);
      expect(after['write_id'], repinned.writeId);
      expect(after['created_by'], doc['created_by']);
      expect(after['created_at'], doc['created_at']);
      expect(await repinned.confirmed, const Ok<void, Failure>(null));
    });

    define('accounts go to the shared book or the own private zone', () async {
      final h = await create();
      final clock = _Clock(h);
      final shared = await _addAccount(h, clock, account('A'));
      final private = await _addAccount(h, clock, _privateFund(h, 'F'));
      final sharedDoc = await _doc(h, 'accounts/A');
      expect(sharedDoc['name'], 'Account A');
      expect(sharedDoc['created_by'], h.uid);
      expect(sharedDoc['created_at'], shared.editedAt);
      _expectStamped(sharedDoc, h, shared, WriteOp.create);
      final privateDoc = await _doc(h, 'private/${h.membershipId}/accounts/F');
      expect(privateDoc['type'], 'fund');
      _expectStamped(privateDoc, h, private, WriteOp.create);
      expect(await h.serverDoc('accounts/F'), isNull);
    });

    define(
      'an older account edit is refused, not taken as already there',
      () async {
        final h = await create();
        final clock = _Clock(h);
        final a = account('A');
        await _addAccount(h, clock, a);
        clock.now = clock.now.subtract(const Duration(seconds: 1));
        final batch = _batches(
          await h.writer.write([
            LedgerOperation(
              AccountChange.update(
                before: a,
                after: a.copyWith(name: 'Older'),
              ),
            ),
          ]),
        ).single;
        expect(
          await batch.confirmed,
          const Err<void, Failure>(SyncRejectedFailure()),
        );
        expect((await _doc(h, 'accounts/A'))['name'], 'Account A');
      },
    );

    define('a create batch with one new document is refused when another is '
        'already there', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      await _addAccount(h, clock, account('B'));
      final transferId = newId();
      final created = transfer(transferId, amount: vnd(1000), createdBy: h.uid);
      await _write(h, clock, [_create(created)]);
      final feeId = newId();
      clock.tick();
      final batch = _batches(
        await h.writer.write([
          LedgerOperation(
            _change(created),
            companions: [
              _change(
                fee(
                  feeId,
                  transferId: transferId,
                  amount: vnd(10),
                  createdBy: h.uid,
                ),
              ),
            ],
          ),
        ]),
      ).single;
      expect(
        await batch.confirmed,
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      expect(await h.serverDoc('transactions/$feeId'), isNull);
    });

    define('an update keeps the fields it does not know', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      final id = newId();
      final stored = _written(
        await _write(h, clock, [
          _create(expense(id, amount: vnd(50000), createdBy: h.uid)),
        ]),
      );
      await h.patchServerDoc('transactions/$id', {'future_field': 'kept'});
      await _write(h, clock, [_update(stored, stored.copyWith(note: 'x'))]);
      final doc = await _doc(h, 'transactions/$id');
      expect(doc['future_field'], 'kept');
      expect(doc['note'], 'x');
    });

    define('a group and its first account go in one batch, the group first '
        '(Story 3.4)', () async {
      final h = await create();
      final clock = _Clock(h);
      final group = accountGroup(
        'G',
        name: 'Ngân hàng',
        defaultForType: AccountType.bank,
      );
      final bank = account('A', groupId: 'G', initialBalance: vnd(1000000));
      final batches = await _write(h, clock, [
        LedgerOperation(AccountGroupChange.create(group)),
        LedgerOperation(AccountChange.create(bank)),
      ]);
      h.registerAccount(bank);
      final batch = batches.single;
      expect(batch.changes.map((change) => change.runtimeType), [
        AccountGroupChange,
        AccountChange,
      ]);
      final groupDoc = await _doc(h, 'account_groups/G');
      expect(groupDoc['id'], 'G');
      expect(groupDoc['name'], 'Ngân hàng');
      expect(groupDoc['sort_order'], 0);
      expect(groupDoc['default_for_type'], 'bank');
      expect(groupDoc['deleted_at'], isNull);
      expect(groupDoc['created_by'], h.uid);
      expect(groupDoc['created_at'], batch.editedAt);
      _expectStamped(groupDoc, h, batch, WriteOp.create);
      final accountDoc = await _doc(h, 'accounts/A');
      expect(accountDoc['group_id'], 'G');
      expect(accountDoc['sort_order'], 0);
      _expectStamped(accountDoc, h, batch, WriteOp.create);
      // A group lives in the shared book only, with no edit history.
      expect(
        await h.serverDoc('private/${h.membershipId}/account_groups/G'),
        isNull,
      );
    });

    define('a group is renamed, reordered, deleted and restored; an older '
        'edit is refused (Story 3.4)', () async {
      final h = await create();
      final clock = _Clock(h);
      final group = accountGroup('G', name: 'Tiền mặt');
      await _write(h, clock, [
        LedgerOperation(AccountGroupChange.create(group)),
      ]);
      await h.patchServerDoc('account_groups/G', {'future_field': 'kept'});
      final renamed = group.copyWith(name: 'Ví', sortOrder: 3);
      final update = await _write(h, clock, [
        LedgerOperation(
          AccountGroupChange.update(before: group, after: renamed),
        ),
      ]);
      var doc = await _doc(h, 'account_groups/G');
      expect(doc['name'], 'Ví');
      expect(doc['sort_order'], 3);
      expect(doc['future_field'], 'kept');
      _expectStamped(doc, h, update.single, WriteOp.update);

      clock.now = clock.now.subtract(const Duration(seconds: 5));
      final older = _batches(
        await h.writer.write([
          LedgerOperation(
            AccountGroupChange.update(
              before: renamed,
              after: renamed.copyWith(name: 'Older'),
            ),
          ),
        ]),
      ).single;
      expect(
        await older.confirmed,
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      expect((await _doc(h, 'account_groups/G'))['name'], 'Ví');
      clock.now = clock.now.add(const Duration(seconds: 10));

      final deleted = await _write(h, clock, [
        LedgerOperation(AccountGroupChange.delete(renamed)),
      ]);
      doc = await _doc(h, 'account_groups/G');
      expect(doc['deleted_at'], deleted.single.editedAt);
      expect(doc['name'], 'Ví');
      _expectStamped(doc, h, deleted.single, WriteOp.delete);
      final stored =
          (deleted.single.changes.single as AccountGroupChange).after;
      expect(stored.deletedAt, deleted.single.editedAt);
      await _write(h, clock, [
        LedgerOperation(AccountGroupChange.restore(stored)),
      ]);
      doc = await _doc(h, 'account_groups/G');
      expect(doc['deleted_at'], isNull);
      expect(doc['write_op'], 'restore');
    });

    define('a category and a subcategory are created in the shared book '
        '(Story 3.6)', () async {
      final h = await create();
      final clock = _Clock(h);
      final food = category('F', name: 'Ăn uống', sortOrder: 13);
      final market = category('M', name: 'Đi chợ', parentId: 'F');
      final batches = await _write(h, clock, [
        LedgerOperation(CategoryChange.create(food)),
        LedgerOperation(CategoryChange.create(market)),
      ]);
      final batch = batches.single;
      final doc = await _doc(h, 'categories/M');
      expect(doc['id'], 'M');
      expect(doc['name'], 'Đi chợ');
      expect(doc['kind'], 'expense');
      expect(doc['parent_id'], 'F');
      expect(doc['sort_order'], 0);
      expect(doc['hidden'], false);
      expect(doc['deleted_at'], isNull);
      expect(doc['created_by'], h.uid);
      expect(doc['created_at'], batch.editedAt);
      _expectStamped(doc, h, batch, WriteOp.create);
      expect((await _doc(h, 'categories/F'))['sort_order'], 13);
      // Shared book only, no edit history.
      expect(
        await h.serverDoc('private/${h.membershipId}/categories/M'),
        isNull,
      );
    });

    define('a category is hidden and moved; an older edit and a change of '
        'kind are refused (Story 3.6)', () async {
      final h = await create();
      final clock = _Clock(h);
      final cat = category('C', name: 'Xăng xe');
      await _write(h, clock, [LedgerOperation(CategoryChange.create(cat))]);
      await h.patchServerDoc('categories/C', {'future_field': 'kept'});
      final hidden = cat.copyWith(hidden: true, sortOrder: 4);
      final update = await _write(h, clock, [
        LedgerOperation(CategoryChange.update(before: cat, after: hidden)),
      ]);
      final doc = await _doc(h, 'categories/C');
      expect(doc['hidden'], true);
      expect(doc['sort_order'], 4);
      expect(doc['future_field'], 'kept');
      _expectStamped(doc, h, update.single, WriteOp.update);

      clock.now = clock.now.subtract(const Duration(seconds: 5));
      final older = _batches(
        await h.writer.write([
          LedgerOperation(
            CategoryChange.update(
              before: hidden,
              after: hidden.copyWith(name: 'Older'),
            ),
          ),
        ]),
      ).single;
      expect(
        await older.confirmed,
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      expect((await _doc(h, 'categories/C'))['name'], 'Xăng xe');
      clock.now = clock.now.add(const Duration(seconds: 10));

      // The writer refuses a change of kind before it reaches the server.
      expect(
        await h.writer.write([
          LedgerOperation(
            CategoryChange.update(
              before: hidden,
              after: hidden.copyWith(kind: CategoryKind.income),
            ),
          ),
        ]),
        const Err<List<LedgerBatch>, Failure>(InvalidDataFailure()),
      );
      expect((await _doc(h, 'categories/C'))['kind'], 'expense');
    });

    define('templates are created in the shared book with real account IDs '
        '(Story 3.14)', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      await _addAccount(h, clock, account('B'));
      final market = template('T1', name: 'Đi chợ', accountId: 'A');
      final withdraw = template(
        'T2',
        name: 'Rút tiền',
        kind: TransactionKind.transfer,
        amount: vnd(2000000),
        accountId: 'B',
        toAccountId: 'A',
      );
      final batch = (await _write(h, clock, [
        LedgerOperation(TemplateChange.create(market)),
        LedgerOperation(TemplateChange.create(withdraw)),
      ])).single;
      final doc = await _doc(h, 'templates/T1');
      expect(doc['id'], 'T1');
      expect(doc['name'], 'Đi chợ');
      expect(doc['kind'], 'expense');
      expect(doc['amount'], isNull);
      expect(doc['currency'], isNull);
      expect(doc['account_id'], 'A');
      expect(doc['to_account_id'], isNull);
      expect(doc['category_id'], market.categoryId);
      expect(doc['created_by'], h.uid);
      expect(doc['created_at'], batch.editedAt);
      _expectStamped(doc, h, batch, WriteOp.create);
      final transferDoc = await _doc(h, 'templates/T2');
      expect(transferDoc['kind'], 'transfer');
      expect(transferDoc['amount'], 2000000);
      expect(transferDoc['currency'], 'VND');
      expect(transferDoc['account_id'], 'B');
      expect(transferDoc['to_account_id'], 'A');
      expect(transferDoc['category_id'], isNull);
      // Shared book only.
      expect(
        await h.serverDoc('private/${h.membershipId}/templates/T1'),
        isNull,
      );
    });

    define('a template is edited and deleted; an older edit and a change of '
        'kind are refused (Story 3.14)', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      final coffee = template('T', name: 'Cà phê', accountId: 'A');
      await _write(h, clock, [LedgerOperation(TemplateChange.create(coffee))]);
      await h.patchServerDoc('templates/T', {'future_field': 'kept'});
      final edited = coffee.copyWith(name: 'Cà phê sáng', amount: vnd(45000));
      final update = await _write(h, clock, [
        LedgerOperation(TemplateChange.update(before: coffee, after: edited)),
      ]);
      var doc = await _doc(h, 'templates/T');
      expect(doc['name'], 'Cà phê sáng');
      expect(doc['amount'], 45000);
      expect(doc['future_field'], 'kept');
      _expectStamped(doc, h, update.single, WriteOp.update);

      clock.now = clock.now.subtract(const Duration(seconds: 5));
      final older = _batches(
        await h.writer.write([
          LedgerOperation(
            TemplateChange.update(
              before: edited,
              after: edited.copyWith(name: 'Older'),
            ),
          ),
        ]),
      ).single;
      expect(
        await older.confirmed,
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      expect((await _doc(h, 'templates/T'))['name'], 'Cà phê sáng');
      clock.now = clock.now.add(const Duration(seconds: 10));

      // The writer refuses a change of kind before it reaches the server.
      expect(
        await h.writer.write([
          LedgerOperation(
            TemplateChange.update(
              before: edited,
              after: edited.copyWith(kind: TransactionKind.income),
            ),
          ),
        ]),
        const Err<List<LedgerBatch>, Failure>(InvalidDataFailure()),
      );

      final deleted = await _write(h, clock, [
        LedgerOperation(TemplateChange.delete(edited)),
      ]);
      doc = await _doc(h, 'templates/T');
      expect(doc['deleted_at'], deleted.single.editedAt);
      expect(doc['name'], 'Cà phê sáng');
      expect(doc['kind'], 'expense');
      _expectStamped(doc, h, deleted.single, WriteOp.delete);
    });

    define('recurring rules are created in the shared book with real account '
        'IDs and the creator (Story 8.1)', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      await _addAccount(h, clock, account('B'));
      final tuition = recurringRule(
        'R1',
        accountId: 'A',
        note: 'học phí',
        showMode: RecurrenceShowMode.fromPeriodStart,
      );
      final withdraw = recurringRule(
        'R2',
        kind: TransactionKind.transfer,
        accountId: 'B',
        toAccountId: 'A',
      );
      final batch = (await _write(h, clock, [
        LedgerOperation(RecurringRuleChange.create(tuition)),
        LedgerOperation(RecurringRuleChange.create(withdraw)),
      ])).single;
      final doc = await _doc(h, 'recurring_rules/R1');
      expect(doc['id'], 'R1');
      expect(doc['kind'], 'expense');
      expect(doc['amount'], 2000000);
      expect(doc['currency'], 'VND');
      expect(doc['account_id'], 'A');
      expect(doc['to_account_id'], isNull);
      expect(doc['category_id'], tuition.categoryId);
      expect(doc['interval'], 1);
      expect(doc['unit'], 'month');
      expect(doc['start_on'], '2026-01-05');
      expect(doc['show_mode'], 'from_period_start');
      expect(doc['effective_from'], '2026-01-05');
      expect(doc['version'], 1);
      expect(doc['created_by'], h.uid);
      expect(doc['created_at'], batch.editedAt);
      _expectStamped(doc, h, batch, WriteOp.create);
      final transferDoc = await _doc(h, 'recurring_rules/R2');
      expect(transferDoc['kind'], 'transfer');
      expect(transferDoc['to_account_id'], 'A');
      expect(transferDoc['category_id'], isNull);
      expect(
        await h.serverDoc('private/${h.membershipId}/recurring_rules/R1'),
        isNull,
      );
    });

    define(
      'a recurring rule is edited and deleted; an older edit and a '
      'change of kind are refused, unknown fields are kept (Story 8.1)',
      () async {
        final h = await create();
        final clock = _Clock(h);
        await _addAccount(h, clock, account('A'));
        final tuition = recurringRule('R', accountId: 'A');
        await _write(h, clock, [
          LedgerOperation(RecurringRuleChange.create(tuition)),
        ]);
        await h.patchServerDoc('recurring_rules/R', {'future_field': 'kept'});
        final edited = tuition.copyWith(
          interval: 2,
          version: 2,
          effectiveFrom: CalendarDay(2026, 12, 7),
          createdBy: h.uid,
        );
        final update = await _write(h, clock, [
          LedgerOperation(
            RecurringRuleChange.update(before: tuition, after: edited),
          ),
        ]);
        var doc = await _doc(h, 'recurring_rules/R');
        expect(doc['interval'], 2);
        expect(doc['version'], 2);
        expect(doc['effective_from'], '2026-12-07');
        expect(doc['future_field'], 'kept');
        _expectStamped(doc, h, update.single, WriteOp.update);

        clock.now = clock.now.subtract(const Duration(seconds: 5));
        final older = _batches(
          await h.writer.write([
            LedgerOperation(
              RecurringRuleChange.update(
                before: edited,
                after: edited.copyWith(interval: 9),
              ),
            ),
          ]),
        ).single;
        expect(
          await older.confirmed,
          const Err<void, Failure>(SyncRejectedFailure()),
        );
        expect((await _doc(h, 'recurring_rules/R'))['interval'], 2);
        clock.now = clock.now.add(const Duration(seconds: 10));

        expect(
          await h.writer.write([
            LedgerOperation(
              RecurringRuleChange.update(
                before: edited,
                after: edited.copyWith(kind: TransactionKind.income),
              ),
            ),
          ]),
          const Err<List<LedgerBatch>, Failure>(InvalidDataFailure()),
        );

        final deleted = await _write(h, clock, [
          LedgerOperation(RecurringRuleChange.delete(edited)),
        ]);
        doc = await _doc(h, 'recurring_rules/R');
        expect(doc['deleted_at'], deleted.single.editedAt);
        expect(doc['interval'], 2);
        _expectStamped(doc, h, deleted.single, WriteOp.delete);
      },
    );

    define('an expense on a card and its installment plan are written in one '
        'batch, then the plan is deleted (Story 7.3)', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(
        h,
        clock,
        account('V', type: AccountType.creditCard, statementDay: 20, dueDay: 5),
      );
      final expenseId = newId();
      final plan = InstallmentPlan(
        id: newId(),
        transactionId: expenseId,
        cardAccountId: 'V',
        n: 6,
        startCycle: CalendarDay(2027, 3, 20),
        partAmount: vnd(2000000),
      );
      final batches = await _write(h, clock, [
        LedgerOperation(
          TransactionChange.create(
            expense(expenseId, amount: vnd(12000000), account: owned('V')),
          ),
          companions: [InstallmentPlanChange.create(plan)],
        ),
      ]);
      expect(batches, hasLength(1));
      final batch = batches.single;
      final tx = await _doc(h, 'transactions/$expenseId');
      expect(tx['amount'], 12000000);
      final doc = await _doc(h, 'installment_plans/${plan.id}');
      expect(doc['transaction_id'], expenseId);
      expect(doc['card_account_id'], 'V');
      expect(doc['n'], 6);
      expect(doc['start_cycle'], '2027-03-20');
      expect(doc['part_amount'], 2000000);
      expect(doc['currency'], 'VND');
      expect(doc['created_by'], h.uid);
      expect(doc['write_id'], tx['write_id']);
      _expectStamped(doc, h, batch, WriteOp.create);
      // Shared book only.
      expect(
        await h.serverDoc(
          'private/${h.membershipId}/installment_plans/${plan.id}',
        ),
        isNull,
      );

      final deleted = await _write(h, clock, [
        LedgerOperation(InstallmentPlanChange.delete(plan)),
      ]);
      final after = await _doc(h, 'installment_plans/${plan.id}');
      expect(after['deleted_at'], deleted.single.editedAt);
      expect(after['n'], 6);
      _expectStamped(after, h, deleted.single, WriteOp.delete);
    });

    define('a budget is created under the ID of its pair, updated and soft '
        'deleted in the shared book (Story 10.1)', () async {
      final h = await create();
      final clock = _Clock(h);
      final budget = Budget(
        id: budgetId('food', '2026-12'),
        categoryId: 'food',
        periodLabel: '2026-12',
        amount: vnd(5000000),
      );
      final created = await _write(h, clock, [
        LedgerOperation(BudgetChange.create(budget)),
      ]);
      var doc = await _doc(h, 'budgets/${budget.id}');
      expect(doc['category_id'], 'food');
      expect(doc['period_label'], '2026-12');
      expect(doc['amount'], 5000000);
      expect(doc['currency'], 'VND');
      expect(doc['created_by'], h.uid);
      expect(doc['deleted_at'], isNull);
      _expectStamped(doc, h, created.single, WriteOp.create);
      // Shared book only.
      expect(
        await h.serverDoc('private/${h.membershipId}/budgets/${budget.id}'),
        isNull,
      );

      final edited = Budget(
        id: budget.id,
        categoryId: 'food',
        periodLabel: '2026-12',
        amount: vnd(6000000),
      );
      final updated = await _write(h, clock, [
        LedgerOperation(BudgetChange.update(before: budget, after: edited)),
      ]);
      doc = await _doc(h, 'budgets/${budget.id}');
      expect(doc['amount'], 6000000);
      expect(doc['created_by'], h.uid);
      _expectStamped(doc, h, updated.single, WriteOp.update);

      final deleted = await _write(h, clock, [
        LedgerOperation(BudgetChange.delete(edited)),
      ]);
      doc = await _doc(h, 'budgets/${budget.id}');
      expect(doc['deleted_at'], deleted.single.editedAt);
      expect(doc['amount'], 6000000);
      _expectStamped(doc, h, deleted.single, WriteOp.delete);
    });

    define('refuses a budget with an amount of 0 (Story 10.1)', () async {
      final h = await create();
      final bad = Budget(
        id: budgetId('food', '2026-12'),
        categoryId: 'food',
        periodLabel: '2026-12',
        amount: vnd(0),
      );
      final result = await h.writer.write([
        LedgerOperation(BudgetChange.create(bad)),
      ]);
      expect(result.isErr, isTrue);
      expect(await h.serverDoc('budgets/${bad.id}'), isNull);
    });

    define('writes a day note in the shared book: create, update, delete '
        '(Story 11.3)', () async {
      final h = await create();
      final clock = _Clock(h);
      final note = dayNote('note-1', color: 'chart-3');
      final created = await _write(h, clock, [
        LedgerOperation(DayNoteChange.create(note)),
      ]);
      var doc = await _doc(h, 'day_notes/${note.id}');
      expect(doc['occurred_on'], '2026-12-05');
      expect(doc['text'], 'Sinh nhật mẹ');
      expect(doc['color'], 'chart-3');
      expect(doc['created_by'], h.uid);
      expect(doc['deleted_at'], isNull);
      _expectStamped(doc, h, created.single, WriteOp.create);
      // Shared book only.
      expect(
        await h.serverDoc('private/${h.membershipId}/day_notes/${note.id}'),
        isNull,
      );

      final edited = dayNote('note-1', text: 'Đổi', occurredOn: '2026-12-06');
      final updated = await _write(h, clock, [
        LedgerOperation(DayNoteChange.update(before: note, after: edited)),
      ]);
      doc = await _doc(h, 'day_notes/${note.id}');
      expect(doc['text'], 'Đổi');
      expect(doc['occurred_on'], '2026-12-06');
      expect(doc['color'], isNull);
      expect(doc['created_by'], h.uid);
      _expectStamped(doc, h, updated.single, WriteOp.update);

      final deleted = await _write(h, clock, [
        LedgerOperation(DayNoteChange.delete(edited)),
      ]);
      doc = await _doc(h, 'day_notes/${note.id}');
      expect(doc['deleted_at'], deleted.single.editedAt);
      expect(doc['text'], 'Đổi');
      _expectStamped(doc, h, deleted.single, WriteOp.delete);
    });

    define('refuses a day note with a blank text (Story 11.3)', () async {
      final h = await create();
      final bad = dayNote('note-bad', text: '   ');
      final result = await h.writer.write([
        LedgerOperation(DayNoteChange.create(bad)),
      ]);
      expect(result.isErr, isTrue);
      expect(await h.serverDoc('day_notes/${bad.id}'), isNull);
    });

    define('writes an event and a guest in the shared book: create, update '
        'keeping unknown fields, delete and restore as one document each '
        '(Story 15.1)', () async {
      final h = await create();
      final clock = _Clock(h);
      final e = event('ev-1', budget: vnd(5000000));
      final g = eventGuest('guest-1', eventId: e.id, gift: vnd(1000000));
      final created = await _write(h, clock, [
        LedgerOperation(EventChange.create(e)),
      ]);
      await _write(h, clock, [LedgerOperation(EventGuestChange.create(g))]);
      var doc = await _doc(h, 'events/${e.id}');
      expect(doc['name'], 'Đám cưới An');
      expect(doc['event_type'], 'wedding');
      expect(doc['starts_on'], '2026-12-20');
      expect(doc['budget_amount'], 5000000);
      expect(doc['currency'], 'VND');
      expect(doc['created_by'], h.uid);
      expect(doc['deleted_at'], isNull);
      expect(doc.containsKey('kind'), isFalse);
      _expectStamped(doc, h, created.single, WriteOp.create);
      var guestDoc = await _doc(h, 'event_guests/${g.id}');
      expect(guestDoc['event_id'], e.id);
      expect(guestDoc['gift_amount'], 1000000);
      expect(guestDoc['created_by'], h.uid);
      // Shared book only.
      expect(
        await h.serverDoc('private/${h.membershipId}/events/${e.id}'),
        isNull,
      );
      expect(
        await h.serverDoc('private/${h.membershipId}/event_guests/${g.id}'),
        isNull,
      );

      // A field a later version wrote stays through an update.
      await h.patchServerDoc('events/${e.id}', {'later_field': 'x'});
      final edited = e.copyWith(name: 'Đổi tên', budget: null);
      final updated = await _write(h, clock, [
        LedgerOperation(EventChange.update(before: e, after: edited)),
      ]);
      doc = await _doc(h, 'events/${e.id}');
      expect(doc['name'], 'Đổi tên');
      expect(doc['budget_amount'], isNull);
      expect(doc['later_field'], 'x');
      expect(doc['created_by'], h.uid);
      _expectStamped(doc, h, updated.single, WriteOp.update);

      // Delete and restore touch the event only.
      final guestBefore = await _doc(h, 'event_guests/${g.id}');
      final deleted = await _write(h, clock, [
        LedgerOperation(EventChange.delete(edited)),
      ]);
      doc = await _doc(h, 'events/${e.id}');
      expect(doc['deleted_at'], deleted.single.editedAt);
      expect(doc['name'], 'Đổi tên');
      _expectStamped(doc, h, deleted.single, WriteOp.delete);
      expect(await _doc(h, 'event_guests/${g.id}'), guestBefore);

      final restored = await _write(h, clock, [
        LedgerOperation(
          EventChange.restore(
            edited.copyWith(deletedAt: deleted.single.editedAt),
          ),
        ),
      ]);
      doc = await _doc(h, 'events/${e.id}');
      expect(doc['deleted_at'], isNull);
      _expectStamped(doc, h, restored.single, WriteOp.restore);

      // The guest: update, delete, restore.
      final guestEdited = g.copyWith(companions: 4);
      await _write(h, clock, [
        LedgerOperation(EventGuestChange.update(before: g, after: guestEdited)),
      ]);
      guestDoc = await _doc(h, 'event_guests/${g.id}');
      expect(guestDoc['companions'], 4);
      final guestDeleted = await _write(h, clock, [
        LedgerOperation(EventGuestChange.delete(guestEdited)),
      ]);
      guestDoc = await _doc(h, 'event_guests/${g.id}');
      expect(guestDoc['deleted_at'], guestDeleted.single.editedAt);
      await _write(h, clock, [
        LedgerOperation(
          EventGuestChange.restore(
            guestEdited.copyWith(deletedAt: guestDeleted.single.editedAt),
          ),
        ),
      ]);
      guestDoc = await _doc(h, 'event_guests/${g.id}');
      expect(guestDoc['deleted_at'], isNull);
    });

    define('refuses an invalid event or guest (Story 15.1)', () async {
      final h = await create();
      final badEvent = event('ev-bad', name: '   ');
      final badGuest = eventGuest('guest-bad', companions: 100);
      for (final change in [
        EventChange.create(badEvent),
        EventGuestChange.create(badGuest),
      ]) {
        expect((await h.writer.write([LedgerOperation(change)])).isErr, isTrue);
      }
      expect(await h.serverDoc('events/${badEvent.id}'), isNull);
      expect(await h.serverDoc('event_guests/${badGuest.id}'), isNull);
    });

    define(
      'stores event_id on an income or expense in the shared book and '
      'in a private fund, and keeps it through an edit (Story 15.1)',
      () async {
        final h = await create();
        final clock = _Clock(h);
        await _addAccount(h, clock, account('A'));
        await _addAccount(h, clock, _privateFund(h, 'F'));
        final sharedId = newId();
        final shared = expense(sharedId, amount: vnd(5000), eventId: 'ev-1');
        await _write(h, clock, [_create(shared)]);
        var doc = await _doc(h, 'transactions/$sharedId');
        expect(doc['event_id'], 'ev-1');
        await _write(h, clock, [_update(shared, shared.copyWith(note: 'đổi'))]);
        doc = await _doc(h, 'transactions/$sharedId');
        expect(doc['note'], 'đổi');
        expect(doc['event_id'], 'ev-1');

        final fundId = newId();
        await _write(h, clock, [
          _create(
            income(
              fundId,
              amount: vnd(9000),
              account: owned('F'),
              eventId: 'ev-1',
            ),
          ),
        ]);
        final zoneDoc = await _doc(
          h,
          'private/${h.membershipId}/transactions/$fundId',
        );
        expect(zoneDoc['event_id'], 'ev-1');
        expect(await h.serverDoc('transactions/$fundId'), isNull);
      },
    );

    define('refuses an event_id on a fee (Story 15.1)', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      await _addAccount(h, clock, account('B'));
      final id = newId();
      final result = await h.writer.write([
        LedgerOperation(
          TransactionChange.create(transfer(id, amount: vnd(1000))),
          companions: [
            TransactionChange.create(
              expense(
                companionId(id, 'fee'),
                amount: vnd(10),
                account: owned('A'),
                feeOf: id,
                origin: TransactionOrigin.fee,
                eventId: 'ev-1',
              ),
            ),
          ],
        ),
      ]);
      expect(result.isErr, isTrue);
      expect(await h.serverDoc('transactions/$id'), isNull);
    });

    define('writes receipt photos with the transaction in its zone, then '
        'marks one uploaded and removes one (Story 11.4)', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      await _addAccount(h, clock, _privateFund(h, 'F'));
      Attachment fresh(String id, String transactionId) => Attachment(
        id: id,
        transactionId: transactionId,
        status: AttachmentStatus.pendingUpload,
        editedAt: fixedMoment,
      );

      final sharedId = newId();
      final shared = await _write(h, clock, [
        LedgerOperation(
          TransactionChange.create(expense(sharedId, amount: vnd(5000))),
          companions: [
            AttachmentChange.create(fresh('photo-1', sharedId)),
            AttachmentChange.create(fresh('photo-2', sharedId)),
          ],
        ),
      ]);
      var doc = await _doc(h, 'attachments/photo-1');
      expect(doc['transaction_id'], sharedId);
      expect(doc['status'], 'pending_upload');
      expect(
        doc['path'],
        allOf(startsWith('households/'), endsWith('/attachments/photo-1.jpg')),
      );
      expect(doc['created_by'], h.uid);
      _expectStamped(doc, h, shared.single, WriteOp.create);
      expect(await h.serverDoc('attachments/photo-2'), isNotNull);

      final privateId = newId();
      final privateBatch = await _write(h, clock, [
        LedgerOperation(
          TransactionChange.create(
            expense(privateId, amount: vnd(5000), account: owned('F')),
          ),
          companions: [AttachmentChange.create(fresh('photo-3', privateId))],
        ),
      ]);
      final zone = 'private/${h.membershipId}';
      doc = await _doc(h, '$zone/attachments/photo-3');
      expect(doc['path'], endsWith('/$zone/attachments/photo-3.jpg'));
      _expectStamped(doc, h, privateBatch.single, WriteOp.create);
      expect(await h.serverDoc('attachments/photo-3'), isNull);

      // The upload service marks one uploaded: only the photo is written.
      final stored = (shared.single.changes[1] as AttachmentChange).after;
      final txDocBefore = await _doc(h, 'transactions/$sharedId');
      final uploaded = await _write(h, clock, [
        LedgerOperation(
          AttachmentChange.update(
            before: stored,
            after: stored.copyWith(status: AttachmentStatus.uploaded),
          ),
        ),
      ]);
      doc = await _doc(h, 'attachments/photo-1');
      expect(doc['status'], 'uploaded');
      expect(doc['source_path'], isNull);
      expect(doc['created_by'], h.uid);
      _expectStamped(doc, h, uploaded.single, WriteOp.update);
      expect(await _doc(h, 'transactions/$sharedId'), txDocBefore);

      final removed = await _write(h, clock, [
        LedgerOperation(AttachmentChange.delete(stored)),
      ]);
      doc = await _doc(h, 'attachments/photo-1');
      expect(doc['deleted_at'], removed.single.editedAt);
      _expectStamped(doc, h, removed.single, WriteOp.delete);
    });

    define('refuses a photo of another transaction with the transaction '
        '(Story 11.4)', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      final id = newId();
      final result = await h.writer.write([
        LedgerOperation(
          TransactionChange.create(expense(id, amount: vnd(5000))),
          companions: [
            AttachmentChange.create(
              Attachment(
                id: 'photo-x',
                transactionId: 'another',
                status: AttachmentStatus.pendingUpload,
                editedAt: fixedMoment,
              ),
            ),
          ],
        ),
      ]);
      expect(result.isErr, isTrue);
      expect(await h.serverDoc('transactions/$id'), isNull);
      expect(await h.serverDoc('attachments/photo-x'), isNull);
    });

    define('splits many operations into batches that fit the rules', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      await _addAccount(h, clock, account('B'));
      final ids = [for (var i = 0; i < 3; i++) (newId(), newId())];
      final batches = await _write(h, clock, [
        for (final (transferId, feeId) in ids)
          LedgerOperation(
            _change(transfer(transferId, amount: vnd(1000), createdBy: h.uid)),
            companions: [
              _change(
                fee(
                  feeId,
                  transferId: transferId,
                  amount: vnd(10),
                  createdBy: h.uid,
                ),
              ),
            ],
          ),
      ]);
      expect(batches.length, greaterThanOrEqualTo(2));
      expect(batches.map((b) => b.writeId).toSet(), hasLength(batches.length));
      for (final (transferId, feeId) in ids) {
        final transferDoc = await _doc(h, 'transactions/$transferId');
        final feeDoc = await _doc(h, 'transactions/$feeId');
        expect(feeDoc['write_id'], transferDoc['write_id']);
        final batch = batches.singleWhere(
          (b) => b.writeId == transferDoc['write_id'],
        );
        _expectStamped(transferDoc, h, batch, WriteOp.create);
        _expectStamped(feeDoc, h, batch, WriteOp.create);
      }
      // Five shared incomes cost 4 lookups each: exactly 20, one batch the
      // server still takes.
      final full = await _write(h, clock, [
        for (var i = 0; i < 5; i++)
          _create(income(newId(), amount: vnd(1), createdBy: h.uid)),
      ]);
      expect(full, hasLength(1));
    });

    // Epic 3 retro, B1, B2 and B6: a fee added by an edit of its transfer.
    Future<(Transfer, String)> transferWithoutFee(
      LedgerWriterHarness h,
      _Clock clock,
    ) async {
      await _addAccount(h, clock, account('A'));
      await _addAccount(h, clock, account('B'));
      final id = newId();
      final stored = _written(
        await _write(h, clock, [
          _create(transfer(id, amount: vnd(1000000), createdBy: h.uid)),
        ]),
      );
      return (stored as Transfer, companionId(id, 'fee'));
    }

    LedgerOperation addFee(Transfer before, String feeId, int amount) =>
        LedgerOperation(
          TransactionChange.update(
            before: before,
            after: before.copyWith(note: 'phí $amount'),
          ),
          companions: [
            _change(fee(feeId, transferId: before.id, amount: vnd(amount))),
          ],
        );

    define('a fee added by an edit gets a create history entry in the same '
        'batch', () async {
      final h = await create();
      final clock = _Clock(h);
      final (stored, feeId) = await transferWithoutFee(h, clock);
      final batch = (await _write(h, clock, [
        addFee(stored, feeId, 3300),
      ])).single;
      final feeDoc = await _doc(h, 'transactions/$feeId');
      _expectStamped(feeDoc, h, batch, WriteOp.create);
      final entry = await _doc(
        h,
        'history/${companionId(feeId, 'history:${batch.writeId}')}',
      );
      expect(entry['transaction_id'], feeId);
      expect(entry['write_op'], 'create');
      expect(entry['before'], isNull);
      expect((entry['after']! as Map)['amount'], 3300);
    });

    define('a fee added on two devices: the later edit replaces the fee '
        'the other added', () async {
      final h = await create();
      final clock = _Clock(h);
      final (stored, feeId) = await transferWithoutFee(h, clock);
      await _write(h, clock, [addFee(stored, feeId, 3300)]);
      // The second device did not see that fee and adds its own, later.
      final batch = (await _write(h, clock, [
        addFee(stored, feeId, 5500),
      ])).single;
      final feeDoc = await _doc(h, 'transactions/$feeId');
      expect(feeDoc['amount'], 5500);
      expect(feeDoc['deleted_at'], isNull);
      _expectStamped(feeDoc, h, batch, WriteOp.create);
      expect((await _doc(h, 'transactions/${stored.id}'))['note'], 'phí 5500');
    });

    define('a fee removed by an earlier edit is added back', () async {
      final h = await create();
      final clock = _Clock(h);
      final (stored, feeId) = await transferWithoutFee(h, clock);
      final added = await _write(h, clock, [addFee(stored, feeId, 3300)]);
      final changes = added.single.changes.cast<TransactionChange>();
      final withFee = changes.first.after as Transfer;
      final feeTx = changes.last.after;
      await _write(h, clock, [
        LedgerOperation(
          TransactionChange.update(
            before: withFee,
            after: withFee.copyWith(note: 'không phí'),
          ),
          companions: [TransactionChange.delete(feeTx)],
        ),
      ]);
      expect((await _doc(h, 'transactions/$feeId'))['deleted_at'], isNotNull);

      await _write(h, clock, [addFee(withFee, feeId, 4400)]);

      final feeDoc = await _doc(h, 'transactions/$feeId');
      expect(feeDoc['deleted_at'], isNull);
      expect(feeDoc['amount'], 4400);
      expect(feeDoc['fee_of'], stored.id);
    });

    define('an expense moves into an own fund and back (Story 6.5): the '
        'same ID in its new zone, a tombstone where it was', () async {
      final h = await create();
      final clock = _Clock(h);
      await _addAccount(h, clock, account('A'));
      await _addAccount(h, clock, _privateFund(h, 'F'));
      final id = newId();
      final shared = _written(
        await _write(h, clock, [
          _create(expense(id, amount: vnd(50000), createdBy: h.uid)),
        ]),
      );
      final zonePath = 'private/${h.membershipId}/transactions/$id';

      final out = (await _write(h, clock, [
        LedgerOperation(
          TransactionChange.move(
            before: shared,
            after: (shared as Expense).copyWith(account: owned('F')),
            overTombstone: false,
          ),
        ),
      ])).single;
      final inFund = await _doc(h, zonePath);
      expect(inFund['account_id'], 'F');
      expect(inFund['created_at'], shared.createdAt);
      _expectStamped(inFund, h, out, WriteOp.create);
      final tombstone = await _doc(h, 'transactions/$id');
      expect(tombstone['moved'], isTrue);
      expect(tombstone['deleted_at'], out.editedAt);
      expect(tombstone.containsKey('amount'), isFalse);
      _expectStamped(tombstone, h, out, WriteOp.moveOut);

      final moved = (out.changes.single as TransactionChange).after;
      final back = (await _write(h, clock, [
        LedgerOperation(
          TransactionChange.move(
            before: moved,
            after: (moved as Expense).copyWith(account: owned('A')),
            overTombstone: true,
          ),
        ),
      ])).single;
      final again = await _doc(h, 'transactions/$id');
      expect(again['account_id'], 'A');
      expect(again['amount'], 50000);
      expect(again.containsKey('moved'), isFalse);
      _expectStamped(again, h, back, WriteOp.moveIn);
      expect((await _doc(h, zonePath))['moved'], isTrue);

      // A tombstone is no transaction: no restore of it.
      clock.tick();
      final restore = _batches(
        await h.writer.write([
          LedgerOperation(
            TransactionChange.restore(moved.copyWith(deletedAt: back.editedAt)),
          ),
        ]),
      );
      expect(
        await restore.single.confirmed,
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      expect((await _doc(h, zonePath))['moved'], isTrue);
    });

    define('records a gold income at the stored price (Story 16.1)', () async {
      final h = await create();
      final clock = _Clock(h);
      const code = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      // A Household gold type, as the owner saved it.
      await h.patchServerDoc(
        'currencies/$code',
        goldTypeCreateMap(
          const GoldType(
            code: code,
            label: 'SJC',
            unit: GoldUnit.chi,
            fxToMain: '7000000',
            visibility: GoldTypeVisibility.shared(),
          ),
          serverUpdatedAt: DateTime.now().toUtc(),
        ),
      );
      await _addAccount(h, clock, account('A'));
      final id = newId();
      final batches = await _write(h, clock, [
        _create(
          income(id, amount: const Money(1250, code), fxToMain: '7000000'),
        ),
      ]);
      final doc = await _doc(h, 'transactions/$id');
      expect(doc['amount'], 1250);
      expect(doc['currency'], code);
      expect(doc['fx_to_main'], '7000000');
      _expectStamped(doc, h, batches.single, WriteOp.create);
    });

    define('writes a private gold type in the private zone only '
        '(Story 16.1)', () async {
      final h = await create();
      final clock = _Clock(h);
      const code = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
      final type = GoldType(
        code: code,
        label: 'Vàng riêng',
        unit: GoldUnit.gram,
        fxToMain: '2000000',
        visibility: GoldTypeVisibility.private(h.membershipId),
      );
      final created = await _write(h, clock, [
        LedgerOperation(PrivateGoldTypeChange.create(type)),
      ]);
      expect(await created.single.confirmed, const Ok<void, Failure>(null));
      final path = 'private/${h.membershipId}/currencies/$code';
      final doc = await _doc(h, path);
      expect(doc['kind'], 'gold');
      expect(doc['unit'], 'gram');
      expect(doc['label'], 'Vàng riêng');
      expect(doc['fx_to_main'], '2000000');
      expect(doc['rate_source'], 'manual');
      expect(await h.serverDoc('currencies/$code'), isNull);

      final edited = type.copyWith(label: 'Đổi tên', fxToMain: '2100000');
      final updated = await _write(h, clock, [
        LedgerOperation(
          PrivateGoldTypeChange.update(before: type, after: edited),
        ),
      ]);
      expect(await updated.single.confirmed, const Ok<void, Failure>(null));
      final after = await _doc(h, path);
      expect(after['label'], 'Đổi tên');
      expect(after['fx_to_main'], '2100000');
      expect(after['unit'], 'gram');
    });

    define('refuses a private gold type of another member or a bad one '
        '(Story 16.1)', () async {
      final h = await create();
      const code = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ad';
      GoldType make({
        String? membership,
        String label = 'Riêng',
        String price = '2000000',
        GoldUnit unit = GoldUnit.gram,
      }) => GoldType(
        code: code,
        label: label,
        unit: unit,
        fxToMain: price,
        visibility: GoldTypeVisibility.private(membership ?? h.membershipId),
      );
      Future<Result<List<LedgerBatch>, Failure>> create0(GoldType type) =>
          h.writer.write([LedgerOperation(PrivateGoldTypeChange.create(type))]);
      expect(
        await create0(make(membership: h.otherMembershipId)),
        const Err<List<LedgerBatch>, Failure>(PermissionDeniedFailure()),
      );
      for (final bad in [
        make(label: ''),
        make(label: 'x' * 41),
        make(price: '0'),
        make(price: '1,5'),
        make(unit: GoldUnit.chi),
      ]) {
        expect(
          await create0(bad),
          const Err<List<LedgerBatch>, Failure>(InvalidDataFailure()),
        );
      }
      expect(
        await h.serverDoc('private/${h.membershipId}/currencies/$code'),
        isNull,
      );
    });

    define('writes a private gold fund and a gold expense in the private '
        'zone only (Story 16.2)', () async {
      final h = await create();
      final clock = _Clock(h);
      const code = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
      await _writeOwnGoldType(h, clock, code);
      final fund = account(
        'G',
        type: AccountType.fund,
        initialBalance: const Money(300, code),
        visibility: AccountVisibility.private(h.membershipId),
      );
      await _addAccount(h, clock, fund);
      final stored = await _doc(h, 'private/${h.membershipId}/accounts/G');
      expect(stored['type'], 'fund');
      expect(stored['currency'], code);
      expect(stored['initial_balance'], 300);
      expect(await h.serverDoc('accounts/G'), isNull);

      final id = newId();
      final batch = (await _write(h, clock, [
        _create(
          expense(
            id,
            amount: const Money(50, code),
            account: owned('G'),
            fxToMain: '2000000',
            createdBy: h.uid,
          ),
        ),
      ])).single;
      final doc = await _doc(h, 'private/${h.membershipId}/transactions/$id');
      expect(doc['currency'], code);
      expect(doc['amount'], 50);
      expect(doc['fx_to_main'], '2000000');
      _expectStamped(doc, h, batch, WriteOp.create);
      expect(await h.serverDoc('transactions/$id'), isNull);
    });

    define('a transfer from a shared account into an own private gold fund '
        'carries the pf: alias; the gold side lives in the private zone '
        '(Story 16.2)', () async {
      final h = await create();
      final clock = _Clock(h);
      const code = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
      await _writeOwnGoldType(h, clock, code);
      await _addAccount(h, clock, account('A'));
      await _addAccount(
        h,
        clock,
        account(
          'G',
          type: AccountType.fund,
          initialBalance: const Money(0, code),
          visibility: AccountVisibility.private(h.membershipId),
        ),
      );
      final id = newId();
      final batch = (await _write(h, clock, [
        _create(
          transfer(
            id,
            amount: vnd(4000000),
            from: owned('A'),
            to: owned('G'),
            toAmount: const Money(200, code),
            toFxToMain: '2000000',
            createdBy: h.uid,
          ),
        ),
      ])).single;
      final doc = await _doc(h, 'transactions/$id');
      expect(doc['account_id'], 'A');
      expect(doc['to_account_id'], 'pf:${h.membershipId}');
      expect(doc['currency'], 'VND');
      _expectStamped(doc, h, batch, WriteOp.create);
      // Nothing of the private gold type, the fund or the quantity in the
      // shared document, in any field.
      expect(doc['to_amount'], isNull);
      expect(doc['to_currency'], isNull);
      expect(doc['to_fx_to_main'], isNull);
      for (final value in doc.values) {
        expect('$value', isNot(contains(code)));
      }
      final side = await _doc(
        h,
        'private/${h.membershipId}/transfer_sides/$id',
      );
      expect(side['side'], 'dest');
      expect(side['fund_id'], 'G');
      expect(side['to_amount'], 200);
      expect(side['to_currency'], code);
      expect(side['to_fx_to_main'], '2000000');
      _expectStamped(side, h, batch, WriteOp.create);
    });

    define('editing a transfer into a private gold fund updates the side '
        'only; an edit that drops the gold clears it (Story 16.2)', () async {
      final h = await create();
      final clock = _Clock(h);
      const code = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
      await _writeOwnGoldType(h, clock, code);
      await _addAccount(h, clock, account('A'));
      await _addAccount(
        h,
        clock,
        account(
          'G',
          type: AccountType.fund,
          initialBalance: const Money(0, code),
          visibility: AccountVisibility.private(h.membershipId),
        ),
      );
      final id = newId();
      final created = (await _write(h, clock, [
        _create(
          transfer(
            id,
            amount: vnd(4000000),
            from: owned('A'),
            to: owned('G'),
            toAmount: const Money(200, code),
            toFxToMain: '2000000',
            createdBy: h.uid,
          ),
        ),
      ])).single;
      final before =
          (created.changes.single as TransactionChange).after as Transfer;

      final edited = before.copyWith(
        toAmount: const Money(250, code),
        toFxToMain: '1600000',
      );
      await _write(h, clock, [_update(before, edited)]);
      final side = await _doc(
        h,
        'private/${h.membershipId}/transfer_sides/$id',
      );
      expect(side['to_amount'], 250);
      expect(side['to_currency'], code);
      expect(side['to_fx_to_main'], '1600000');
      final shared = await _doc(h, 'transactions/$id');
      expect(shared['to_amount'], isNull);
      expect(shared['to_currency'], isNull);
      expect(shared['to_fx_to_main'], isNull);
      expect(shared['to_account_id'], 'pf:${h.membershipId}');

      final plain = edited.copyWith(toAmount: null, toFxToMain: null);
      await _write(h, clock, [_update(edited, plain)]);
      final cleared = await _doc(
        h,
        'private/${h.membershipId}/transfer_sides/$id',
      );
      expect(cleared['to_amount'], isNull);
      expect(cleared['to_currency'], isNull);
      expect(cleared['to_fx_to_main'], isNull);
      expect(cleared['fund_id'], 'G');
      expect((await _doc(h, 'transactions/$id'))['to_amount'], isNull);
    });

    define('a private gold fund is never the source of a shared-ledger '
        'transfer (Story 16.2)', () async {
      final h = await create();
      final clock = _Clock(h);
      const code = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
      await _writeOwnGoldType(h, clock, code);
      await _addAccount(h, clock, account('A'));
      await _addAccount(
        h,
        clock,
        account(
          'G',
          type: AccountType.fund,
          initialBalance: const Money(300, code),
          visibility: AccountVisibility.private(h.membershipId),
        ),
      );
      final id = newId();
      clock.tick();
      final result = await h.writer.write([
        _create(
          transfer(
            id,
            amount: const Money(100, code),
            from: owned('G'),
            to: AccountRef.privateFundOf(h.otherMembershipId),
            toAmount: vnd(2000000),
            createdBy: h.uid,
          ),
        ),
      ]);
      expect(result, isA<Err<List<LedgerBatch>, Failure>>());
      expect(await h.serverDoc('transactions/$id'), isNull);
    });
  });
}

/// The device clock of one case, moved one second forward before each
/// write so every write is newer than the one before.
final class _Clock {
  new(this._harness) : _now = DateTime.now().toUtc() {
    _harness.setClock(_now);
  }

  final LedgerWriterHarness _harness;
  DateTime _now;

  DateTime get now => _now;

  set now(DateTime value) {
    _now = value;
    _harness.setClock(value);
  }

  void tick() => now = _now.add(const Duration(seconds: 1));
}

TransactionChange _change(Transaction transaction) =>
    TransactionChange.create(transaction);

LedgerOperation _create(Transaction transaction) =>
    LedgerOperation(TransactionChange.create(transaction));

LedgerOperation _update(Transaction before, Transaction after) =>
    LedgerOperation(TransactionChange.update(before: before, after: after));

/// Writes a private gold type of the writer with the code [code].
Future<void> _writeOwnGoldType(
  LedgerWriterHarness h,
  _Clock clock,
  String code,
) async {
  final type = GoldType(
    code: code,
    label: 'Vàng riêng',
    unit: GoldUnit.gram,
    fxToMain: '2000000',
    visibility: GoldTypeVisibility.private(h.membershipId),
  );
  await _write(h, clock, [LedgerOperation(PrivateGoldTypeChange.create(type))]);
}

Account _privateFund(LedgerWriterHarness h, String id) => account(
  id,
  type: AccountType.fund,
  visibility: AccountVisibility.private(h.membershipId),
);

List<LedgerBatch> _batches(Result<List<LedgerBatch>, Failure> result) =>
    switch (result) {
      Ok(:final value) => value,
      Err(:final error) => fail('expected the write to be planned: $error'),
    };

/// Writes [operations], after a clock tick unless [tick] is false, and
/// expects every batch to be confirmed.
Future<List<LedgerBatch>> _write(
  LedgerWriterHarness h,
  _Clock clock,
  List<LedgerOperation> operations, {
  bool tick = true,
}) async {
  if (tick) clock.tick();
  final batches = _batches(await h.writer.write(operations));
  for (final batch in batches) {
    expect(await batch.confirmed, const Ok<void, Failure>(null));
  }
  return batches;
}

Future<LedgerBatch> _addAccount(
  LedgerWriterHarness h,
  _Clock clock,
  Account account,
) async {
  final batches = await _write(h, clock, [
    LedgerOperation(AccountChange.create(account)),
  ]);
  h.registerAccount(account);
  return batches.single;
}

/// The transaction the single change of [batches] wrote.
Transaction _written(List<LedgerBatch> batches) =>
    (batches.single.changes.single as TransactionChange).after;

Future<Map<String, Object?>> _doc(LedgerWriterHarness h, String path) async {
  final doc = await h.serverDoc(path);
  expect(doc, isNotNull, reason: 'no document at $path');
  return doc!;
}

void _expectStamped(
  Map<String, Object?> doc,
  LedgerWriterHarness h,
  LedgerBatch batch,
  WriteOp op,
) {
  expect(doc['write_op'], op.wireName);
  expect(doc['write_id'], batch.writeId);
  expect(doc['edited_at'], batch.editedAt);
  expect(doc['updated_by'], h.uid);
  expect(doc['schema_version'], 1);
  expect(doc['server_updated_at'], isA<DateTime>());
}

const Set<String> _protocolAndDeletion = {
  'write_op',
  'write_id',
  'edited_at',
  'updated_by',
  'schema_version',
  'server_updated_at',
  'deleted_at',
};

Map<String, Object?> _withoutProtocol(Map<String, Object?> doc) => {
  for (final entry in doc.entries)
    if (!_protocolAndDeletion.contains(entry.key)) entry.key: entry.value,
};
