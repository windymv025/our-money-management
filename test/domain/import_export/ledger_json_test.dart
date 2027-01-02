import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/import_export/ledger_json.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/nutrition/nutrition_export.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';
import '../nutrition/nutrition_fixtures.dart' as nutrition;

const String _me = 'membership-me';

const LedgerJsonHousehold _household = LedgerJsonHousehold(
  id: 'hid-1',
  name: 'Nhà mình',
  mainCurrency: 'VND',
  periodStartDay: 5,
  weekStartDay: DateTime.monday,
  subcategoriesEnabled: true,
);

const Map<String, String?> _members = {'u2': 'Lan', 'u1': 'Vương', 'u3': null};

final DateTime _exportedAt = DateTime.utc(2026, 12, 4, 8, 15, 30, 123);
final DateTime _deletedAt = DateTime.utc(2026, 12, 1, 9);

/// A transfer with every field the fixture leaves out.
Transaction _fullTransfer(
  String id, {
  required AccountRef from,
  required AccountRef to,
}) => Transaction.transfer(
  id: id,
  amount: vnd(2500000),
  occurredOn: fixedDay,
  occurredAt: fixedMoment,
  from: from,
  to: to,
  createdBy: 'u1',
  createdAt: fixedMoment,
  updatedBy: 'u2',
  editedAt: fixedMoment.add(const Duration(minutes: 5)),
  note: 'Gửi quỹ',
  tags: const ['quỹ'],
);

/// The ledger of the full round trip: groups, shared accounts, the
/// reader's own private fund, a debit card on its bank, parent and child
/// categories, income, a negative expense, a transfer with a fee, a USD
/// expense and a VND → USD transfer, an adjustment, templates, history,
/// and a soft-deleted entity of each kind.
LedgerSnapshot _fullLedger() {
  final expenseBefore = expense(
    't-e1',
    amount: vnd(-50000),
    account: owned('card'),
    note: 'Hoàn tiền',
  );
  return LedgerSnapshot(
    accountGroups: [
      accountGroup(
        'g-bank',
        name: 'Ngân hàng',
        defaultForType: AccountType.bank,
      ),
      accountGroup('g-old', sortOrder: 2, deletedAt: _deletedAt),
    ],
    accounts: [
      account(
        'A',
        name: 'Techcombank',
        groupId: 'g-bank',
        initialBalance: vnd(1000000),
      ),
      account('B', name: 'Ví', type: AccountType.cash, sortOrder: 1),
      account(
        'card',
        name: 'Thẻ ghi nợ',
        type: AccountType.debitCard,
        linkedAccountId: 'A',
        hidden: true,
      ),
      account(
        'visa',
        name: 'Visa',
        type: AccountType.creditCard,
        payingAccountId: 'A',
        statementDay: 20,
        dueDay: 5,
      ),
      account(
        'U',
        name: 'USD',
        initialBalance: usd(10050),
        includeInTotal: false,
      ),
      account(
        'P',
        name: 'Tài khoản riêng của tôi',
        type: AccountType.fund,
        visibility: const AccountVisibility.private(_me),
        initialBalance: vnd(300000),
      ),
      account('D', name: 'Cũ', deletedAt: _deletedAt),
    ],
    categories: [
      category('food', name: 'Ăn uống'),
      category('market', name: 'Đi chợ', parentId: 'food', sortOrder: 2),
      category(
        'salary',
        name: 'Lương',
        kind: CategoryKind.income,
        hidden: true,
      ),
      category('fees', name: 'Phí'),
      category('old', name: 'Cũ', deletedAt: _deletedAt, replacedBy: 'food'),
    ],
    transactions: [
      income(
        't-i1',
        amount: vnd(15000000),
        note: 'a\nb <&> "q" 🎉',
        tags: const ['lương', 'tháng 11'],
      ),
      expenseBefore.copyWith(
        note: 'Hoàn tiền đi chợ',
        updatedBy: 'u2',
        editedAt: fixedMoment.add(const Duration(hours: 1)),
      ),
      expense(
        't-e2',
        amount: usd(1250),
        account: owned('U'),
        fxToMain: '25000.5',
      ),
      expense(
        't-e3',
        amount: vnd(99000),
        deletedAt: _deletedAt,
        categoryId: 'old',
      ),
      expense('t-e4', amount: vnd(10000), account: owned('D')),
      transfer('t-t1', amount: vnd(2000000), from: owned('A'), to: owned('B')),
      fee(
        't-t1-fee',
        transferId: 't-t1',
        amount: vnd(3300),
        account: owned('A'),
      ),
      transfer(
        't-t2',
        amount: vnd(2550000),
        from: owned('A'),
        to: owned('U'),
        toAmount: usd(10000),
        toFxToMain: '25500',
      ),
      _fullTransfer('t-t3', from: owned('A'), to: owned('P')),
      income(
        't-adj',
        amount: vnd(12345),
        account: owned('B'),
        origin: TransactionOrigin.adjustment,
      ),
    ],
    templates: [
      template(
        'tpl-1',
        name: 'Đi chợ',
        amount: vnd(200000),
        accountId: 'B',
        categoryId: 'market',
      ),
      template(
        'tpl-2',
        kind: TransactionKind.transfer,
        accountId: 'A',
        toAccountId: 'B',
      ),
      template('tpl-3', deletedAt: _deletedAt, note: 'cũ', tags: const ['x']),
    ],
    installmentPlans: [
      InstallmentPlan(
        id: 'ip-1',
        transactionId: 't-e1',
        cardAccountId: 'card',
        n: 6,
        startCycle: CalendarDay(2026, 3, 20),
        partAmount: vnd(2000000),
      ),
      InstallmentPlan(
        id: 'ip-2',
        transactionId: 't-e1',
        cardAccountId: 'card',
        n: 4,
        startCycle: CalendarDay(2026, 3, 20),
        partAmount: vnd(250000),
        settleCycle: CalendarDay(2026, 4, 20),
        deletedAt: _deletedAt,
      ),
    ],
    dayNotes: [
      dayNote('dn-1', color: 'chart-3', editedAt: DateTime.utc(2026, 12, 5, 1)),
      dayNote(
        'dn-2',
        text: 'Chi nhiều',
        editedAt: DateTime.utc(2026, 12, 5, 2),
        deletedAt: _deletedAt,
      ),
    ],
    history: [
      HistoryEntry(
        id: 'h-1',
        transactionId: 't-e1',
        op: WriteOp.update,
        before: expenseBefore,
        after: expenseBefore.copyWith(note: 'Hoàn tiền đi chợ'),
        editedBy: 'u2',
        editedAt: fixedMoment.add(const Duration(hours: 1)),
      ),
      HistoryEntry(
        id: 'h-2',
        transactionId: 't-e3',
        op: WriteOp.delete,
        after: expense(
          't-e3',
          amount: vnd(99000),
          deletedAt: _deletedAt,
          categoryId: 'old',
        ),
        editedBy: 'u1',
        editedAt: _deletedAt,
        rejectedVersion: true,
      ),
    ],
  );
}

