import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/account_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/account_group_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/attachment_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/budget_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/category_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/day_note_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/event_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/event_guest_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/history_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/installment_plan_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/private_zone_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/recurring_rule_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/template_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/transfer_side_dto.dart';
import 'package:our_money/data/firestore/sync/ledger_feed.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../../support/fake_error_reporter.dart';
import '../../../support/ledger_fixtures.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

final DateTime _edited = DateTime.utc(2026, 11, 30, 4);

WriteStamp _stamp(String writeId, int? micros) => WriteStamp(
  writeOp: WriteOp.create,
  writeId: writeId,
  editedAt: _edited,
  updatedBy: 'u1',
  serverUpdatedAt: micros == null
      ? null
      : DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true),
);

/// The stored document of [transaction], its sides stored as [accountId]
/// and [toAccountId], at server time [micros] (`null`: pending).
RawLedgerDoc _txDoc(
  Transaction transaction, {
  int? micros = 100,
  String accountId = 'A',
  String? toAccountId,
  String writeId = 'w1',
}) => RawLedgerDoc(
  transaction.id,
  _withoutPlaceholder(
    TransactionDto.fromTransaction(
      transaction,
      accountId: accountId,
      toAccountId: toAccountId,
      stamp: _stamp(writeId, micros),
    ).toMap(),
  ),
  serverMicros: micros,
);

RawLedgerDoc _accountDoc(Account account, {int? micros = 100}) => RawLedgerDoc(
  account.id,
  _withoutPlaceholder(
    AccountDto.fromAccount(
      account,
      stamp: _stamp('w1', micros),
      createdBy: 'u1',
      createdAt: _edited,
    ).toMap(),
  ),
  serverMicros: micros,
);

RawLedgerDoc _sideDoc(String transferId, String fundId) => RawLedgerDoc(
  transferId,
  TransferSideDto(
    id: transferId,
    side: TransferSide.source,
    fundId: fundId,
    createdBy: 'u1',
    createdAt: _edited,
    stamp: _stamp('w1', 100),
  ).toMap(),
  serverMicros: 100,
);

/// A pending write has `server_updated_at` null when read back.
Map<String, Object?> _withoutPlaceholder(Map<String, Object?> map) => {
  for (final entry in map.entries)
    entry.key: entry.value is ServerTime ? null : entry.value,
};

ChannelSnapshot _server(List<RawLedgerDoc> docs) => ChannelSnapshot(docs);

