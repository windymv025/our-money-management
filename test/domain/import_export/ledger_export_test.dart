import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final DayRange _period = DayRange(
  CalendarDay(2026, 11, 5),
  CalendarDay(2026, 12, 4),
);
final CalendarDay _day = CalendarDay(2026, 11, 25);
final DateTime _deleted = DateTime.utc(2026, 11, 26);

/// Labels whose words are easy to read in the expectations.
final ExportLabels _labels = ExportLabels(
  column: (column) => column.name,
  transactionsTitle: 'Giao dịch',
  accountsTitle: 'Tài khoản tiền',
  categoriesTitle: 'Danh mục',
  income: 'Thu',
  expense: 'Chi',
  transfer: 'Chuyển khoản nội bộ',
  incomeCategory: 'Thu (danh mục)',
  expenseCategory: 'Chi (danh mục)',
  accountType: (type) => 'type:${type.name}',
  privateFund: 'Tài khoản riêng',
  yes: 'Có',
  deletedEventSuffix: ' (đã xoá)',
  memberName: (uid) => uid == 'u1' ? 'Lan' : 'Thành viên cũ',
);

/// UTC as it is, so the "Giờ" column does not hang on the test machine.
DateTime _utc(DateTime moment) => moment.toUtc();

List<ExportTable> _export(LedgerSnapshot snapshot, {DayRange? range}) =>
    ledgerExportTables(snapshot, labels: _labels, range: range, toLocal: _utc);

ExportTable _transactions(LedgerSnapshot snapshot, {DayRange? range}) =>
    _export(snapshot, range: range).first;

/// The rows of [table] as text, for short expectations.
List<List<String>> _text(ExportTable table) => [
  for (final row in table.rows)
    [
      for (final cell in row)
        switch (cell) {
          ExportText(:final text) => text,
          ExportNumber() => 'n:${cell.decimal}',
          ExportDate(:final day) => 'd:${day.iso}',
          ExportEmpty() => '',
        },
    ],
];

/// The cell of [column] in [row] of the transactions table.
ExportCell _cell(List<ExportCell> row, ExportColumn column) =>
    row[transactionColumns.indexOf(column)];

final List<Account> _accounts = [
  account('A', name: 'Ví', type: AccountType.cash),
  account('B', name: 'Techcombank'),
  account('U', name: 'Ví USD', initialBalance: usd(0)),
];

final List<Category> _categories = [
  category('food', name: 'Ăn uống'),
  category('market', name: 'Đi chợ', parentId: 'food'),
  category('salary', name: 'Lương', kind: CategoryKind.income),
  category('fees', name: 'Phí'),
];

LedgerSnapshot _ledger(List<Transaction> transactions) => LedgerSnapshot(
  accounts: _accounts,
  categories: _categories,
  transactions: transactions,
);

DateTime _at(int hour, [int minute = 0]) =>
    DateTime.utc(_day.year, _day.month, _day.day, hour, minute);