String _encode(LedgerSnapshot snapshot) => encodeLedgerJson(
  snapshot,
  household: _household,
  memberNames: _members,
  exportedAt: _exportedAt,
);

LedgerJson _decode(String text) =>
    switch (decodeLedgerJson(text, membershipId: _me)) {
      Ok(:final value) => value,
      Err(:final error) => fail('could not read the file back: $error'),
    };

Map<String, Object?> _document(String text) =>
    jsonDecode(text) as Map<String, Object?>;

List<Map<String, Object?>> _array(Map<String, Object?> document, String key) =>
    (document[key]! as List<Object?>).cast<Map<String, Object?>>();

Map<String, Object?> _byId(
  Map<String, Object?> document,
  String key,
  String id,
) => _array(document, key).singleWhere((item) => item['id'] == id);

/// A ledger with an event, a deleted one, two guests and an income and an
/// expense linked to the event (Story 15.3).
LedgerSnapshot _eventLedger() => LedgerSnapshot(
  accounts: [account('A', name: 'Ví')],
  categories: [
    category('food', name: 'Ăn uống'),
    category('salary', name: 'Lương', kind: CategoryKind.income),
  ],
  transactions: [
    income('t-in', amount: vnd(500000), eventId: 'ev-1'),
    expense('t-out', amount: vnd(200000), eventId: 'ev-1'),
    expense('t-plain', amount: vnd(10000)),
  ],
  events: [
    event(
      'ev-1',
      name: 'Cưới Hà',
      budget: vnd(50000000),
      budgetItems: const [
        EventBudgetItem(
          id: 'bi-1',
          label: 'Tiệc',
          amount: Money(30000000, 'VND'),
          categoryId: 'food',
        ),
      ],
    ),
    event('ev-2', name: 'Cũ', deletedAt: _deletedAt),
  ],
  eventGuests: [
    eventGuest(
      'g-1',
      eventId: 'ev-1',
      gift: vnd(1000000),
      giftVia: GiftVia.cash,
      attendance: GuestAttendance.yes,
      companions: 1,
      giftInKind: '2 chỉ vàng',
    ),
    eventGuest('g-2', eventId: 'ev-1', deletedAt: _deletedAt),
  ],
);