void main() {
  late LedgerFeed feed;
  late RecordingErrorReporter reporter;
  late List<LedgerSourceState> emitted;

  setUp(() {
    reporter = RecordingErrorReporter();
    feed = LedgerFeed(_scope, reporter: reporter);
    emitted = [];
    feed.states.listen(emitted.add);
  });

  tearDown(() => feed.close());

  group('dedup', () {
    test('the same (id, server_updated_at) again sends nothing', () async {
      final doc = _txDoc(expense('e1', amount: vnd(1)));
      expect(
        feed.apply(LedgerChannel.sharedTransactions, _server([doc])),
        isTrue,
      );
      expect(
        feed.apply(LedgerChannel.sharedTransactions, _server([doc])),
        isFalse,
      );
      await pumpEventQueue();
      expect(emitted, hasLength(1));
    });

    test('a newer server time, or another pending write, is taken', () {
      const channel = LedgerChannel.sharedTransactions;
      feed.apply(channel, _server([_txDoc(expense('e1', amount: vnd(1)))]));
      expect(
        feed.apply(
          channel,
          _server([_txDoc(expense('e1', amount: vnd(2)), micros: 200)]),
        ),
        isTrue,
      );
      expect(feed.state.transactions['e1']!.amount, vnd(2));
      expect(
        feed.apply(
          channel,
          _server([_txDoc(expense('e1', amount: vnd(3)), micros: null)]),
        ),
        isTrue,
      );
      expect(
        feed.apply(
          channel,
          _server([
            _txDoc(expense('e1', amount: vnd(4)), micros: null, writeId: 'w2'),
          ]),
        ),
        isTrue,
      );
      expect(feed.state.transactions['e1']!.amount, vnd(4));
      expect(feed.state.transactionStamps['e1'], EntryStamp('w2', _edited));
    });
  });

  group('mark', () {
    const channel = LedgerChannel.sharedTransactions;

    test('moves only on a snapshot from the server without pending writes, '
        'to its highest server_updated_at', () {
      final docs = [
        _txDoc(expense('e1', amount: vnd(1)), micros: 300),
        _txDoc(expense('e2', amount: vnd(1)), micros: 500),
      ];
      feed.apply(channel, ChannelSnapshot(docs, fromCache: true));
      expect(feed.mark(channel), 0);
      feed.apply(channel, ChannelSnapshot(docs, hasPendingWrites: true));
      expect(feed.mark(channel), 0);
      feed.apply(channel, ChannelSnapshot(docs));
      expect(feed.mark(channel), 500);
    });

    test('never goes back', () {
      feed
        ..startFrom(channel, 900)
        ..startFrom(channel, 100)
        ..apply(
          channel,
          _server([_txDoc(expense('e1', amount: vnd(1)), micros: 400)]),
        );
      expect(feed.mark(channel), 900);
    });

    test('the base from the cache neither loads nor moves the mark', () {
      feed.apply(
        channel,
        ChannelSnapshot(
          [_txDoc(expense('e1', amount: vnd(1)))],
          fromCache: true,
          base: true,
        ),
      );
      expect(feed.state.transactions, contains('e1'));
      expect(feed.state.loadedChannels, isEmpty);
      expect(feed.count(channel), 1);
    });

    test('a cache snapshot loads the channel, a server one syncs it', () {
      feed.apply(channel, const ChannelSnapshot([], fromCache: true));
      expect(feed.state.loadedChannels, {channel});
      expect(feed.state.serverSyncedChannels, isEmpty);
      expect(feed.isServerSynced(channel), isFalse);
      feed.apply(channel, const ChannelSnapshot([]));
      expect(feed.state.serverSyncedChannels, {channel});
    });
  });

  group('entities (AD-4)', () {
    test('accounts take the visibility of their zone', () {
      feed
        ..apply(
          LedgerChannel.sharedAccounts,
          _server([_accountDoc(account('A'))]),
        )
        ..apply(
          LedgerChannel.privateAccounts,
          _server([_accountDoc(account('F', type: AccountType.fund))]),
        );
      expect(
        feed.state.accounts['A']!.visibility,
        const AccountVisibility.shared(),
      );
      expect(
        feed.state.accounts['F']!.visibility,
        const AccountVisibility.private('m1'),
      );
      expect(feed.state.accountStamps['A'], EntryStamp('w1', _edited));
    });

    test('pf:me is the fund of its transfer side once it comes, '
        'PrivateFundOf(me) until then', () {
      final shared = _txDoc(
        transfer('t1', amount: vnd(10), from: owned('F'), to: owned('A')),
        accountId: 'pf:m1',
        toAccountId: 'A',
      );
      feed.apply(LedgerChannel.sharedTransactions, _server([shared]));
      expect(
        (feed.state.transactions['t1']! as Transfer).from,
        const AccountRef.privateFundOf('m1'),
      );
      feed.apply(
        LedgerChannel.privateTransferSides,
        _server([_sideDoc('t1', 'F')]),
      );
      final resolved = feed.state.transactions['t1']! as Transfer;
      expect(resolved.from, owned('F'));
      expect(resolved.to, owned('A'));
    });

    test('keeps the transfer sides as pins, and a destination side with '
        'to_amount gives the transfer what the fund receives (Story 6.3)', () {
      // A transfer of USD into pf:me, pinned to F (in the main currency).
      feed.apply(
        LedgerChannel.sharedTransactions,
        _server([
          _txDoc(
            transfer('t1', amount: usd(10), from: owned('A'), to: owned('F')),
            toAccountId: 'pf:m1',
          ),
        ]),
      );
      expect(feed.state.transferSides, isEmpty);
      final side = TransferSideDto(
        id: 't1',
        side: TransferSide.dest,
        fundId: 'F',
        toAmount: 25000000,
        toCurrency: 'VND',
        toFxToMain: '1',
        createdBy: 'u1',
        createdAt: _edited,
        stamp: _stamp('w2', 100),
      );
      feed.apply(
        LedgerChannel.privateTransferSides,
        _server([RawLedgerDoc('t1', side.toMap(), serverMicros: 100)]),
      );
      final resolved = feed.state.transactions['t1']! as Transfer;
      expect(resolved.to, owned('F'));
      expect(resolved.toAmount, vnd(25000000));
      expect(resolved.toFxToMain, '1');
      expect(feed.state.transferSides['t1'], side.toPin());
      expect(feed.state.transferSideStamps['t1'], EntryStamp('w2', _edited));
      // A source side never gives an amount.
      feed
        ..apply(
          LedgerChannel.sharedTransactions,
          _server([
            _txDoc(
              transfer('t2', amount: vnd(10), from: owned('F'), to: owned('A')),
              accountId: 'pf:m1',
              toAccountId: 'A',
            ),
          ]),
        )
        ..apply(
          LedgerChannel.privateTransferSides,
          _server([_sideDoc('t2', 'F')]),
        );
      expect((feed.state.transactions['t2']! as Transfer).toAmount, isNull);
      expect(feed.state.transferSides['t2']!.side, FundSide.source);
    });

    test("another member's pf: stays PrivateFundOf", () {
      feed.apply(
        LedgerChannel.sharedTransactions,
        _server([
          _txDoc(transfer('t1', amount: vnd(10)), toAccountId: 'pf:m2'),
        ]),
      );
      expect(
        (feed.state.transactions['t1']! as Transfer).to,
        const AccountRef.privateFundOf('m2'),
      );
    });

    test('a transaction in both zones: the live one wins', () {
      final moment = DateTime.utc(2026);
      feed
        ..apply(
          LedgerChannel.sharedTransactions,
          _server([_txDoc(expense('e1', amount: vnd(1), deletedAt: moment))]),
        )
        ..apply(
          LedgerChannel.privateTransactions,
          _server([_txDoc(expense('e1', amount: vnd(2)))]),
        );
      expect(feed.state.transactions['e1']!.amount, vnd(2));
      feed.apply(
        LedgerChannel.privateTransactions,
        _server([
          _txDoc(expense('e1', amount: vnd(2), deletedAt: moment), micros: 200),
        ]),
      );
      expect(feed.state.transactions['e1']!.amount, vnd(2));
    });
  });

  group('moved transactions (Story 6.5, AD-22)', () {
    /// The `move_out` tombstone of [id] at server time [micros].
    RawLedgerDoc tombstone(String id, {int micros = 200}) => RawLedgerDoc(id, {
      LedgerFields.id: id,
      'kind': 'expense',
      LedgerFields.createdBy: 'u1',
      LedgerFields.createdAt: _edited,
      LedgerFields.moved: true,
      LedgerFields.deletedAt: _edited,
      ...WriteStamp(
        writeOp: WriteOp.moveOut,
        writeId: 'w2',
        editedAt: _edited,
        updatedBy: 'u1',
        serverUpdatedAt: DateTime.fromMicrosecondsSinceEpoch(
          micros,
          isUtc: true,
        ),
      ).toMap(),
    }, serverMicros: micros);

    test(
      'a tombstone in the shared book is left out without a report; the '
      'live document of the private zone shows, and its ID is moved',
      () async {
        feed.apply(
          LedgerChannel.sharedTransactions,
          _server([_txDoc(expense('e1', amount: vnd(1)))]),
        );
        expect(feed.state.transactions['e1'], isNotNull);

        feed
          ..apply(LedgerChannel.sharedTransactions, _server([tombstone('e1')]))
          ..apply(
            LedgerChannel.privateTransactions,
            _server([_txDoc(expense('e1', amount: vnd(2)), writeId: 'w2')]),
          );

        expect(feed.state.transactions['e1']!.amount, vnd(2));
        expect(feed.state.transactionStamps['e1']!.writeId, 'w2');
        expect(feed.state.movedTransactionIds, {'e1'});
        expect(feed.count(LedgerChannel.sharedTransactions), 1);
        await pumpEventQueue();
        expect(reporter.recorded, isEmpty);
      },
    );

    test('another member sees the transaction go: only the tombstone '
        'reaches them', () async {
      final other = LedgerFeed(
        const LedgerScope(householdId: 'h1', uid: 'u2', membershipId: 'm2'),
        reporter: reporter,
      );
      addTearDown(other.close);
      other
        ..apply(
          LedgerChannel.sharedTransactions,
          _server([_txDoc(expense('e1', amount: vnd(1)))]),
        )
        ..apply(LedgerChannel.sharedTransactions, _server([tombstone('e1')]));
      expect(other.state.transactions, isEmpty);
      expect(other.state.transactionStamps, isEmpty);
      await pumpEventQueue();
      expect(reporter.recorded, isEmpty);
    });

    test('moved back, the live document replaces the tombstone; the '
        'tombstone of the private zone keeps the ID moved', () {
      feed
        ..apply(LedgerChannel.sharedTransactions, _server([tombstone('e1')]))
        ..apply(
          LedgerChannel.privateTransactions,
          _server([_txDoc(expense('e1', amount: vnd(2)), writeId: 'w2')]),
        )
        ..apply(
          LedgerChannel.sharedTransactions,
          _server([
            _txDoc(expense('e1', amount: vnd(3)), micros: 300, writeId: 'w3'),
          ]),
        )
        ..apply(
          LedgerChannel.privateTransactions,
          _server([tombstone('e1', micros: 300)]),
        );

      expect(feed.state.transactions['e1']!.amount, vnd(3));
      expect(feed.state.transactionStamps['e1']!.writeId, 'w3');
      expect(feed.state.movedTransactionIds, {'e1'});
    });

    test('a full reload without the tombstone (and newer than it) forgets '
        'the moved ID', () {
      feed.apply(LedgerChannel.sharedTransactions, _server([tombstone('e1')]));
      expect(feed.state.movedTransactionIds, {'e1'});
      feed.apply(
        LedgerChannel.sharedTransactions,
        ChannelSnapshot([
          _txDoc(expense('e2', amount: vnd(1)), micros: 500),
        ], replaceAll: true),
      );
      expect(feed.state.movedTransactionIds, isEmpty);
    });
  });

  group('unreadable documents', () {
    test('are left out and reported once, with the collection only', () async {
      const broken = RawLedgerDoc('secret-id', {
        'id': 'secret-id',
        'note': 'Lan lunch 392000',
      }, serverMicros: 100);
      final good = _txDoc(expense('e1', amount: vnd(1)));
      feed
        ..apply(LedgerChannel.sharedTransactions, _server([broken, good]))
        ..apply(
          LedgerChannel.sharedTransactions,
          _server([RawLedgerDoc(broken.id, broken.data, serverMicros: 200)]),
        );
      await pumpEventQueue();
      expect(feed.state.transactions.keys, ['e1']);
      expect(feed.count(LedgerChannel.sharedTransactions), 2);
      final report = reporter.recorded.single;
      expect(report.error, isA<LedgerReadError>());
      expect('${report.error}', 'LedgerReadError(transactions)');
      expect(report.reason, ledgerReadErrorReason);
      expect('${report.error}${report.reason}', isNot(contains('secret')));
    });

    test('a document whose id field differs from its ID is unreadable', () {
      final doc = _txDoc(expense('e1', amount: vnd(1)));
      feed.apply(
        LedgerChannel.sharedTransactions,
        _server([RawLedgerDoc('other', doc.data, serverMicros: 100)]),
      );
      expect(feed.state.transactions, isEmpty);
    });
  });

  group('account groups (Story 3.4)', () {
    const channel = LedgerChannel.sharedAccountGroups;

    RawLedgerDoc groupDoc(
      String id, {
      required int micros,
      int sortOrder = 0,
      String writeId = 'w1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        AccountGroupDto.fromGroup(
          accountGroup(id, sortOrder: sortOrder),
          stamp: _stamp(writeId, micros),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
      ),
      serverMicros: micros,
    );

    test('reads groups with their stamps; a later version replaces one', () {
      feed.apply(channel, _server([groupDoc('G', micros: 100)]));
      expect(feed.state.accountGroups['G'], accountGroup('G'));
      expect(feed.state.accountGroupStamps['G'], EntryStamp('w1', _edited));
      feed.apply(
        channel,
        _server([groupDoc('G', micros: 200, sortOrder: 3, writeId: 'w2')]),
      );
      expect(feed.state.accountGroups['G']!.sortOrder, 3);
      expect(feed.state.accountGroupStamps['G'], EntryStamp('w2', _edited));
      expect(feed.mark(channel), 200);
    });

    test(
      'a private group comes from the zone and is private (Story 24.19)',
      () {
        const private = LedgerChannel.privateAccountGroups;
        feed
          ..apply(channel, _server([groupDoc('G', micros: 100)]))
          ..apply(private, _server([groupDoc('P', micros: 100)]));
        expect(private.isPrivate, isTrue);
        expect(
          channelPath(_scope, private),
          endsWith('/private/${_scope.membershipId}/account_groups'),
        );
        expect(
          feed.state.accountGroups['G']!.visibility,
          const AccountVisibility.shared(),
        );
        expect(
          feed.state.accountGroups['P']!.visibility,
          AccountVisibility.private(_scope.membershipId),
        );
        expect(feed.state.accountGroupStamps['P'], EntryStamp('w1', _edited));
      },
    );

    test('an unreadable group is left out and reported with the collection '
        'only', () async {
      feed.apply(
        channel,
        _server([
          const RawLedgerDoc('G', {'id': 'G', 'name': 'Vàng'}, serverMicros: 1),
        ]),
      );
      await pumpEventQueue();
      expect(feed.state.accountGroups, isEmpty);
      expect(
        '${reporter.recorded.single.error}',
        'LedgerReadError(account_groups)',
      );
    });

    test('a known group that turns unreadable is removed with its stamp', () {
      feed
        ..apply(channel, _server([groupDoc('G', micros: 100)]))
        ..apply(
          channel,
          _server([
            const RawLedgerDoc('G', {
              'id': 'G',
              'name': 'Vàng',
            }, serverMicros: 200),
          ]),
        );
      expect(feed.state.accountGroups, isEmpty);
      expect(feed.state.accountGroupStamps, isEmpty);
    });

    test('a full reload without a known group removes it', () {
      feed
        ..apply(channel, _server([groupDoc('G', micros: 100)]))
        ..apply(
          channel,
          ChannelSnapshot([groupDoc('H', micros: 300)], replaceAll: true),
        );
      expect(feed.state.accountGroups.keys, ['H']);
      expect(feed.state.accountGroupStamps.keys, ['H']);
    });

    test('the channel path is in the shared book', () {
      expect(channelPath(_scope, channel), 'households/h1/account_groups');
      expect(channelCollection(channel), 'account_groups');
    });
  });

  group('categories (Story 3.6)', () {
    const channel = LedgerChannel.sharedCategories;

    RawLedgerDoc categoryDoc(
      String id, {
      required int micros,
      int sortOrder = 0,
      String writeId = 'w1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        CategoryDto.fromCategory(
          category(id, sortOrder: sortOrder),
          stamp: _stamp(writeId, micros),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
      ),
      serverMicros: micros,
    );

    test('reads categories with their stamps; a later version replaces '
        'one', () {
      feed.apply(channel, _server([categoryDoc('C', micros: 100)]));
      expect(feed.state.categories['C'], category('C'));
      expect(feed.state.categoryStamps['C'], EntryStamp('w1', _edited));
      feed.apply(
        channel,
        _server([categoryDoc('C', micros: 200, sortOrder: 3, writeId: 'w2')]),
      );
      expect(feed.state.categories['C']!.sortOrder, 3);
      expect(feed.state.categoryStamps['C'], EntryStamp('w2', _edited));
      expect(feed.mark(channel), 200);
    });

    test('a document without the write protocol (a seed made before Story '
        '3.6) is left out and reported with the collection only', () async {
      feed.apply(
        channel,
        _server([
          const RawLedgerDoc('C', {
            'id': 'C',
            'name': 'Ăn uống',
            'kind': 'expense',
          }, serverMicros: 1),
        ]),
      );
      await pumpEventQueue();
      expect(feed.state.categories, isEmpty);
      expect(
        '${reporter.recorded.single.error}',
        'LedgerReadError(categories)',
      );
    });

    test('a known category that turns unreadable, or is missing from a full '
        'reload, is removed with its stamp', () {
      feed
        ..apply(channel, _server([categoryDoc('C', micros: 100)]))
        ..apply(
          channel,
          _server([
            const RawLedgerDoc('C', {'id': 'C'}, serverMicros: 200),
          ]),
        );
      expect(feed.state.categories, isEmpty);
      expect(feed.state.categoryStamps, isEmpty);
      feed
        ..apply(channel, _server([categoryDoc('D', micros: 300)]))
        ..apply(
          channel,
          ChannelSnapshot([categoryDoc('E', micros: 400)], replaceAll: true),
        );
      expect(feed.state.categories.keys, ['E']);
      expect(feed.state.categoryStamps.keys, ['E']);
    });

    test('the channel path is in the shared book', () {
      expect(channelPath(_scope, channel), 'households/h1/categories');
      expect(channelCollection(channel), 'categories');
      expect(channel.isPrivate, isFalse);
    });
  });

  group('templates (Story 3.14)', () {
    const channel = LedgerChannel.sharedTemplates;

    RawLedgerDoc templateDoc(
      String id, {
      required int micros,
      String name = 'Đi chợ',
      String writeId = 'w1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        TemplateDto.fromTemplate(
          template(id, name: name),
          stamp: _stamp(writeId, micros),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
      ),
      serverMicros: micros,
    );

    test('reads templates with their stamps; a later version replaces one', () {
      feed.apply(channel, _server([templateDoc('T', micros: 100)]));
      expect(feed.state.templates['T'], template('T', name: 'Đi chợ'));
      expect(feed.state.templateStamps['T'], EntryStamp('w1', _edited));
      feed.apply(
        channel,
        _server([templateDoc('T', micros: 200, name: 'Cà phê', writeId: 'w2')]),
      );
      expect(feed.state.templates['T']!.name, 'Cà phê');
      expect(feed.state.templateStamps['T'], EntryStamp('w2', _edited));
      expect(feed.mark(channel), 200);
    });

    test('an unreadable template is left out, reported with the collection '
        'only, and removes a known one', () async {
      feed
        ..apply(channel, _server([templateDoc('T', micros: 100)]))
        ..apply(
          channel,
          _server([
            const RawLedgerDoc('T', {
              'id': 'T',
              'name': 'Đi chợ',
            }, serverMicros: 200),
          ]),
        );
      await pumpEventQueue();
      expect(feed.state.templates, isEmpty);
      expect(feed.state.templateStamps, isEmpty);
      expect('${reporter.recorded.single.error}', 'LedgerReadError(templates)');
    });

    test('the channel path is in the shared book', () {
      expect(channelPath(_scope, channel), 'households/h1/templates');
      expect(channelCollection(channel), 'templates');
      expect(channel.isPrivate, isFalse);
    });

    test('private templates (Story 6.2) are read with their stamps, merged '
        'with the shared ones, and forgotten when removed', () {
      const private = LedgerChannel.privateTemplates;
      expect(private.isPrivate, isTrue);
      expect(channelCollection(private), 'templates');
      expect(
        channelPath(_scope, private),
        'households/h1/private/m1/templates',
      );

      feed
        ..apply(channel, _server([templateDoc('T', micros: 100)]))
        ..apply(
          private,
          _server([templateDoc('P', micros: 150, name: 'Quỹ', writeId: 'w2')]),
        );
      expect(feed.state.templates.keys.toSet(), {'T', 'P'});
      expect(feed.state.templates['P'], template('P', name: 'Quỹ'));
      expect(feed.state.templateStamps['P'], EntryStamp('w2', _edited));
      expect(feed.mark(private), 150);
      expect(feed.count(private), 1);

      // A full read without P forgets it.
      feed.apply(
        private,
        ChannelSnapshot([templateDoc('Q', micros: 300)], replaceAll: true),
      );
      expect(feed.state.templates.keys.toSet(), {'T', 'Q'});
      expect(feed.state.templateStamps.keys.toSet(), {'T', 'Q'});
    });

    test('the first load waits for the private templates too', () {
      for (final other in LedgerChannel.values) {
        if (other == LedgerChannel.privateTemplates) continue;
        feed.apply(other, _server(const []));
      }
      expect(
        feed.state.loadedChannels,
        isNot(contains(LedgerChannel.privateTemplates)),
      );
      feed.apply(LedgerChannel.privateTemplates, _server(const []));
      expect(feed.state.loadedChannels, containsAll(LedgerChannel.values));
    });
  });

  group('recurring rules (Story 8.1)', () {
    const channel = LedgerChannel.sharedRecurringRules;
    const private = LedgerChannel.privateRecurringRules;

    RawLedgerDoc ruleDoc(
      String id, {
      required int micros,
      int amount = 2000000,
      String writeId = 'w1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        RecurringRuleDto.fromRule(
          recurringRule(id, amount: vnd(amount)),
          stamp: _stamp(writeId, micros),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
      ),
      serverMicros: micros,
    );

    test('reads rules with their stamps; a later version replaces one', () {
      feed.apply(channel, _server([ruleDoc('R', micros: 100)]));
      expect(feed.state.recurringRules['R'], recurringRule('R'));
      expect(feed.state.recurringRuleStamps['R'], EntryStamp('w1', _edited));
      feed.apply(
        channel,
        _server([ruleDoc('R', micros: 200, amount: 2500000, writeId: 'w2')]),
      );
      expect(feed.state.recurringRules['R']!.amount, vnd(2500000));
      expect(feed.state.recurringRuleStamps['R'], EntryStamp('w2', _edited));
      expect(feed.mark(channel), 200);
    });

    test('an unreadable rule is left out, reported with the collection '
        'only, and removes a known one', () async {
      feed
        ..apply(channel, _server([ruleDoc('R', micros: 100)]))
        ..apply(
          channel,
          _server([
            const RawLedgerDoc('R', {
              'id': 'R',
              'kind': 'expense',
            }, serverMicros: 200),
          ]),
        );
      await pumpEventQueue();
      expect(feed.state.recurringRules, isEmpty);
      expect(feed.state.recurringRuleStamps, isEmpty);
      expect(
        '${reporter.recorded.single.error}',
        'LedgerReadError(recurring_rules)',
      );
    });

    test('the channel paths: shared book and private zone', () {
      expect(channelPath(_scope, channel), 'households/h1/recurring_rules');
      expect(channelCollection(channel), 'recurring_rules');
      expect(channel.isPrivate, isFalse);
      expect(private.isPrivate, isTrue);
      expect(channelCollection(private), 'recurring_rules');
      expect(
        channelPath(_scope, private),
        'households/h1/private/m1/recurring_rules',
      );
    });

    test('private rules are merged with the shared ones, and forgotten when '
        'removed', () {
      feed
        ..apply(channel, _server([ruleDoc('R', micros: 100)]))
        ..apply(private, _server([ruleDoc('P', micros: 150, writeId: 'w2')]));
      expect(feed.state.recurringRules.keys.toSet(), {'R', 'P'});
      expect(feed.state.recurringRuleStamps['P'], EntryStamp('w2', _edited));
      expect(feed.mark(private), 150);

      feed.apply(
        private,
        ChannelSnapshot([ruleDoc('Q', micros: 300)], replaceAll: true),
      );
      expect(feed.state.recurringRules.keys.toSet(), {'R', 'Q'});
      expect(feed.state.recurringRuleStamps.keys.toSet(), {'R', 'Q'});
    });

    test('the first load waits for both rule channels', () {
      for (final other in LedgerChannel.values) {
        if (other == private) continue;
        feed.apply(other, _server(const []));
      }
      expect(feed.state.loadedChannels, isNot(contains(private)));
      feed.apply(private, _server(const []));
      expect(feed.state.loadedChannels, containsAll(LedgerChannel.values));
    });
  });

  group('replaceAll', () {
    const channel = LedgerChannel.sharedTransactions;

    test('replaces the channel, keeping what is newer than the read', () {
      feed
        ..apply(
          channel,
          _server([
            _txDoc(expense('old', amount: vnd(1))),
            _txDoc(expense('changed', amount: vnd(1))),
            _txDoc(expense('pending', amount: vnd(1)), micros: null),
            _txDoc(expense('later', amount: vnd(1)), micros: 900),
            _txDoc(expense('newer', amount: vnd(5)), micros: 800),
          ]),
        )
        ..apply(
          channel,
          ChannelSnapshot([
            _txDoc(expense('changed', amount: vnd(2)), micros: 300),
            _txDoc(expense('missed', amount: vnd(3)), micros: 50),
            _txDoc(expense('newer', amount: vnd(4)), micros: 500),
          ], replaceAll: true),
        );
      final transactions = feed.state.transactions;
      expect(transactions.keys.toSet(), {
        'changed',
        'missed',
        'pending',
        'later',
        'newer',
      });
      expect(transactions['changed']!.amount, vnd(2));
      expect(transactions['newer']!.amount, vnd(5));
      expect(feed.count(channel), 5);
    });
  });

  test('watch sends the state first, then every change', () async {
    feed.apply(
      LedgerChannel.sharedAccounts,
      _server([_accountDoc(account('A'))]),
    );
    final seen = <LedgerSourceState>[];
    final subscription = feed.watch().listen(seen.add);
    await pumpEventQueue();
    feed.apply(
      LedgerChannel.sharedAccounts,
      _server([_accountDoc(account('B'))]),
    );
    await pumpEventQueue();
    await subscription.cancel();
    expect(seen.map((s) => s.accounts.keys.toSet()), [
      {'A'},
      {'A', 'B'},
    ]);
  });

  test('channel paths follow the zone', () {
    expect(
      channelPath(_scope, LedgerChannel.sharedTransactions),
      'households/h1/transactions',
    );
    expect(
      channelPath(_scope, LedgerChannel.privateTransferSides),
      'households/h1/private/m1/transfer_sides',
    );
  });

  group('edit history (Story 3.12)', () {
    /// The history document [id] of [after] (and [before]), its sides
    /// stored as [accountId] / [toAccountId], by [by] at [at].
    RawLedgerDoc historyDoc(
      String id, {
      required Transaction after,
      Transaction? before,
      String accountId = 'A',
      String? toAccountId,
      String by = 'u2',
      DateTime? at,
      WriteOp op = WriteOp.update,
      Map<String, Object?> extra = const {},
      Map<String, Object?>? rawBefore,
    }) {
      Map<String, Object?> content(Transaction transaction) =>
          TransactionDto.fromTransaction(
            transaction,
            accountId: accountId,
            toAccountId: toAccountId,
            stamp: _stamp('w1', 100),
          ).content();
      return RawLedgerDoc(
        id,
        _withoutPlaceholder(
          HistoryDto(
            id: id,
            transactionId: after.id,
            before: rawBefore ?? (before == null ? null : content(before)),
            after: content(after),
            createdBy: by,
            createdAt: at ?? _edited,
            stamp: WriteStamp(
              writeOp: op,
              writeId: 'w1',
              editedAt: at ?? _edited,
              updatedBy: by,
              serverUpdatedAt: DateTime.fromMicrosecondsSinceEpoch(
                100,
                isUtc: true,
              ),
            ),
            extra: extra,
          ).toMap(),
        ),
        serverMicros: 100,
      );
    }

    test('a shared entry: before and after read, its writer and time, a '
        'losing version marked', () {
      final before = expense('t1', amount: vnd(392000), note: 'Đi chợ');
      final after = expense('t1', amount: vnd(400000), note: 'Chợ sáng');
      feed.apply(
        LedgerChannel.sharedHistory,
        _server([
          historyDoc('h1', before: before, after: after),
          historyDoc(
            'h2',
            before: before,
            after: after,
            extra: {'rejected_version': true},
          ),
        ]),
      );

      final entry = feed.state.history['h1']!;
      expect(entry.transactionId, 't1');
      expect(entry.op, WriteOp.update);
      expect(entry.before!.amount, vnd(392000));
      expect(entry.after.amount, vnd(400000));
      expect(entry.after.note, 'Chợ sáng');
      expect(entry.editedBy, 'u2');
      expect(entry.editedAt, _edited);
      expect(entry.rejectedVersion, isFalse);
      expect(feed.state.history['h2']!.rejectedVersion, isTrue);
    });

    test('pf: sides read as those of the transaction: the fund of its '
        'transfer side for pf:me', () {
      final moved = transfer('t1', amount: vnd(10));
      feed.apply(
        LedgerChannel.sharedHistory,
        _server([
          historyDoc(
            'h1',
            before: moved,
            after: moved,
            accountId: 'pf:m1',
            toAccountId: 'pf:m2',
          ),
        ]),
      );
      final unresolved = feed.state.history['h1']!.after as Transfer;
      expect(unresolved.from, const AccountRef.privateFundOf('m1'));
      expect(unresolved.to, const AccountRef.privateFundOf('m2'));

      feed.apply(
        LedgerChannel.privateTransferSides,
        _server([_sideDoc('t1', 'F')]),
      );
      final resolved = feed.state.history['h1']!;
      expect((resolved.after as Transfer).from, owned('F'));
      expect((resolved.before! as Transfer).from, owned('F'));
      expect(
        (resolved.after as Transfer).to,
        const AccountRef.privateFundOf('m2'),
      );
    });

    test('a private entry keeps its real account IDs', () {
      feed.apply(
        LedgerChannel.privateHistory,
        _server([
          historyDoc(
            'p1',
            after: expense('t2', amount: vnd(5)),
            accountId: 'F',
            op: WriteOp.delete,
          ),
        ]),
      );
      final entry = feed.state.history['p1']!;
      expect((entry.after as Expense).account, owned('F'));
      expect(entry.op, WriteOp.delete);
      expect(entry.before, isNull);
    });

    test('a before that cannot be read is null; an after that cannot be '
        'read leaves the entry out, reported once without content', () async {
      feed.apply(
        LedgerChannel.sharedHistory,
        _server([
          historyDoc(
            'h1',
            after: expense('t1', amount: vnd(1)),
            rawBefore: const {'note': 'secret'},
          ),
          const RawLedgerDoc('h2', {
            'id': 'h2',
            'transaction_id': 't1',
            'after': {'note': 'secret 392000'},
          }, serverMicros: 100),
        ]),
      );
      await pumpEventQueue();
      expect(feed.state.history.keys, ['h1']);
      expect(feed.state.history['h1']!.before, isNull);
      final report = reporter.recorded.single;
      expect('${report.error}', 'LedgerReadError(history)');
      expect('${report.error}${report.reason}', isNot(contains('secret')));
    });

    test('a pending write the server refused is rolled back: gone once a '
        'server snapshot without pending writes lacks it', () {
      final kept = historyDoc('h-kept', after: expense('t1', amount: vnd(1)));
      final pending = RawLedgerDoc(
        'h-refused',
        historyDoc('h-refused', after: expense('t1', amount: vnd(2))).data,
      );
      feed.apply(
        LedgerChannel.sharedHistory,
        ChannelSnapshot([kept, pending], hasPendingWrites: true),
      );
      expect(feed.state.history.keys.toSet(), {'h-kept', 'h-refused'});
      // From the cache: not proof of anything.
      feed.apply(
        LedgerChannel.sharedHistory,
        ChannelSnapshot([kept], fromCache: true),
      );
      expect(feed.state.history.keys.toSet(), {'h-kept', 'h-refused'});
      feed.apply(LedgerChannel.sharedHistory, _server([kept]));
      expect(feed.state.history.keys, ['h-kept']);
      expect(feed.count(LedgerChannel.sharedHistory), 1);
    });

    test('a refused edit shows the version from the server again, though the '
        'listener starts after it', () {
      final stored = historyDoc('h1', after: expense('t1', amount: vnd(1)));
      RawLedgerDoc edit(int amount, String writeId) => RawLedgerDoc('h1', {
        ...historyDoc('h1', after: expense('t1', amount: vnd(amount))).data,
        LedgerFields.writeId: writeId,
      });
      feed.apply(LedgerChannel.sharedHistory, _server([stored]));
      final before = feed.state.history['h1'];
      // Two edits in a row, both still pending.
      for (final (amount, writeId) in [(2, 'w2'), (3, 'w3')]) {
        feed.apply(
          LedgerChannel.sharedHistory,
          ChannelSnapshot([edit(amount, writeId)], hasPendingWrites: true),
        );
        expect(feed.state.history['h1'], isNot(before));
      }
      feed.apply(LedgerChannel.sharedHistory, _server(const []));
      expect(feed.state.history['h1'], before);
      expect(feed.count(LedgerChannel.sharedHistory), 1);
      // Nothing is pending any more: the next snapshot changes nothing.
      expect(
        feed.apply(LedgerChannel.sharedHistory, _server(const [])),
        isFalse,
      );
    });

    test('the history channels count for the first load', () {
      for (final channel in LedgerChannel.values) {
        if (channel == LedgerChannel.privateHistory) continue;
        feed.apply(channel, _server(const []));
      }
      expect(
        feed.state.loadedChannels,
        isNot(contains(LedgerChannel.privateHistory)),
      );
      expect(LedgerChannel.sharedHistory.isPrivate, isFalse);
      expect(LedgerChannel.privateHistory.isPrivate, isTrue);
      expect(
        channelPath(_scope, LedgerChannel.privateHistory),
        'households/h1/private/m1/history',
      );
      expect(
        channelPath(_scope, LedgerChannel.sharedHistory),
        'households/h1/history',
      );
    });
  });

  group('private zone document (Story 6.1)', () {
    const channel = LedgerChannel.privateZone;

    RawLedgerDoc zoneDoc(
      String? fundId, {
      int? micros = 100,
      String id = 'm1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        PrivateZoneDto(
          id: id,
          defaultReceivingFundId: fundId,
          createdBy: 'u1',
          createdAt: _edited,
          stamp: _stamp('w-zone', micros),
        ).createMap(),
      ),
      serverMicros: micros,
    );

    test('the channel is the zone document itself, in the private zone', () {
      expect(channel.isPrivate, isTrue);
      expect(channelPath(_scope, channel), 'households/h1/private/m1');
      expect(channelCollection(channel), 'private');
    });

    test('reads the default receiving fund with its stamp', () {
      feed.apply(channel, _server([zoneDoc('F')]));
      expect(
        feed.state.privateZone,
        const PrivateZone(membershipId: 'm1', defaultReceivingFundId: 'F'),
      );
      expect(feed.state.privateZoneStamp, EntryStamp('w-zone', _edited));
      feed.apply(channel, _server([zoneDoc(null, micros: 200)]));
      expect(feed.state.privateZone?.defaultReceivingFundId, isNull);
    });

    test('a missing document is a snapshot with no document: the channel '
        'loads and syncs, with no zone', () {
      feed.apply(channel, _server(const []));
      expect(feed.state.loadedChannels, contains(channel));
      expect(feed.state.serverSyncedChannels, contains(channel));
      expect(feed.state.privateZone, isNull);
    });

    test('an unreadable document, or another member zone, is left out and '
        'reported with the collection only', () async {
      feed.apply(
        channel,
        _server([
          const RawLedgerDoc('m1', {'id': 'm1'}, serverMicros: 1),
          zoneDoc('F', id: 'm2'),
        ]),
      );
      await pumpEventQueue();
      expect(feed.state.privateZone, isNull);
      expect(reporter.recorded.map((report) => '${report.error}').toSet(), {
        'LedgerReadError(private)',
      });
    });

    test('a pending create the server refused goes away with the next '
        'snapshot from the server', () {
      feed.apply(
        channel,
        ChannelSnapshot([zoneDoc('F', micros: null)], hasPendingWrites: true),
      );
      expect(feed.state.privateZone, isNotNull);
      feed.apply(channel, _server(const []));
      expect(feed.state.privateZone, isNull);
    });
  });

  group('installment plans (Story 7.3)', () {
    const channel = LedgerChannel.sharedInstallmentPlans;
    final plan = InstallmentPlan(
      id: 'P',
      transactionId: 'T',
      cardAccountId: 'V',
      n: 6,
      startCycle: CalendarDay(2027, 3, 20),
      partAmount: vnd(2000000),
    );

    RawLedgerDoc planDoc(
      String id, {
      required int micros,
      int n = 6,
      String writeId = 'w1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        InstallmentPlanDto.fromPlan(
          InstallmentPlan(
            id: id,
            transactionId: 'T',
            cardAccountId: 'V',
            n: n,
            startCycle: CalendarDay(2027, 3, 20),
            partAmount: vnd(2000000),
          ),
          stamp: _stamp(writeId, micros),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
      ),
      serverMicros: micros,
    );

    test('reads plans with their stamps; a later version replaces one', () {
      feed.apply(channel, _server([planDoc('P', micros: 100)]));
      expect(feed.state.installmentPlans['P'], plan);
      expect(feed.state.installmentPlanStamps['P'], EntryStamp('w1', _edited));
      feed.apply(
        channel,
        _server([planDoc('P', micros: 200, n: 12, writeId: 'w2')]),
      );
      expect(feed.state.installmentPlans['P']!.n, 12);
      expect(feed.state.installmentPlanStamps['P'], EntryStamp('w2', _edited));
      expect(feed.mark(channel), 200);
    });

    test('an unreadable plan is left out, reported with the collection '
        'only, and removes a known one', () async {
      feed
        ..apply(channel, _server([planDoc('P', micros: 100)]))
        ..apply(
          channel,
          _server([
            const RawLedgerDoc('P', {'id': 'P', 'n': 6}, serverMicros: 200),
          ]),
        );
      await pumpEventQueue();
      expect(feed.state.installmentPlans, isEmpty);
      expect(feed.state.installmentPlanStamps, isEmpty);
      expect(
        '${reporter.recorded.single.error}',
        'LedgerReadError(installment_plans)',
      );
    });

    test('the channel path is in the shared book', () {
      expect(channelPath(_scope, channel), 'households/h1/installment_plans');
      expect(channelCollection(channel), 'installment_plans');
      expect(channel.isPrivate, isFalse);
    });
  });

  group('budgets (Story 10.1)', () {
    const channel = LedgerChannel.sharedBudgets;
    const budget = Budget(
      id: 'B',
      categoryId: 'food',
      periodLabel: '2026-12',
      amount: Money(5000000, 'VND'),
    );

    RawLedgerDoc budgetDoc(
      String id, {
      required int micros,
      int amount = 5000000,
      String writeId = 'w1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        BudgetDto.fromBudget(
          Budget(
            id: id,
            categoryId: 'food',
            periodLabel: '2026-12',
            amount: Money(amount, 'VND'),
          ),
          stamp: _stamp(writeId, micros),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
      ),
      serverMicros: micros,
    );

    test('reads budgets with their stamps; a later version replaces one', () {
      feed.apply(channel, _server([budgetDoc('B', micros: 100)]));
      expect(feed.state.budgets['B'], budget);
      expect(feed.state.budgetStamps['B'], EntryStamp('w1', _edited));
      feed.apply(
        channel,
        _server([budgetDoc('B', micros: 200, amount: 6000000, writeId: 'w2')]),
      );
      expect(feed.state.budgets['B']!.amount, const Money(6000000, 'VND'));
      expect(feed.state.budgetStamps['B'], EntryStamp('w2', _edited));
      expect(feed.mark(channel), 200);
    });

    test('an unreadable budget is left out, reported with the collection '
        'only, and removes a known one', () async {
      feed
        ..apply(channel, _server([budgetDoc('B', micros: 100)]))
        ..apply(
          channel,
          _server([
            const RawLedgerDoc('B', {
              'id': 'B',
              'amount': 0,
            }, serverMicros: 200),
          ]),
        );
      await pumpEventQueue();
      expect(feed.state.budgets, isEmpty);
      expect(feed.state.budgetStamps, isEmpty);
      expect('${reporter.recorded.single.error}', 'LedgerReadError(budgets)');
    });

    test('the channel path is in the shared book', () {
      expect(channelPath(_scope, channel), 'households/h1/budgets');
      expect(channelCollection(channel), 'budgets');
      expect(channel.isPrivate, isFalse);
    });
  });

  group('events and guests (Story 15.1)', () {
    RawLedgerDoc eventDoc(
      String id, {
      required int micros,
      String name = 'Đám cưới An',
      String writeId = 'w1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        EventDto.fromEvent(
          event(id, name: name, budget: vnd(1000000)),
          stamp: _stamp(writeId, micros),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
      ),
      serverMicros: micros,
    );

    RawLedgerDoc guestDoc(
      String id, {
      required int micros,
      int companions = 0,
      String writeId = 'w1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        EventGuestDto.fromGuest(
          eventGuest(id, companions: companions),
          stamp: _stamp(writeId, micros),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
      ),
      serverMicros: micros,
    );

    test('reads events with their stamps; a later version replaces one', () {
      feed.apply(
        LedgerChannel.sharedEvents,
        _server([eventDoc('E', micros: 100)]),
      );
      final read = feed.state.events['E']!;
      expect(read.name, 'Đám cưới An');
      expect(read.budget, vnd(1000000));
      expect(read.createdBy, 'u1');
      expect(feed.state.eventStamps['E'], EntryStamp('w1', _edited));
      feed.apply(
        LedgerChannel.sharedEvents,
        _server([eventDoc('E', micros: 200, name: 'Đổi', writeId: 'w2')]),
      );
      expect(feed.state.events['E']!.name, 'Đổi');
      expect(feed.state.eventStamps['E'], EntryStamp('w2', _edited));
      expect(feed.mark(LedgerChannel.sharedEvents), 200);
    });

    test('reads guests with their stamps; a later version replaces one', () {
      feed.apply(
        LedgerChannel.sharedEventGuests,
        _server([guestDoc('G', micros: 100)]),
      );
      expect(feed.state.eventGuests['G']!.eventId, 'E');
      expect(feed.state.eventGuestStamps['G'], EntryStamp('w1', _edited));
      feed.apply(
        LedgerChannel.sharedEventGuests,
        _server([guestDoc('G', micros: 200, companions: 3, writeId: 'w2')]),
      );
      expect(feed.state.eventGuests['G']!.companions, 3);
      expect(feed.mark(LedgerChannel.sharedEventGuests), 200);
    });

    test('an unreadable event or guest is left out, reported with the '
        'collection only, and removes a known one', () async {
      feed
        ..apply(
          LedgerChannel.sharedEvents,
          _server([eventDoc('E', micros: 100)]),
        )
        ..apply(
          LedgerChannel.sharedEvents,
          _server([
            const RawLedgerDoc('E', {
              'id': 'E',
              'name': '   ',
            }, serverMicros: 200),
          ]),
        )
        ..apply(
          LedgerChannel.sharedEventGuests,
          _server([guestDoc('G', micros: 100)]),
        )
        ..apply(
          LedgerChannel.sharedEventGuests,
          _server([
            const RawLedgerDoc('G', {'id': 'G', 'name': ''}, serverMicros: 200),
          ]),
        );
      await pumpEventQueue();
      expect(feed.state.events, isEmpty);
      expect(feed.state.eventStamps, isEmpty);
      expect(feed.state.eventGuests, isEmpty);
      expect(feed.state.eventGuestStamps, isEmpty);
      expect(reporter.recorded.map((r) => '${r.error}'), [
        'LedgerReadError(events)',
        'LedgerReadError(event_guests)',
      ]);
    });

    test('the channel paths are in the shared book', () {
      expect(
        channelPath(_scope, LedgerChannel.sharedEvents),
        'households/h1/events',
      );
      expect(
        channelPath(_scope, LedgerChannel.sharedEventGuests),
        'households/h1/event_guests',
      );
      expect(channelCollection(LedgerChannel.sharedEvents), 'events');
      expect(
        channelCollection(LedgerChannel.sharedEventGuests),
        'event_guests',
      );
      expect(LedgerChannel.sharedEvents.isPrivate, isFalse);
      expect(LedgerChannel.sharedEventGuests.isPrivate, isFalse);
    });

    test('a transaction document with event_id reads it into the income and '
        'expense', () {
      final doc = RawLedgerDoc(
        't1',
        _withoutPlaceholder(
          TransactionDto.fromTransaction(
            expense('t1', amount: vnd(5000), eventId: 'E'),
            accountId: 'A',
            toAccountId: null,
            stamp: _stamp('w1', 100),
          ).toMap(),
        ),
        serverMicros: 100,
      );
      feed.apply(LedgerChannel.sharedTransactions, _server([doc]));
      expect((feed.state.transactions['t1']! as Expense).eventId, 'E');
    });
  });

  group('day notes (Story 11.3)', () {
    const channel = LedgerChannel.sharedDayNotes;

    RawLedgerDoc noteDoc(
      String id, {
      required int micros,
      String text = 'Sinh nhật mẹ',
      String? color = 'chart-3',
      String writeId = 'w1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        DayNoteDto.fromNote(
          DayNote(
            id: id,
            occurredOn: '2026-12-05',
            text: text,
            color: color,
            editedAt: _edited,
          ),
          stamp: _stamp(writeId, micros),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
      ),
      serverMicros: micros,
    );

    test('reads notes with their stamps; a later version replaces one', () {
      feed.apply(channel, _server([noteDoc('N', micros: 100)]));
      final note = feed.state.dayNotes['N']!;
      expect(note.text, 'Sinh nhật mẹ');
      expect(note.color, 'chart-3');
      expect(note.occurredOn, '2026-12-05');
      expect(note.createdBy, 'u1');
      expect(feed.state.dayNoteStamps['N'], EntryStamp('w1', _edited));
      feed.apply(
        channel,
        _server([
          noteDoc('N', micros: 200, text: 'Đổi', color: null, writeId: 'w2'),
        ]),
      );
      expect(feed.state.dayNotes['N']!.text, 'Đổi');
      expect(feed.state.dayNotes['N']!.color, isNull);
      expect(feed.state.dayNoteStamps['N'], EntryStamp('w2', _edited));
      expect(feed.mark(channel), 200);
    });

    test('an unreadable note is left out, reported with the collection only, '
        'and removes a known one', () async {
      feed
        ..apply(channel, _server([noteDoc('N', micros: 100)]))
        ..apply(
          channel,
          _server([
            const RawLedgerDoc('N', {
              'id': 'N',
              'text': '   ',
            }, serverMicros: 200),
          ]),
        );
      await pumpEventQueue();
      expect(feed.state.dayNotes, isEmpty);
      expect(feed.state.dayNoteStamps, isEmpty);
      expect('${reporter.recorded.single.error}', 'LedgerReadError(day_notes)');
    });

    test('the channel path is in the shared book', () {
      expect(channelPath(_scope, channel), 'households/h1/day_notes');
      expect(channelCollection(channel), 'day_notes');
      expect(channel.isPrivate, isFalse);
    });
  });

  group('receipt photos (Story 11.4)', () {
    RawLedgerDoc photoDoc(
      String id, {
      required int micros,
      AttachmentStatus status = AttachmentStatus.pendingUpload,
      String? sourcePath,
      String writeId = 'w1',
    }) => RawLedgerDoc(
      id,
      _withoutPlaceholder(
        AttachmentDto.fromAttachment(
          Attachment(
            id: id,
            transactionId: 'T',
            status: status,
            path: 'households/h1/attachments/$id.jpg',
            sourcePath: sourcePath,
            editedAt: _edited,
          ),
          stamp: _stamp(writeId, micros),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
      ),
      serverMicros: micros,
    );

    test('reads shared photos without a zone and private ones with the '
        'zone of the member', () {
      feed
        ..apply(
          LedgerChannel.sharedAttachments,
          _server([photoDoc('S', micros: 100)]),
        )
        ..apply(
          LedgerChannel.privateAttachments,
          _server([photoDoc('P', micros: 100)]),
        );
      final shared = feed.state.attachments['S']!;
      expect(shared.membershipId, isNull);
      expect(shared.transactionId, 'T');
      expect(shared.status, AttachmentStatus.pendingUpload);
      expect(shared.createdBy, 'u1');
      expect(feed.state.attachments['P']!.membershipId, 'm1');
      expect(feed.state.attachmentStamps['S'], EntryStamp('w1', _edited));
    });

    test('a later version replaces one: uploaded, with no source', () {
      const channel = LedgerChannel.sharedAttachments;
      feed.apply(
        channel,
        _server([
          photoDoc(
            'S',
            micros: 100,
            status: AttachmentStatus.pendingMove,
            sourcePath: 'households/h1/private/m1/attachments/x.jpg',
          ),
        ]),
      );
      expect(
        feed.state.attachments['S']!.sourcePath,
        'households/h1/private/m1/attachments/x.jpg',
      );
      feed.apply(
        channel,
        _server([
          photoDoc(
            'S',
            micros: 200,
            status: AttachmentStatus.uploaded,
            writeId: 'w2',
          ),
        ]),
      );
      expect(feed.state.attachments['S']!.status, AttachmentStatus.uploaded);
      expect(feed.state.attachments['S']!.sourcePath, isNull);
      expect(feed.state.attachmentStamps['S'], EntryStamp('w2', _edited));
    });

    test('an unreadable photo is left out and reported with the collection '
        'only', () async {
      const channel = LedgerChannel.sharedAttachments;
      feed
        ..apply(channel, _server([photoDoc('S', micros: 100)]))
        ..apply(
          channel,
          _server([
            const RawLedgerDoc('S', {
              'id': 'S',
              'status': 'bogus',
            }, serverMicros: 200),
          ]),
        );
      await pumpEventQueue();
      expect(feed.state.attachments, isEmpty);
      expect(
        '${reporter.recorded.single.error}',
        'LedgerReadError(attachments)',
      );
    });

    test('the channel paths are in each zone', () {
      expect(
        channelPath(_scope, LedgerChannel.sharedAttachments),
        'households/h1/attachments',
      );
      expect(
        channelPath(_scope, LedgerChannel.privateAttachments),
        'households/h1/private/m1/attachments',
      );
      expect(LedgerChannel.sharedAttachments.isPrivate, isFalse);
      expect(LedgerChannel.privateAttachments.isPrivate, isTrue);
    });
  });
}