void main() {
  group('the event column (Story 15.3)', () {
    test('is the last column and names the event, a deleted one with its '
        'suffix', () {
      expect(transactionColumns.last, ExportColumn.event);
      final table = _transactions(
        LedgerSnapshot(
          accounts: _accounts,
          categories: _categories,
          events: [
            event('ev-1', name: 'Cưới Hà'),
            event('ev-2', name: 'Cũ', deletedAt: _deleted),
          ],
          transactions: [
            income(
              'in',
              amount: vnd(100),
              eventId: 'ev-1',
              occurredAt: _at(8),
              occurredOn: _day,
            ),
            expense(
              'out',
              amount: vnd(200),
              eventId: 'ev-2',
              occurredAt: _at(9),
              occurredOn: _day,
            ),
            expense(
              'gone',
              amount: vnd(300),
              eventId: 'nope',
              occurredAt: _at(10),
              occurredOn: _day,
            ),
            expense(
              'plain',
              amount: vnd(400),
              occurredAt: _at(11),
              occurredOn: _day,
            ),
          ],
        ),
      );

      expect(
        [
          for (final row in table.rows)
            _text(
              ExportTable(key: 'k', title: 't', headers: const [], rows: [row]),
            ).single.last,
        ],
        ['Cưới Hà', 'Cũ (đã xoá)', 'nope', ''],
      );
    });

    test('the first 14 columns are the import template as before', () {
      expect(transactionColumns.take(14).toList(), [
        ExportColumn.date,
        ExportColumn.time,
        ExportColumn.kind,
        ExportColumn.amount,
        ExportColumn.currency,
        ExportColumn.account,
        ExportColumn.toAccount,
        ExportColumn.fxRate,
        ExportColumn.toAmount,
        ExportColumn.fee,
        ExportColumn.category,
        ExportColumn.subcategory,
        ExportColumn.note,
        ExportColumn.tags,
      ]);
    });
  });

  group('ledgerExportTables', () {
    test('has the transactions, accounts and categories tables in order', () {
      final tables = _export(_ledger(const []), range: _period);

      expect(
        [for (final table in tables) table.key],
        ['transactions', 'accounts', 'categories'],
      );
      expect(
        [for (final table in tables) table.title],
        ['Giao dịch', 'Tài khoản tiền', 'Danh mục'],
      );
      expect(tables[0].headers, [
        'date',
        'time',
        'kind',
        'amount',
        'currency',
        'account',
        'toAccount',
        'fxRate',
        'toAmount',
        'fee',
        'category',
        'subcategory',
        'note',
        'tags',
        'adjustment',
        'createdBy',
        'id',
        'event',
      ]);
      expect(tables[1].headers, [
        'name',
        'kind',
        'group',
        'currency',
        'initialBalance',
        'includeInTotal',
        'hidden',
        'id',
      ]);
      expect(tables[2].headers, ['name', 'kind', 'parent', 'hidden', 'id']);
    });

    test('writes income, a negative expense, a transfer with its fee on its '
        'row and an adjustment, oldest first', () {
      final table = _transactions(
        _ledger([
          expense(
            'refund',
            amount: vnd(-50000),
            categoryId: 'market',
            occurredOn: _day,
            occurredAt: _at(20, 5),
            note: 'Trả hàng',
            tags: const ['chợ', 'hoàn'],
          ),
          income(
            'salary-in',
            amount: vnd(5000000),
            account: owned('B'),
            occurredOn: _day,
            occurredAt: _at(9),
          ),
          transfer(
            'move',
            amount: vnd(2000000),
            from: owned('B'),
            to: owned('A'),
            occurredOn: _day,
            occurredAt: _at(18, 30),
          ),
          fee(
            'move-fee',
            transferId: 'move',
            amount: vnd(3300),
            account: owned('B'),
            occurredOn: _day,
            occurredAt: _at(18, 30),
          ),
          income(
            'adjust',
            amount: vnd(12000),
            origin: TransactionOrigin.adjustment,
            occurredOn: _day.addDays(-1),
            occurredAt: _at(7),
            createdBy: 'gone',
          ),
        ]),
        range: _period,
      );

      expect(_text(table), [
        [
          'd:2026-11-24',
          '07:00',
          'Thu',
          'n:12000',
          'VND',
          'Ví',
          '',
          '',
          '',
          '',
          'Lương',
          '',
          '',
          '',
          'Có',
          'Thành viên cũ',
          'adjust',
          '',
        ],
        [
          'd:2026-11-25',
          '09:00',
          'Thu',
          'n:5000000',
          'VND',
          'Techcombank',
          '',
          '',
          '',
          '',
          'Lương',
          '',
          '',
          '',
          '',
          'Lan',
          'salary-in',
          '',
        ],
        [
          'd:2026-11-25',
          '18:30',
          'Chuyển khoản nội bộ',
          'n:2000000',
          'VND',
          'Techcombank',
          'Ví',
          '',
          '',
          'n:3300',
          '',
          '',
          '',
          '',
          '',
          'Lan',
          'move',
          '',
        ],
        [
          'd:2026-11-25',
          '20:05',
          'Chi',
          'n:-50000',
          'VND',
          'Ví',
          '',
          '',
          '',
          '',
          'Ăn uống',
          'Đi chợ',
          'Trả hàng',
          'chợ, hoàn',
          '',
          'Lan',
          'refund',
          '',
        ],
      ]);
    });

    test('a fee whose transfer is not exported is a plain expense row', () {
      final ledger = _ledger([
        transfer(
          'move',
          amount: vnd(2000000),
          occurredOn: _period.first.addDays(-1),
          occurredAt: _at(18),
        ),
        fee(
          'move-fee',
          transferId: 'move',
          amount: vnd(3300),
          occurredOn: _period.first,
          occurredAt: _at(18),
        ),
      ]);

      final table = _transactions(ledger, range: _period);

      expect(table.rows, hasLength(1));
      expect(
        _cell(table.rows.single, ExportColumn.id),
        const ExportText('move-fee'),
      );
      expect(
        _cell(table.rows.single, ExportColumn.kind),
        const ExportText('Chi'),
      );
      expect(
        _cell(table.rows.single, ExportColumn.category),
        const ExportText('Phí'),
      );
      // Every day: the fee is back on its transfer's row.
      final all = _transactions(ledger);
      expect(all.rows, hasLength(1));
      expect(_cell(all.rows.single, ExportColumn.id), const ExportText('move'));
      expect(
        _cell(all.rows.single, ExportColumn.fee),
        const ExportNumber(3300, 0),
      );
    });

    test(
      'writes "Tài khoản riêng" for the private fund of another member, never '
      'its name or ID',
      () {
        final table = _transactions(
          _ledger([
            transfer(
              'to-fund',
              amount: vnd(100000),
              to: const AccountRef.privateFundOf('m2'),
            ),
            transfer(
              'from-fund',
              amount: vnd(50000),
              from: const AccountRef.privateFundOf('m2'),
              to: owned('A'),
            ),
          ]),
        );

        // Same moment: by ID, "from-fund" first.
        final rows = _text(table);
        expect(rows[0][5], 'Tài khoản riêng');
        expect(rows[1][6], 'Tài khoản riêng');
        expect(
          rows.expand((row) => row).where((cell) => cell.contains('m2')),
          isEmpty,
        );
      },
    );

    test('leaves out deleted transactions, the fee of a deleted transfer and '
        'the transactions of a deleted account', () {
      final table = _transactions(
        LedgerSnapshot(
          accounts: [
            ..._accounts,
            account('X', name: 'Đã xoá', deletedAt: _deleted),
          ],
          categories: _categories,
          transactions: [
            expense('gone', amount: vnd(1000), deletedAt: _deleted),
            transfer('gone-move', amount: vnd(5000), deletedAt: _deleted),
            fee('gone-fee', transferId: 'gone-move', amount: vnd(100)),
            expense('on-x', amount: vnd(2000), account: owned('X')),
            expense('kept', amount: vnd(3000)),
          ],
        ),
      );

      expect(
        [for (final row in table.rows) _cell(row, ExportColumn.id)],
        [const ExportText('kept')],
      );
    });

    test('an empty range still has the headers and every account and '
        'category', () {
      final tables = _export(
        _ledger([
          expense(
            'old',
            amount: vnd(1000),
            occurredOn: CalendarDay(2020, 1, 1),
          ),
        ]),
        range: _period,
      );

      expect(tables[0].rows, isEmpty);
      expect(tables[0].headers, hasLength(transactionColumns.length));
      expect(tables[1].rows, hasLength(_accounts.length));
      expect(tables[2].rows, hasLength(_categories.length));
    });

    test(
      "the type of the exporter's own private fund is \"Tài khoản riêng\"",
      () {
        final tables = _export(
          LedgerSnapshot(
            accounts: [
              account('S', name: 'Quỹ nhà', type: AccountType.fund),
              account(
                'P',
                name: 'Quỹ của tôi',
                type: AccountType.fund,
                visibility: const AccountVisibility.private('m1'),
              ),
            ],
          ),
        );

        final rows = _text(tables[1]);
        expect(rows.firstWhere((row) => row.last == 'S')[1], 'type:fund');
        expect(rows.firstWhere((row) => row.last == 'P')[1], 'Tài khoản riêng');
      },
    );

    test('writes a USD amount with two digits and fxToMain as stored', () {
      final table = _transactions(
        _ledger([
          expense(
            'usd',
            amount: usd(1250),
            account: owned('U'),
            fxToMain: '25000',
          ),
          transfer(
            'fx',
            amount: vnd(250000),
            from: owned('A'),
            to: owned('U'),
            toAmount: usd(1000),
            toFxToMain: '25000',
          ),
        ]),
      );

      final usdRow = table.rows.firstWhere(
        (row) => _cell(row, ExportColumn.id) == const ExportText('usd'),
      );
      expect(_cell(usdRow, ExportColumn.amount), const ExportNumber(1250, 2));
      expect(
        (_cell(usdRow, ExportColumn.amount) as ExportNumber).decimal,
        '12.50',
      );
      expect(_cell(usdRow, ExportColumn.currency), const ExportText('USD'));
      expect(_cell(usdRow, ExportColumn.fxRate), const ExportText('25000'));
      final fxRow = table.rows.firstWhere(
        (row) => _cell(row, ExportColumn.id) == const ExportText('fx'),
      );
      expect(_cell(fxRow, ExportColumn.toAmount), const ExportNumber(1000, 2));
      expect(_cell(fxRow, ExportColumn.fxRate), const ExportEmpty());
    });

    test('a deleted category nobody took over gets the suffix; one that '
        'was replaced gets none (Story 3.18)', () {
      final labels = ExportLabels(
        column: (column) => column.name,
        transactionsTitle: 'Giao dịch',
        accountsTitle: 'Tài khoản tiền',
        categoriesTitle: 'Danh mục',
        income: 'Thu',
        expense: 'Chi',
        transfer: 'Chuyển khoản nội bộ',
        incomeCategory: 'Thu (danh mục)',
        expenseCategory: 'Chi (danh mục)',
        accountType: (type) => 'type:${type.name}',
        privateFund: 'Tài khoản riêng',
        yes: 'Có',
        memberName: (uid) => uid,
        deletedCategorySuffix: ' (đã xoá)',
      );
      final deletedAt = DateTime.utc(2026, 11);
      final snapshot = LedgerSnapshot(
        accounts: [account('A')],
        categories: [
          category('lost', name: 'Mất', deletedAt: deletedAt),
          category(
            'moved',
            name: 'Chuyển',
            deletedAt: deletedAt,
            replacedBy: 'food',
          ),
          category('food', name: 'Ăn uống'),
        ],
        transactions: [
          expense('t1', amount: vnd(1000), categoryId: 'lost'),
          expense('t2', amount: vnd(1000), categoryId: 'moved'),
        ],
      );
      final rows = ledgerExportTables(
        snapshot,
        labels: labels,
        toLocal: _utc,
      ).first.rows;
      ExportCell categoryOf(String id) => _cell(
        rows.firstWhere((row) => _cell(row, ExportColumn.id) == ExportText(id)),
        ExportColumn.category,
      );
      expect(categoryOf('t1'), const ExportText('Mất (đã xoá)'));
      expect(categoryOf('t2'), const ExportText('Chuyển'));
    });

    test('writes the ID of an account or category the snapshot does not '
        'have', () {
      final table = _transactions(
        _ledger([
          expense(
            'lost',
            amount: vnd(1000),
            account: owned('missing-acc'),
            categoryId: 'missing-cat',
          ),
        ]),
      );

      final row = table.rows.single;
      expect(_cell(row, ExportColumn.account), const ExportText('missing-acc'));
      expect(
        _cell(row, ExportColumn.category),
        const ExportText('missing-cat'),
      );
      expect(_cell(row, ExportColumn.subcategory), const ExportEmpty());
    });

    test('writes "Điều chỉnh số dư" (the adjustment header) for a balance '
        'adjustment whose category the snapshot does not have (Story 6.2)', () {
      final table = _transactions(
        _ledger([
          income(
            'adjust',
            amount: vnd(1000),
            account: owned('A'),
            categoryId: 'missing-adjustment-cat',
            occurredOn: _day,
            occurredAt: _at(9),
            origin: TransactionOrigin.adjustment,
          ),
        ]),
      );

      final row = table.rows.single;
      expect(
        _cell(row, ExportColumn.category),
        ExportText(_labels.column(ExportColumn.adjustment)),
      );
      expect(_cell(row, ExportColumn.subcategory), const ExportEmpty());
    });

    test('takes the day from occurredOn and the time from occurredAt in '
        'device time', () {
      // 23:30 UTC on the 24th is 06:30 on the 25th in Vietnam.
      final table = ledgerExportTables(
        _ledger([
          expense(
            'late',
            amount: vnd(1000),
            occurredOn: CalendarDay(2026, 11, 24),
            occurredAt: DateTime.utc(2026, 11, 24, 23, 30),
          ),
        ]),
        labels: _labels,
        toLocal: (moment) => moment.toUtc().add(const Duration(hours: 7)),
      ).first;

      final row = table.rows.single;
      expect(
        _cell(row, ExportColumn.date),
        ExportDate(CalendarDay(2026, 11, 24)),
      );
      expect(_cell(row, ExportColumn.time), const ExportText('06:30'));
    });

    test('lists every live account in display order, hidden ones included', () {
      final tables = _export(
        LedgerSnapshot(
          accountGroups: [
            accountGroup('g-bank', name: 'Ngân hàng', sortOrder: 1),
            accountGroup('g-cash', name: 'Tiền mặt'),
            accountGroup('g-old', name: 'Cũ', deletedAt: _deleted),
          ],
          accounts: [
            account(
              'bank',
              name: 'Techcombank',
              groupId: 'g-bank',
              initialBalance: vnd(1500000),
            ),
            account(
              'cash',
              name: 'Ví',
              type: AccountType.cash,
              groupId: 'g-cash',
              hidden: true,
            ),
            account(
              'fund',
              name: 'Quỹ du lịch',
              type: AccountType.fund,
              includeInTotal: false,
            ),
            account(
              'orphan',
              name: 'Lẻ',
              groupId: 'g-old',
              initialBalance: usd(-1250),
            ),
            account('dead', name: 'Đã xoá', deletedAt: _deleted),
          ],
        ),
      );

      expect(_text(tables[1]), [
        ['Ví', 'type:cash', 'Tiền mặt', 'VND', 'n:0', 'Có', 'Có', 'cash'],
        [
          'Techcombank',
          'type:bank',
          'Ngân hàng',
          'VND',
          'n:1500000',
          'Có',
          '',
          'bank',
        ],
        ['Lẻ', 'type:bank', '', 'USD', 'n:-12.50', 'Có', '', 'orphan'],
        ['Quỹ du lịch', 'type:fund', '', 'VND', 'n:0', '', '', 'fund'],
      ]);
    });

    test('lists every live category, expense then income, parents before '
        'their subcategories', () {
      final tables = _export(
        LedgerSnapshot(
          categories: [
            category('salary', name: 'Lương', kind: CategoryKind.income),
            category('market', name: 'Đi chợ', parentId: 'food', hidden: true),
            category('food', name: 'Ăn uống'),
            category('fees', name: 'Phí', sortOrder: 3),
            category('dead', name: 'Đã xoá', deletedAt: _deleted),
          ],
        ),
      );

      expect(_text(tables[2]), [
        ['Ăn uống', 'Chi (danh mục)', '', '', 'food'],
        ['Đi chợ', 'Chi (danh mục)', 'Ăn uống', 'Có', 'market'],
        ['Phí', 'Chi (danh mục)', '', '', 'fees'],
        ['Lương', 'Thu (danh mục)', '', '', 'salary'],
      ]);
    });
  });

  group('unsyncedTransactionsTable', () {
    test('has one row per transaction in order, deleted ones included, with '
        '"Đã xoá" last', () {
      final table = unsyncedTransactionsTable(
        [
          expense('b', amount: vnd(2000), occurredOn: _day),
          expense(
            'a',
            amount: vnd(1000),
            occurredOn: _day.addDays(-3),
            deletedAt: _deleted,
          ),
          transfer(
            't',
            amount: vnd(5000),
            to: const AccountRef.privateFundOf('m2'),
          ),
        ],
        LedgerSnapshot(),
        labels: _labels,
        toLocal: _utc,
      );

      expect(table.key, 'transactions');
      expect(table.headers.last, 'deleted');
      expect(table.headers, hasLength(transactionColumns.length + 1));
      final rows = _text(table);
      expect([for (final row in rows) row[16]], ['b', 'a', 't']);
      expect([for (final row in rows) row.last], ['', 'Có', '']);
      // No ledger: accounts and categories by ID.
      expect(rows[0][5], 'A');
      expect(rows[0][10], 'food');
      expect(rows[2][5], 'A');
      expect(rows[2][6], 'Tài khoản riêng');
    });

    test('writes a fee as its own expense row', () {
      final table = unsyncedTransactionsTable(
        [
          transfer('t', amount: vnd(5000)),
          fee('t-fee', transferId: 't', amount: vnd(100)),
        ],
        _ledger(const []),
        labels: _labels,
        toLocal: _utc,
      );

      final rows = _text(table);
      expect(rows, hasLength(2));
      expect(rows[0][9], '');
      expect(rows[1][2], 'Chi');
      expect(rows[1][3], 'n:100');
      expect(rows[1][10], 'Phí');
    });
  });

  group('ExportNumber', () {
    test('writes plain decimal text', () {
      expect(const ExportNumber(-392000, 0).decimal, '-392000');
      expect(const ExportNumber(1250, 2).decimal, '12.50');
      expect(const ExportNumber(-5, 2).decimal, '-0.05');
      expect(const ExportNumber(0, 2).decimal, '0.00');
      expect(ExportNumber.money(usd(100)).decimal, '1.00');
    });

    test('keeps amounts out of toString', () {
      expect(const ExportNumber(392000, 0).toString(), isNot(contains('392')));
      expect(const ExportText('Chợ').toString(), isNot(contains('Chợ')));
    });
  });
}