void main() {
  group('events (Story 15.3)', () {
    test('events, guests and event_id are in the file and read back', () {
      final original = _eventLedger();
      final document = _document(_encode(original));

      expect(_byId(document, 'transactions', 't-in')['event_id'], 'ev-1');
      expect(_byId(document, 'transactions', 't-out')['event_id'], 'ev-1');
      expect(_byId(document, 'transactions', 't-plain')['event_id'], isNull);
      expect(_array(document, 'events'), hasLength(2));
      expect(_array(document, 'event_guests'), hasLength(2));
      expect(_byId(document, 'events', 'ev-2')['deleted_at'], isNotNull);
      expect(_byId(document, 'event_guests', 'g-1')['gift_amount'], 1000000);

      final read = _decode(_encode(original)).snapshot;
      expect(read.events.toSet(), original.events.toSet());
      expect(read.eventGuests.toSet(), original.eventGuests.toSet());
      expect(read.transaction('t-in'), original.transaction('t-in'));
      expect(read.transaction('t-out'), original.transaction('t-out'));
    });

    test('gold types and gold codes round-trip (Story 16.1)', () {
      const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      const mine = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
      final types = [
        GoldType(
          code: sjc,
          label: 'SJC',
          unit: GoldUnit.chi,
          fxToMain: '7000000',
          visibility: const GoldTypeVisibility.shared(),
          priceKey: 'sjc',
          rateSource: RateSource.market,
          rateSourceAt: DateTime.utc(2026, 12, 3, 4, 5),
        ),
        const GoldType(
          code: mine,
          label: 'Riêng',
          unit: GoldUnit.gram,
          fxToMain: '2000000.5',
          visibility: GoldTypeVisibility.private(_me),
        ),
      ];
      final snapshot = LedgerSnapshot(
        accounts: [
          account(
            'G',
            type: AccountType.gold,
            initialBalance: const Money(1250, sjc),
          ),
        ],
        transactions: [
          income(
            'g1',
            amount: const Money(250, sjc),
            account: owned('G'),
            fxToMain: '7000000',
          ),
        ],
      );
      final text = encodeLedgerJson(
        snapshot,
        household: _household,
        memberNames: _members,
        exportedAt: _exportedAt,
        goldTypes: types,
      );
      final read = switch (decodeLedgerJson(text, membershipId: _me)) {
        Ok(:final value) => value,
        Err(:final error) => fail('could not read the file back: $error'),
      };
      expect(read.goldTypes.toSet(), types.toSet());
      expect(
        read.snapshot.accounts.single.initialBalance,
        const Money(1250, sjc),
      );
      expect(read.snapshot.transaction('g1')?.amount, const Money(250, sjc));
      expect(accountBalances(read.snapshot)['G'], const Money(1500, sjc));
    });

    test('a gold code is not a main currency, a bad gold type is refused', () {
      final document = _document(_encode(LedgerSnapshot()));
      (document['household']! as Map<String, Object?>)['main_currency'] =
          'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      expect(
        decodeLedgerJson(jsonEncode(document), membershipId: _me).isErr,
        isTrue,
      );
      final broken = _document(_encode(LedgerSnapshot()))
        ..['gold_types'] = [
          {
            'code': 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab',
            'label': 'SJC',
            'unit': 'luong',
            'zone': 'shared',
            'price_key': null,
            'fx_to_main': '7000000',
            'rate_source': 'manual',
            'rate_source_at': null,
          },
        ];
      expect(
        decodeLedgerJson(jsonEncode(broken), membershipId: _me).isErr,
        isTrue,
      );
    });

    test('a file of version 2, without gold types, still reads', () {
      final document = _document(_encode(LedgerSnapshot()))
        ..['schema_version'] = 2
        ..remove('gold_types');
      final read = _decode(jsonEncode(document));
      expect(read.goldTypes, isEmpty);
    });

    test('a file of version 1, without events, still reads', () {
      final document = _document(_encode(_eventLedger()))
        ..['schema_version'] = 1
        ..remove('events')
        ..remove('event_guests');
      for (final item in _array(document, 'transactions')) {
        item.remove('event_id');
      }

      final read = _decode(jsonEncode(document));

      expect(read.schemaVersion, 1);
      expect(read.snapshot.events, isEmpty);
      expect(read.snapshot.eventGuests, isEmpty);
      expect(read.snapshot.transactions, hasLength(3));
      expect(
        read.snapshot.transactions.every(
          (tx) => switch (tx) {
            Income(:final eventId) ||
            Expense(:final eventId) => eventId == null,
            Transfer() => true,
          },
        ),
        isTrue,
      );
    });

    test('a guest with gift gold writes both fields and reads them back; a '
        'file without them has no gold; one field alone is refused', () {
      const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      final original = _eventLedger();
      final withGold = LedgerSnapshot(
        accountGroups: original.accountGroups,
        accounts: original.accounts,
        categories: original.categories,
        transactions: original.transactions,
        events: original.events,
        eventGuests: [
          eventGuest(
            'g-gold',
            eventId: 'ev-1',
            giftGold: const Money(250, sjc),
          ),
        ],
      );
      final document = _document(_encode(withGold));
      final stored = _byId(document, 'event_guests', 'g-gold');
      expect(stored['gift_gold_amount'], 250);
      expect(stored['gift_gold_currency'], sjc);
      expect(
        _decode(jsonEncode(document)).snapshot.eventGuests.single.giftGold,
        const Money(250, sjc),
      );

      stored
        ..remove('gift_gold_amount')
        ..remove('gift_gold_currency');
      expect(
        _decode(jsonEncode(document)).snapshot.eventGuests.single.giftGold,
        isNull,
      );

      stored['gift_gold_amount'] = 250;
      expect(
        decodeLedgerJson(jsonEncode(document), membershipId: _me).isErr,
        isTrue,
      );
    });

    test('an event_id on a transfer is refused', () {
      final document = _document(_encode(_fullLedger()));
      _byId(document, 'transactions', 't-t2')['event_id'] = 'ev-1';

      expect(
        decodeLedgerJson(jsonEncode(document), membershipId: _me),
        const Err<LedgerJson, Failure>(InvalidDataFailure()),
      );
    });
  });

  group('round trip', () {
    test('reads back every entity, equal, with the same balances', () {
      final original = _fullLedger();

      final read = _decode(_encode(original));
      final snapshot = read.snapshot;

      Set<Object?> setOf(Iterable<Object?> values) => values.toSet();
      expect(snapshot.accountGroups, hasLength(original.accountGroups.length));
      expect(snapshot.accounts, hasLength(original.accounts.length));
      expect(snapshot.categories, hasLength(original.categories.length));
      expect(snapshot.transactions, hasLength(original.transactions.length));
      expect(snapshot.templates, hasLength(original.templates.length));
      expect(snapshot.history, hasLength(original.history.length));
      expect(
        setOf(snapshot.installmentPlans),
        setOf(original.installmentPlans),
      );
      expect(setOf(snapshot.dayNotes), setOf(original.dayNotes));
      expect(snapshot.dayNotes, hasLength(2));
      expect(setOf(snapshot.accountGroups), setOf(original.accountGroups));
      expect(setOf(snapshot.accounts), setOf(original.accounts));
      expect(setOf(snapshot.categories), setOf(original.categories));
      expect(setOf(snapshot.transactions), setOf(original.transactions));
      expect(setOf(snapshot.templates), setOf(original.templates));
      expect(setOf(snapshot.history), setOf(original.history));
      expect(accountBalances(snapshot), accountBalances(original));

      expect(read.schemaVersion, ledgerJsonSchemaVersion);
      expect(read.exportedAt, _exportedAt);
      expect(read.exportedAt.isUtc, isTrue);
      expect(read.household, _household);
      expect(read.members, _members);
    });

    test('deleted entities are in the file with deleted_at, and the '
        'balances read back the same', () {
      final text = _encode(_fullLedger());
      final document = _document(text);
      const deleted = '2026-12-01T09:00:00.000Z';

      expect(_byId(document, 'transactions', 't-e3')['deleted_at'], deleted);
      expect(_byId(document, 'accounts', 'D')['deleted_at'], deleted);
      expect(_byId(document, 'categories', 'old')['deleted_at'], deleted);
      expect(_byId(document, 'templates', 'tpl-3')['deleted_at'], deleted);
      expect(_byId(document, 'account_groups', 'g-old')['deleted_at'], deleted);
      // The expense of the deleted account is still there.
      expect(_byId(document, 'transactions', 't-e4')['account_id'], 'D');
      expect(
        accountBalances(_decode(text).snapshot),
        accountBalances(_fullLedger()),
      );
    });

    test('notes with a line break, markup and an emoji read back as they '
        'are', () {
      final read = _decode(_encode(_fullLedger()));

      expect(read.snapshot.transaction('t-i1')!.note, 'a\nb <&> "q" 🎉');
      expect(read.household.name, 'Nhà mình');
    });

    test('the same snapshot and moment give the same bytes', () {
      expect(_encode(_fullLedger()), _encode(_fullLedger()));
    });

    test('an empty ledger reads back empty', () {
      final read = _decode(_encode(LedgerSnapshot()));

      expect(read.snapshot.transactions, isEmpty);
      expect(read.snapshot.accounts, isEmpty);
    });
  });

  group('nutrition data (Story 23.4)', () {
    String encodeWith(NutritionExport? data) => encodeLedgerJson(
      LedgerSnapshot(),
      household: _household,
      memberNames: _members,
      exportedAt: _exportedAt,
      nutrition: data,
    );

    final withData = NutritionExport(
      foods: [nutrition.food()],
      profiles: [nutrition.profile()],
      items: [nutrition.item()],
    );

    test('a household with nutrition data: the keys follow history', () {
      final document = _document(encodeWith(withData));

      expect(document['schema_version'], 4);
      expect(document.keys.toList().sublist(document.length - 7), [
        'history',
        ...nutritionExportKeys,
      ]);
      expect(_array(document, 'nutrition_profiles'), hasLength(1));
      expect(_array(document, 'nutrition_weights'), isEmpty);
      expect(document['nutrition_settings'], isNull);
    });

    test('a household without: version 4 but no nutrition keys', () {
      final document = _document(encodeWith(null));

      expect(document['schema_version'], 4);
      for (final key in nutritionExportKeys) {
        expect(document.containsKey(key), isFalse);
      }
      expect(document.keys.last, 'history');
      expect(_decode(encodeWith(null)).schemaVersion, 4);
    });

    test('a file with the nutrition keys reads back; they are skipped', () {
      final read = _decode(encodeWith(withData));

      expect(read.schemaVersion, 4);
      expect(read.snapshot.transactions, isEmpty);
    });

    test('a file of version 3 still reads', () {
      final document = _document(encodeWith(null))..['schema_version'] = 3;
      expect(_decode(jsonEncode(document)).schemaVersion, 3);
    });
  });

  group('layout', () {
    test('the root keys, in order, with the format and schema version 4', () {
      final document = _document(_encode(_fullLedger()));

      expect(document.keys.toList(), [
        'format',
        'schema_version',
        'exported_at',
        'household',
        'members',
        'account_groups',
        'accounts',
        'default_receiving_fund_id',
        'categories',
        'transactions',
        'templates',
        'installment_plans',
        'day_notes',
        'events',
        'event_guests',
        'gold_types',
        'history',
      ]);
      expect(document['format'], 'ourmoney-export');
      expect(document['schema_version'], 4);
      expect(ledgerJsonSchemaVersion, 4);
      expect(document['exported_at'], '2026-12-04T08:15:30.123Z');
    });

    test('two-space indents, no byte order mark', () {
      final text = _encode(LedgerSnapshot());

      expect(text, startsWith('{\n  "format": "ourmoney-export",\n'));
      expect(text.codeUnitAt(0), isNot(0xFEFF));
    });

    test('the household and members, sorted by uid', () {
      final document = _document(_encode(LedgerSnapshot()));

      expect(document['household'], {
        'id': 'hid-1',
        'name': 'Nhà mình',
        'main_currency': 'VND',
        'period_start_day': 5,
        'week_start_day': 1,
        'subcategories_enabled': true,
      });
      expect(document['members'], [
        {'uid': 'u1', 'display_name': 'Vương'},
        {'uid': 'u2', 'display_name': 'Lan'},
        {'uid': 'u3', 'display_name': null},
      ]);
    });

    test('each entity has every key, in order, and arrays sort by id', () {
      final document = _document(_encode(_fullLedger()));

      List<String> keysOf(String array) =>
          {for (final item in _array(document, array)) item.keys.join(',')}
              .single
              .split(',');
      List<Object?> idsOf(String array) => [
        for (final item in _array(document, array)) item['id'],
      ];

      expect(keysOf('account_groups'), [
        'id',
        'name',
        'zone',
        'sort_order',
        'default_for_type',
        'deleted_at',
      ]);
      expect(keysOf('accounts'), [
        'id',
        'name',
        'type',
        'zone',
        'group_id',
        'linked_account_id',
        'paying_account_id',
        'statement_day',
        'due_day',
        'initial_balance',
        'currency',
        'include_in_total',
        'transfer_as_expense',
        'initial_fx_to_main',
        'hidden',
        'sort_order',
        'deleted_at',
      ]);
      expect(keysOf('categories'), [
        'id',
        'name',
        'kind',
        'parent_id',
        'sort_order',
        'hidden',
        'deleted_at',
        'replaced_by',
      ]);
      const transactionKeys = [
        'id',
        'kind',
        'amount',
        'currency',
        'occurred_on',
        'occurred_at',
        'account_id',
        'to_account_id',
        'category_id',
        'fee_of',
        'to_amount',
        'to_currency',
        'fx_to_main',
        'to_fx_to_main',
        'note',
        'tags',
        'origin',
        'event_id',
        'created_by',
        'created_at',
        'updated_by',
        'edited_at',
        'deleted_at',
      ];
      expect(keysOf('transactions'), transactionKeys);
      expect(keysOf('day_notes'), [
        'id',
        'occurred_on',
        'text',
        'color',
        'created_by',
        'edited_at',
        'deleted_at',
      ]);
      expect(keysOf('installment_plans'), [
        'id',
        'transaction_id',
        'card_account_id',
        'n',
        'start_cycle',
        'part_amount',
        'currency',
        'settle_cycle',
        'deleted_at',
      ]);
      expect(keysOf('templates'), [
        'id',
        'name',
        'kind',
        'amount',
        'currency',
        'account_id',
        'to_account_id',
        'category_id',
        'note',
        'tags',
        'sort_order',
        'deleted_at',
      ]);
      expect(keysOf('history'), [
        'id',
        'transaction_id',
        'op',
        'before',
        'after',
        'edited_by',
        'edited_at',
        'rejected_version',
      ]);
      final history = _byId(document, 'history', 'h-1');
      expect((history['before']! as Map).keys, transactionKeys);
      expect((history['after']! as Map).keys, transactionKeys);
      expect(_byId(document, 'history', 'h-2')['before'], isNull);

      for (final array in [
        'account_groups',
        'accounts',
        'categories',
        'transactions',
        'templates',
        'history',
      ]) {
        final ids = idsOf(array).cast<String>();
        expect(ids, [...ids]..sort(), reason: array);
      }
    });

    test('values: wire names, whole minor units, UTC moments, rates as '
        'text, null where a field does not apply', () {
      final document = _document(_encode(_fullLedger()));

      expect(_byId(document, 'accounts', 'card'), {
        'id': 'card',
        'name': 'Thẻ ghi nợ',
        'type': 'debit_card',
        'zone': 'shared',
        'group_id': null,
        'linked_account_id': 'A',
        'paying_account_id': null,
        'statement_day': null,
        'due_day': null,
        'initial_balance': 0,
        'currency': 'VND',
        'include_in_total': true,
        'transfer_as_expense': false,
        'initial_fx_to_main': null,
        'hidden': true,
        'sort_order': 0,
        'deleted_at': null,
      });
      expect(
        _byId(document, 'accounts', 'visa'),
        containsPair('type', 'credit_card'),
      );
      expect(
        _byId(document, 'accounts', 'visa'),
        containsPair('paying_account_id', 'A'),
      );
      expect(
        _byId(document, 'accounts', 'visa'),
        containsPair('statement_day', 20),
      );
      expect(_byId(document, 'accounts', 'visa'), containsPair('due_day', 5));
      expect(_byId(document, 'accounts', 'U')['initial_balance'], 10050);
      expect(_byId(document, 'accounts', 'P')['zone'], 'private');
      expect(
        _byId(document, 'account_groups', 'g-bank')['default_for_type'],
        'bank',
      );
      expect(_byId(document, 'categories', 'market')['parent_id'], 'food');
      expect(_byId(document, 'transactions', 't-t2'), {
        'id': 't-t2',
        'kind': 'transfer',
        'amount': 2550000,
        'currency': 'VND',
        'occurred_on': '2026-11-30',
        'occurred_at': '2026-11-30T03:00:00.000Z',
        'account_id': 'A',
        'to_account_id': 'U',
        'category_id': null,
        'fee_of': null,
        'to_amount': 10000,
        'to_currency': 'USD',
        'fx_to_main': null,
        'to_fx_to_main': '25500',
        'note': '',
        'tags': <Object?>[],
        'origin': 'normal',
        'event_id': null,
        'created_by': 'u1',
        'created_at': '2026-11-30T03:00:00.000Z',
        'updated_by': 'u1',
        'edited_at': '2026-11-30T03:00:00.000Z',
        'deleted_at': null,
      });
      final e2 = _byId(document, 'transactions', 't-e2');
      expect(e2['amount'], 1250);
      expect(e2['currency'], 'USD');
      expect(e2['fx_to_main'], '25000.5');
      expect(_byId(document, 'transactions', 't-e1')['amount'], -50000);
      final fee = _byId(document, 'transactions', 't-t1-fee');
      expect(fee['fee_of'], 't-t1');
      expect(fee['origin'], 'fee');
      expect(_byId(document, 'transactions', 't-adj')['origin'], 'adjustment');
      expect(_byId(document, 'history', 'h-2')['op'], 'delete');
      expect(_byId(document, 'history', 'h-2')['rejected_version'], isTrue);
      expect(_byId(document, 'templates', 'tpl-2')['amount'], isNull);
      expect(_byId(document, 'templates', 'tpl-2')['currency'], isNull);
      expect(_byId(document, 'templates', 'tpl-1')['amount'], 200000);
    });

    test('no balance, total, write stamp or membership ID', () {
      final text = _encode(_fullLedger());

      for (final word in [
        '"balance"',
        '"total"',
        'write_id',
        'server_updated_at',
        'membership',
        _me,
        '"role"',
      ]) {
        expect(text.contains(word), isFalse, reason: word);
      }
    });

    test('a moment in local time is written as UTC', () {
      final local = DateTime(2026, 11, 30, 10, 30);
      final document = _document(
        encodeLedgerJson(
          LedgerSnapshot(),
          household: _household,
          memberNames: const {},
          exportedAt: local,
        ),
      );

      expect(document['exported_at'], local.toUtc().toIso8601String());
      expect(document['members'], isEmpty);
    });
  });

  group('private funds of other members', () {
    LedgerSnapshot ledger() => LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        _fullTransfer(
          'x1',
          from: owned('A'),
          to: const AccountRef.privateFundOf('membership-zz2'),
        ),
        _fullTransfer(
          'x2',
          from: const AccountRef.privateFundOf('membership-zz3'),
          to: owned('A'),
        ),
      ],
      history: [
        HistoryEntry(
          id: 'h1',
          transactionId: 'x1',
          op: WriteOp.update,
          before: _fullTransfer(
            'x1',
            from: owned('A'),
            to: const AccountRef.privateFundOf('membership-zz2'),
          ),
          after: _fullTransfer(
            'x1',
            from: owned('A'),
            to: const AccountRef.privateFundOf('membership-zz2'),
          ),
          editedBy: 'u1',
          editedAt: fixedMoment,
        ),
      ],
    );

    test('are pf:1, pf:2 by first appearance, the history reuses them, and '
        'no membership ID is in the file', () {
      final text = _encode(ledger());
      final document = _document(text);

      expect(_byId(document, 'transactions', 'x1')['to_account_id'], 'pf:1');
      expect(_byId(document, 'transactions', 'x2')['account_id'], 'pf:2');
      final history = _byId(document, 'history', 'h1');
      expect((history['before']! as Map)['to_account_id'], 'pf:1');
      expect((history['after']! as Map)['to_account_id'], 'pf:1');
      expect(text, isNot(contains('zz2')));
      expect(text, isNot(contains('zz3')));
    });

    test('read back as PrivateFundOf their alias number', () {
      final snapshot = _decode(_encode(ledger())).snapshot;

      expect(
        (snapshot.transaction('x1')! as Transfer).to,
        const AccountRef.privateFundOf('1'),
      );
      expect(
        (snapshot.transaction('x2')! as Transfer).from,
        const AccountRef.privateFundOf('2'),
      );
      expect(accountBalances(snapshot), accountBalances(ledger()));
    });
  });

  group('the default receiving fund (Story 6.4)', () {
    LedgerSnapshot withZone(String? fundId) => LedgerSnapshot(
      accounts: _fullLedger().accounts,
      privateZone: PrivateZone(
        membershipId: _me,
        defaultReceivingFundId: fundId,
      ),
    );

    test('is written right after the accounts and reads back as the '
        "reader's private zone", () {
      final text = _encode(withZone('P'));

      expect(_document(text)['default_receiving_fund_id'], 'P');
      expect(
        _decode(text).snapshot.privateZone,
        const PrivateZone(membershipId: _me, defaultReceivingFundId: 'P'),
      );
      // The membership of the zone is never in the file.
      expect(text, isNot(contains(_me)));
    });

    test('is null with no zone, or a zone without one, and reads back as '
        'no private zone', () {
      for (final snapshot in [_fullLedger(), withZone(null)]) {
        final text = _encode(snapshot);

        expect(
          _document(text).containsKey('default_receiving_fund_id'),
          isTrue,
        );
        expect(_document(text)['default_receiving_fund_id'], isNull);
        expect(_decode(text).snapshot.privateZone, isNull);
      }
    });

    test('a file made before it, without the key, still reads', () {
      final document = _document(_encode(withZone('P')))
        ..remove('default_receiving_fund_id');

      final read = _decode(jsonEncode(document));

      expect(read.snapshot.privateZone, isNull);
      expect(read.snapshot.accounts, hasLength(_fullLedger().accounts.length));
    });

    test('a value that is not text is refused', () {
      for (final value in [
        1,
        true,
        <Object?>['P'],
        <String, Object?>{},
      ]) {
        final document = _document(_encode(withZone('P')))
          ..['default_receiving_fund_id'] = value;

        expect(
          decodeLedgerJson(jsonEncode(document), membershipId: _me),
          const Err<LedgerJson, Failure>(InvalidDataFailure()),
          reason: '$value',
        );
      }
    });
  });

  group('day notes (Story 11.3)', () {
    test('a file from before day notes still reads, with none', () {
      final document = _document(_encode(_fullLedger()))..remove('day_notes');
      final read = _decode(jsonEncode(document));
      expect(read.snapshot.dayNotes, isEmpty);
      expect(read.snapshot.transactions, isNotEmpty);
    });

    test('a note with a blank text, an unknown colour or a bad day is a '
        'broken file', () {
      for (final broken in [
        {'text': '  '},
        {'color': 'amber'},
        {'occurred_on': '2026-02-30'},
      ]) {
        final document = jsonDecode(
          jsonEncode(_document(_encode(_fullLedger()))),
        ) as Map<String, Object?>;
        _array(document, 'day_notes').first.addAll(broken);
        expect(
          decodeLedgerJson(jsonEncode(document), membershipId: 'm1'),
          isA<Err<LedgerJson, Failure>>(),
          reason: '$broken',
        );
      }
    });
  });

  group('a broken file is InvalidDataFailure, never thrown', () {
    final valid = _document(_encode(_fullLedger()));

    String edited(void Function(Map<String, Object?> document) edit) {
      final document = jsonDecode(jsonEncode(valid)) as Map<String, Object?>;
      edit(document);
      return jsonEncode(document);
    }

    Map<String, Object?> firstTransaction(Map<String, Object?> document) =>
        _array(
          document,
          'transactions',
        ).firstWhere((item) => item['id'] == 't-i1');

    final cases = <String, String>{
      'not JSON': 'not json {',
      'empty': '',
      'a JSON array': '[]',
      'JSON null': 'null',
      'another format': edited((d) => d['format'] = 'money-manager'),
      'schema_version 5': edited((d) => d['schema_version'] = 5),
      'schema_version 0': edited((d) => d['schema_version'] = 0),
      'no schema_version': edited((d) => d.remove('schema_version')),
      'schema_version as text': edited((d) => d['schema_version'] = '1'),
      'no transactions': edited((d) => d.remove('transactions')),
      'no household': edited((d) => d.remove('household')),
      'amount 1.5': edited((d) => firstTransaction(d)['amount'] = 1.5),
      'amount as text': edited((d) => firstTransaction(d)['amount'] = '100'),
      'an unknown kind': edited((d) => firstTransaction(d)['kind'] = 'loan'),
      'an unknown origin': edited(
        (d) => firstTransaction(d)['origin'] = 'magic',
      ),
      'a day that does not exist': edited(
        (d) => firstTransaction(d)['occurred_on'] = '2026-02-30',
      ),
      'a bad moment': edited(
        (d) => firstTransaction(d)['occurred_at'] = 'yesterday',
      ),
      'a tag that is not text': edited(
        (d) => firstTransaction(d)['tags'] = [1],
      ),
      'no note': edited((d) => firstTransaction(d).remove('note')),
      'an income on a private fund alias': edited(
        (d) => firstTransaction(d)['account_id'] = 'pf:1',
      ),
      'an invalid rate': edited(
        (d) => firstTransaction(d)['fx_to_main'] = '1,5',
      ),
      'an unknown zone': edited(
        (d) => _array(d, 'accounts').first['zone'] = 'family',
      ),
      'an unknown account type': edited(
        (d) => _array(d, 'accounts').first['type'] = 'platinum',
      ),
      'a bad currency': edited(
        (d) => _array(d, 'accounts').first['currency'] = 'dong',
      ),
      'an unknown op': edited(
        (d) => _array(d, 'history').first['op'] = 'merge',
      ),
      'a template amount without currency': edited(
        (d) => _array(d, 'templates').first['currency'] = null,
      ),
      'a transfer with a category': edited(
        (d) => _byId(d, 'transactions', 't-t1')['category_id'] = 'food',
      ),
    };

    for (final MapEntry(:key, :value) in cases.entries) {
      test(key, () {
        expect(
          decodeLedgerJson(value, membershipId: _me),
          const Err<LedgerJson, Failure>(InvalidDataFailure()),
        );
      });
    }

    test('the valid file itself reads', () {
      expect(
        decodeLedgerJson(jsonEncode(valid), membershipId: _me).isOk,
        isTrue,
      );
    });
  });

  test('toString holds no name, note or amount', () {
    final read = _decode(_encode(_fullLedger()));

    for (final text in [read.toString(), read.household.toString()]) {
      expect(text, isNot(contains('Nhà mình')));
      expect(text, isNot(contains('15000000')));
    }
  });
}
