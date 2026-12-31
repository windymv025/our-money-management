import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart'
    show accountNameMaxLength;
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/import_template.dart';
import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_fee.dart';

import '../../support/ledger_fixtures.dart';

ExportLabels _labels(String lang) => ExportLabels(
  column: (column) => '${column.name}-$lang',
  transactionsTitle: 'Giao dịch',
  accountsTitle: 'Tài khoản tiền',
  categoriesTitle: 'Danh mục',
  income: lang == 'vi' ? 'Thu' : 'Income',
  expense: lang == 'vi' ? 'Chi' : 'Expense',
  transfer: lang == 'vi' ? 'Chuyển khoản nội bộ' : 'Transfer',
  incomeCategory: 'Thu',
  expenseCategory: 'Chi',
  accountType: (type) => type.name,
  privateFund: 'Tài khoản riêng',
  yes: 'Có',
  memberName: (uid) => uid,
);

final ExportLabels _vi = _labels('vi');
final List<ExportLabels> _both = [_vi, _labels('en')];

ExportText _t(String text) => ExportText(text);

/// A template workbook with [rows], each a map from column to cell, and
/// the version [version] on its info sheet (no info sheet when `null`).
ExportFile _file(
  List<Map<ExportColumn, ExportCell>> rows, {
  int? version = importTemplateVersion,
  List<ExportColumn> columns = importTemplateColumns,
}) {
  final table = ExportTable(
    key: 'transactions',
    title: 'Giao dịch',
    headers: [for (final column in columns) _vi.column(column)],
    rows: [
      for (final row in rows)
        [for (final column in columns) row[column] ?? const ExportEmpty()],
    ],
  );
  return ExportFile(
    name: 'x.xlsx',
    mimeType: xlsxMimeType,
    bytes: encodeXlsx(
      [table],
      info: version == null
          ? null
          : ExportInfo(
              title: 'Thông tin',
              rows: [('Phiên bản mẫu', ExportNumber(version, 0))],
            ),
    ),
  );
}

Map<ExportColumn, ExportCell> _expenseRow({
  ExportCell? date,
  String account = 'Ví',
  String category = 'Ăn uống',
  String sub = '',
  int amount = 45000,
  String note = '',
}) => {
  ExportColumn.date: date ?? ExportDate(CalendarDay(2026, 12, 1)),
  ExportColumn.time: _t('08:30'),
  ExportColumn.kind: _t('Chi'),
  ExportColumn.amount: ExportNumber(amount, 0),
  ExportColumn.account: _t(account),
  ExportColumn.category: _t(category),
  ExportColumn.subcategory: _t(sub),
  ExportColumn.note: _t(note),
};

Map<ExportColumn, ExportCell> _transferRow({
  ExportCell? toAmount,
  ExportCell? fee,
  String to = 'Ngân hàng',
  ExportCell amount = const ExportNumber(500000, 0),
}) => {
  ExportColumn.date: ExportDate(CalendarDay(2026, 12, 3)),
  ExportColumn.kind: _t('Chuyển khoản nội bộ'),
  ExportColumn.amount: amount,
  ExportColumn.account: _t('Ví'),
  ExportColumn.toAccount: _t(to),
  ExportColumn.toAmount: ?toAmount,
  ExportColumn.fee: ?fee,
};

ParsedTemplate _parse(ExportFile file) {
  final result = parseTemplate(file.bytes, labels: _both);
  return (result as Ok<ParsedTemplate, ImportFileProblem>).value;
}

ImportFileProblem? _problem(ExportFile file) =>
    switch (parseTemplate(file.bytes, labels: _both)) {
      Err(:final error) => error,
      Ok() => null,
    };

ImportContext _context(
  LedgerSnapshot snapshot, {
  ImportMapping mapping = ImportMapping.none,
  Map<String, String> rates = const {},
}) => ImportContext(
  householdId: 'hid',
  snapshot: snapshot,
  mainCurrency: 'VND',
  rates: rates,
  batchId: 'batch-1',
  feeCategoryName: 'Phí',
  mapping: mapping,
);

LedgerSnapshot _household({List<Transaction> transactions = const []}) =>
    LedgerSnapshot(
      accounts: [
        account('wallet', name: 'Ví', type: AccountType.cash),
        account('bank', name: 'Ngân hàng'),
        account(
          'usd',
          name: 'Ví USD',
          initialBalance: usd(0),
          initialFxToMain: '25000',
        ),
      ],
      categories: [
        category('food', name: 'Ăn uống'),
        category('breakfast', name: 'Sáng', parentId: 'food'),
        category('pay', name: 'Lương', kind: CategoryKind.income),
      ],
      transactions: transactions,
    );

List<Transaction> _transactions(ImportPlan plan) => [
  for (final operation in plan.operations)
    for (final change in operation.changes)
      if (change is TransactionChange) change.after,
];

void main() {
  group('an export with the event column (Story 15.3)', () {
    test('reads back through parseTemplate: the same rows as without the '
        'column, no errors', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('wallet', name: 'Ví', type: AccountType.cash)],
        categories: [category('food', name: 'Ăn uống')],
        events: [event('ev-1', name: 'Cưới Hà')],
        transactions: [
          expense(
            'a',
            amount: vnd(45000),
            account: owned('wallet'),
            note: 'sáng',
            eventId: 'ev-1',
            occurredOn: CalendarDay(2026, 12, 1),
          ),
          expense(
            'b',
            amount: vnd(12000),
            account: owned('wallet'),
            occurredOn: CalendarDay(2026, 12, 2),
          ),
        ],
      );
      final table = ledgerExportTables(
        snapshot,
        labels: _vi,
        toLocal: (moment) => moment.toUtc(),
      ).first;
      expect(table.headers.last, _vi.column(ExportColumn.event));
      expect(table.rows.any((row) => row.last == _t('Cưới Hà')), isTrue);
      final without = ExportTable(
        key: table.key,
        title: table.title,
        headers: table.headers.sublist(0, table.headers.length - 1),
        rows: [for (final row in table.rows) row.sublist(0, row.length - 1)],
      );
      ExportFile fileOf(ExportTable t) => ExportFile(
        name: 'x.xlsx',
        mimeType: xlsxMimeType,
        bytes: encodeXlsx([t]),
      );

      final withColumn = _parse(fileOf(table));
      final plain = _parse(fileOf(without));

      expect(withColumn.errors, isEmpty);
      expect(withColumn.rows, hasLength(2));
      expect(withColumn.rows.length, plain.rows.length);
      for (final (index, row) in withColumn.rows.indexed) {
        final other = plain.rows[index];
        expect(
          [row.day, row.kind, row.amount, row.account, row.category, row.note],
          [
            other.day,
            other.kind,
            other.amount,
            other.account,
            other.category,
            other.note,
          ],
        );
      }
    });
  });

  group('template file', () {
    test('has the export columns and a version', () {
      final file = importTemplateFile(
        _vi,
        infoTitle: 'Thông tin',
        versionLabel: 'Phiên bản mẫu',
      );

      expect(file.name, importTemplateFileName);
      final parsed = parseTemplate(file.bytes, labels: [_vi]);
      expect(parsed, isA<Ok<ParsedTemplate, ImportFileProblem>>());
      expect(
        (parsed as Ok<ParsedTemplate, ImportFileProblem>).value.rows,
        isEmpty,
      );
      expect(importTemplateTable(_vi).headers, [
        for (final column in transactionColumns.take(14)) _vi.column(column),
      ]);
      expect(importTemplateColumns, transactionColumns.take(14).toList());
    });
  });

  group('parseTemplate', () {
    test('reads rows, with the words of either language', () {
      final parsed = _parse(
        _file([
          _expenseRow(note: ' sáng '),
          {
            ExportColumn.date: _t('02/12/2026'),
            ExportColumn.time: _t('23:58'),
            ExportColumn.kind: _t('Income'),
            ExportColumn.amount: _t('1.5E7'),
            ExportColumn.account: _t('Ngân hàng'),
            ExportColumn.category: _t('Lương'),
            ExportColumn.tags: _t('a, b;c'),
          },
        ]),
      );

      expect(parsed.errors, isEmpty);
      final first = parsed.rows[0];
      expect(first.day, CalendarDay(2026, 12, 1));
      expect((first.hour, first.minute), (8, 30));
      expect(first.kind, TransactionKind.expense);
      expect(first.amount, '45000');
      expect(first.note, 'sáng');
      final second = parsed.rows[1];
      expect(second.day, CalendarDay(2026, 12, 2));
      expect((second.hour, second.minute), (23, 58));
      expect(second.kind, TransactionKind.income);
      expect(second.amount, '15000000');
      expect(second.tags, ['a', 'b', 'c']);
    });

    test('finds columns by name, in any order, with extra columns', () {
      final parsed = _parse(
        _file(
          [_expenseRow()],
          columns: [
            ExportColumn.id,
            ...importTemplateColumns.reversed,
            ExportColumn.createdBy,
          ],
        ),
      );

      expect(parsed.rows, hasLength(1));
      expect(parsed.rows.single.account, 'Ví');
    });

    test('is a wrong format without the columns the import needs', () {
      expect(
        _problem(
          _file(
            [_expenseRow()],
            columns: [ExportColumn.date, ExportColumn.kind],
          ),
        ),
        ImportFileProblem.wrongFormat,
      );
    });

    test('is unreadable when the bytes are not a workbook', () {
      final result = parseTemplate(
        Uint8List.fromList([1, 2, 3]),
        labels: _both,
      );

      expect(result, isA<Err<ParsedTemplate, ImportFileProblem>>());
      expect(
        (result as Err<ParsedTemplate, ImportFileProblem>).error,
        ImportFileProblem.unreadable,
      );
    });

    test('refuses a newer template and accepts a file with no version', () {
      expect(
        _problem(_file([_expenseRow()], version: importTemplateVersion + 1)),
        ImportFileProblem.newerVersion,
      );
      expect(_problem(_file([_expenseRow()], version: null)), isNull);
    });

    test('reads thousands separators in typed amounts, never as decimals', () {
      List<String> amounts(List<String> texts) => _parse(
        _file([
          for (final text in texts)
            {..._expenseRow(), ExportColumn.amount: _t(text)},
        ]),
      ).rows.map((row) => row.amount).toList();

      expect(
        amounts(['14.000', '1.500.000', '1,500,000', '1.500.000,5', '12,5']),
        ['14000', '1500000', '1500000', '1500000.5', '12.5'],
      );
      // A leading zero is never a thousands group: `0.500` is a half.
      expect(amounts(['0.500', '0,500']), ['0.5', '0.5']);
    });

    test('reads a plain number as a day only in the years 2000 to 2100', () {
      final parsed = _parse(
        _file([
          _expenseRow(date: const ExportNumber(46000, 0)),
          _expenseRow(date: const ExportNumber(14000, 0)),
          _expenseRow(date: const ExportText('NaN')),
        ]),
      );

      expect([for (final row in parsed.rows) row.row], [2]);
      expect([for (final error in parsed.errors) error.row], [3, 4]);
    });

    test('a rate that is typed but not a rate is a row error', () {
      final parsed = _parse(
        _file([
          {..._expenseRow(), ExportColumn.fxRate: _t('abc')},
          {..._expenseRow(), ExportColumn.fxRate: _t('0')},
          {..._expenseRow(), ExportColumn.fxRate: _t('25000,5')},
        ]),
      );

      expect(
        [for (final error in parsed.errors) (error.row, error.problem)],
        [(2, ImportRowProblem.missingRate), (3, ImportRowProblem.missingRate)],
      );
      expect(parsed.rows.single.fxRate, '25000,5');
    });

    test('reports each bad row with its sheet row and why', () {
      final parsed = _parse(
        _file([
          _expenseRow(date: _t('hôm qua')),
          _expenseRow(amount: 0),
          {..._expenseRow(), ExportColumn.kind: _t('Vay')},
          {..._expenseRow(), ExportColumn.account: const ExportEmpty()},
          {..._expenseRow(), ExportColumn.category: const ExportEmpty()},
          {..._expenseRow(), ExportColumn.currency: _t('đồng')},
          {..._expenseRow(), ExportColumn.time: _t('25:00')},
          {..._expenseRow(), ExportColumn.kind: _t('Chuyển khoản nội bộ')},
          {..._expenseRow(), ExportColumn.amount: const ExportNumber(1, 3)},
          const {},
          _expenseRow(),
        ]),
      );

      expect(
        [for (final error in parsed.errors) (error.row, error.problem)],
        [
          (2, ImportRowProblem.badDate),
          (3, ImportRowProblem.badAmount),
          (4, ImportRowProblem.badKind),
          (5, ImportRowProblem.missingAccount),
          (6, ImportRowProblem.missingCategory),
          (7, ImportRowProblem.badCurrency),
          (8, ImportRowProblem.badTime),
          (9, ImportRowProblem.missingToAccount),
        ],
      );
      // A blank row is skipped; 0.001 is a number, planning checks its
      // decimals against the currency.
      expect(parsed.rows.map((row) => row.row), [10, 12]);
    });
  });

  group('planTemplateImport', () {
    group('gold currency (Story 16.1)', () {
      const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      const mine = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
      const shared = GoldType(
        code: sjc,
        label: 'SJC',
        unit: GoldUnit.chi,
        fxToMain: '7000000',
        visibility: GoldTypeVisibility.shared(),
      );
      const private = GoldType(
        code: mine,
        label: 'Nhẫn',
        unit: GoldUnit.gram,
        fxToMain: '2000000',
        visibility: GoldTypeVisibility.private('m1'),
      );
      final snapshot = LedgerSnapshot(
        accounts: [
          account('wallet', name: 'Ví', type: AccountType.cash),
          account(
            'gold',
            name: 'Vàng',
            type: AccountType.gold,
            initialBalance: const Money(0, sjc),
          ),
          account(
            'ring',
            name: 'Nhẫn',
            type: AccountType.fund,
            initialBalance: const Money(0, mine),
            visibility: const AccountVisibility.private('m1'),
          ),
        ],
        categories: [category('pay', name: 'Lương', kind: CategoryKind.income)],
      );
      ImportPlan plan(String currency, String account) => planTemplateImport(
        _parse(
          _file([
            {
              ExportColumn.date: ExportDate(CalendarDay(2026, 12, 1)),
              ExportColumn.kind: _t('Thu'),
              ExportColumn.amount: const ExportNumber(125, 2),
              ExportColumn.currency: _t(currency),
              ExportColumn.account: _t(account),
              ExportColumn.category: _t('Lương'),
            },
          ]),
        ),
        ImportContext(
          householdId: 'hid',
          snapshot: snapshot,
          mainCurrency: 'VND',
          batchId: 'batch-1',
          feeCategoryName: 'Phí',
          goldTypes: const [shared],
          privateGoldTypes: const [private],
        ),
      );

      test('matches a Household type ignoring case', () {
        final result = plan('sjc (CHI)', 'Vàng');
        expect(result.errors, isEmpty);
        expect(_transactions(result).single.amount, const Money(125, sjc));
      });

      test('matches one of the importer private types', () {
        final result = plan('Nhẫn (gram)', 'Nhẫn');
        expect(result.errors, isEmpty);
        expect(_transactions(result).single.amount, const Money(125, mine));
      });

      test('a type nobody has is a row error', () {
        final result = plan('Bạc (chi)', 'Vàng');
        expect(result.errors.single.problem, ImportRowProblem.unknownGoldType);
        expect(result.rowCount, 0);
      });

      test('a type of another account currency is a mismatch', () {
        final result = plan('Nhẫn (gram)', 'Vàng');
        expect(result.errors.single.problem, ImportRowProblem.currencyMismatch);
      });
    });

    test('turns rows into import transactions with fixed IDs', () {
      final parsed = _parse(
        _file([_expenseRow(sub: 'Sáng', note: 'phở'), _expenseRow()]),
      );

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.errors, isEmpty);
      expect(plan.rowCount, 2);
      final first = _transactions(plan).first as Expense;
      expect(first.amount, vnd(45000));
      expect(first.categoryId, 'breakfast');
      expect(first.account, const AccountRef.owned('wallet'));
      expect(first.origin, TransactionOrigin.import);
      expect(first.importBatchId, 'batch-1');
      expect(first.occurredOn, CalendarDay(2026, 12, 1));
      expect(first.note, 'phở');
      expect(plan.newAccounts, isEmpty);
      expect(plan.newCategories, isEmpty);
      // The same typed row twice in one file: two rows, two IDs.
      final ids = _transactions(plan).map((t) => t.id).toList();
      expect(ids.toSet(), hasLength(2));
      expect(
        planTemplateImport(
          parsed,
          _context(_household()),
        ).operations.map((o) => o.primary.id),
        ids,
      );
    });

    test('gives a row the ID of its household, source and fingerprint', () {
      final parsed = _parse(_file([_expenseRow()]));

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(
        _transactions(plan).single.id,
        importRowId(
          'hid',
          importTemplateSource,
          '${parsed.rows.single.fingerprint}\u001f0',
        ),
      );
    });

    test('skips rows the household has and counts them', () {
      final parsed = _parse(_file([_expenseRow(), _expenseRow(amount: 10000)]));
      final first = planTemplateImport(parsed, _context(_household()));

      final again = planTemplateImport(
        parsed,
        _context(_household(transactions: _transactions(first))),
      );

      expect(again.rowCount, 0);
      expect(again.duplicateCount, 2);
      expect(again.operations, isEmpty);
    });

    group('after an undo', () {
      final now = DateTime.utc(2026, 12, 10);
      final undoneAt = DateTime.utc(2026, 12, 8);

      ImportContext withNow(LedgerSnapshot snapshot) => ImportContext(
        householdId: 'hid',
        snapshot: snapshot,
        mainCurrency: 'VND',
        batchId: 'batch-2',
        feeCategoryName: 'Phí',
        now: now,
      );

      List<Transaction> undone(ImportPlan plan, {DateTime? at}) => [
        for (final row in _transactions(plan))
          row.copyWith(deletedAt: at ?? undoneAt),
      ];

      test('restores the deleted rows, then updates them to the new batch', () {
        final parsed = _parse(
          _file([_expenseRow(), _expenseRow(amount: 10000)]),
        );
        final first = planTemplateImport(parsed, _context(_household()));

        final again = planTemplateImport(
          parsed,
          withNow(_household(transactions: undone(first))),
        );

        expect(again.duplicateCount, 0);
        expect(again.rowCount, 2);
        final ops = [for (final o in again.operations) o.primary.op];
        expect(ops, [
          WriteOp.restore,
          WriteOp.restore,
          WriteOp.update,
          WriteOp.update,
        ]);
        final update = again.operations.last.primary as TransactionChange;
        expect(update.after.importBatchId, 'batch-2');
        expect(update.before!.deletedAt, isNull);
      });

      test('counts them as duplicates when the restore window is over', () {
        final parsed = _parse(_file([_expenseRow()]));
        final first = planTemplateImport(parsed, _context(_household()));

        final again = planTemplateImport(
          parsed,
          withNow(
            _household(transactions: undone(first, at: DateTime.utc(2026, 10))),
          ),
        );

        expect(again.rowCount, 0);
        expect(again.duplicateCount, 1);
      });

      test(
        'keeps a row deleted by hand a duplicate while its import lives',
        () {
          final parsed = _parse(
            _file([_expenseRow(), _expenseRow(amount: 10000)]),
          );
          final first = planTemplateImport(parsed, _context(_household()));
          final rows = _transactions(first);

          final again = planTemplateImport(
            parsed,
            withNow(
              _household(
                transactions: [
                  rows.first.copyWith(deletedAt: undoneAt),
                  rows.last,
                ],
              ),
            ),
          );

          expect(again.rowCount, 0);
          expect(again.duplicateCount, 2);
        },
      );
    });

    test('continues after a stop: only the rows not written remain', () {
      final parsed = _parse(_file([_expenseRow(), _expenseRow(amount: 10000)]));
      final first = planTemplateImport(parsed, _context(_household()));

      final rest = planTemplateImport(
        parsed,
        _context(_household(transactions: [_transactions(first).first])),
      );

      expect(rest.duplicateCount, 1);
      expect(rest.rowCount, 1);
      expect(rest.operations.single.primary.id, _transactions(first).last.id);
    });

    test('proposes new accounts and categories and creates them first', () {
      final parsed = _parse(
        _file([
          _expenseRow(account: 'Tiết kiệm', category: 'Du lịch', sub: 'Vé'),
          _expenseRow(account: 'tiết kiệm', category: 'du lịch', sub: 'Vé'),
        ]),
      );

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.errors, isEmpty);
      expect(plan.newAccounts.map((e) => e.name), ['Tiết kiệm']);
      expect(plan.newCategories.map((e) => e.name), ['Du lịch', 'Vé']);
      expect(plan.newCategories.last.parentName, 'Du lịch');
      final creates = plan.operations
          .where((o) => o.primary is! TransactionChange)
          .map((o) => o.primary)
          .toList();
      expect(creates, hasLength(3));
      expect(creates[0], isA<AccountChange>());
      final top = (creates[1] as CategoryChange).after;
      final child = (creates[2] as CategoryChange).after;
      expect(child.parentId, top.id);
      expect(
        plan.operations.take(3).every((o) => o.primary is! TransactionChange),
        isTrue,
      );
      final tx = _transactions(plan);
      expect((tx[0] as Expense).categoryId, child.id);
      expect((tx[1] as Expense).categoryId, child.id);
    });

    test('maps a new name to an existing item when the owner chooses', () {
      final parsed = _parse(
        _file([_expenseRow(account: 'Tiền mặt', category: 'Ăn ngoài')]),
      );
      final mapping = ImportMapping.none
          .withAccount(importAccountKey('Tiền mặt'), 'wallet')
          .withCategory(
            importCategoryKey(CategoryKind.expense, 'Ăn ngoài'),
            'food',
          );

      final plan = planTemplateImport(
        parsed,
        _context(_household(), mapping: mapping),
      );

      final tx = _transactions(plan).single as Expense;
      expect(tx.account, const AccountRef.owned('wallet'));
      expect(tx.categoryId, 'food');
      expect(plan.operations, hasLength(1));
    });

    test('does not match an account the importer cannot see', () {
      // Another member's private fund is not in the snapshot, so its name
      // is a new account here, never a match.
      final parsed = _parse(_file([_expenseRow(account: 'Quỹ của Lan')]));

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.newAccounts.single.name, 'Quỹ của Lan');
    });

    test('keeps an income category apart from an expense one', () {
      final parsed = _parse(
        _file([
          {
            ..._expenseRow(),
            ExportColumn.kind: _t('Thu'),
            ExportColumn.category: _t('Ăn uống'),
          },
        ]),
      );

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.newCategories.single.categoryKind, CategoryKind.income);
      expect(_transactions(plan).single, isA<Income>());
    });

    test('ignores the subcategory when the household has none', () {
      final parsed = _parse(_file([_expenseRow(sub: 'Sáng')]));

      final plan = planTemplateImport(
        parsed,
        ImportContext(
          householdId: 'hid',
          snapshot: _household(),
          mainCurrency: 'VND',
          batchId: 'b',
          feeCategoryName: 'Phí',
          subcategoriesEnabled: false,
        ),
      );

      expect((_transactions(plan).single as Expense).categoryId, 'food');
    });

    test('a transfer ignores the category and may carry a fee', () {
      final parsed = _parse(
        _file([
          {
            ..._transferRow(fee: const ExportNumber(1100, 0)),
            ExportColumn.category: _t('Bỏ qua'),
          },
        ]),
      );

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.errors, isEmpty);
      expect(plan.newCategories.map((e) => e.name), ['Phí']);
      final transactions = _transactions(plan);
      final transfer = transactions.whereType<Transfer>().single;
      final fee = transactions.whereType<Expense>().single;
      expect(transfer.from, const AccountRef.owned('wallet'));
      expect(transfer.to, const AccountRef.owned('bank'));
      expect(fee.feeOf, transfer.id);
      expect(fee.id, transferFeeId(transfer.id));
      expect(fee.origin, TransactionOrigin.fee);
      expect(fee.amount, vnd(1100));
      expect(fee.importBatchId, 'batch-1');
      expect(plan.operations.last.companions.single, isA<TransactionChange>());
    });

    test('a transfer between two currencies needs the received amount', () {
      final parsed = _parse(
        _file([
          _transferRow(to: 'Ví USD', amount: const ExportNumber(2500000, 0)),
          _transferRow(
            to: 'Ví USD',
            amount: const ExportNumber(2500000, 0),
            toAmount: const ExportNumber(10000, 2),
          ),
        ]),
      );

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.errors.map((e) => (e.row, e.problem)), [
        (2, ImportRowProblem.badToAmount),
      ]);
      final transfer = _transactions(plan).single as Transfer;
      expect(transfer.toAmount, usd(10000));
      expect(transfer.toFxToMain, '25000');
      expect(transfer.fxToMain, isNull);
    });

    test('an account in another currency needs a rate', () {
      final parsed = _parse(
        _file([
          {
            ..._expenseRow(account: 'Ví USD'),
            ExportColumn.amount: const ExportNumber(1250, 2),
          },
        ]),
      );

      final without = planTemplateImport(parsed, _context(_household()));
      final withHouseholdRate = planTemplateImport(
        parsed,
        _context(_household(), rates: {'USD': '25000'}),
      );

      expect(without.errors.single.problem, ImportRowProblem.missingRate);
      expect(without.rowCount, 0);
      final tx = _transactions(withHouseholdRate).single as Expense;
      expect(tx.amount, usd(1250));
      expect(tx.fxToMain, '25000');
    });

    test('rejects a currency that is not the account currency', () {
      final parsed = _parse(
        _file([
          {..._expenseRow(), ExportColumn.currency: _t('usd')},
        ]),
      );

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.errors.single.problem, ImportRowProblem.currencyMismatch);
    });

    test('rejects more decimals than the currency holds', () {
      final parsed = _parse(
        _file([
          {..._expenseRow(), ExportColumn.amount: const ExportNumber(1, 3)},
        ]),
      );

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.errors.single.problem, ImportRowProblem.badAmount);
    });

    test('creates nothing for a row that fails', () {
      final parsed = _parse(
        _file([
          {
            ..._expenseRow(account: 'Mới', category: 'Mới'),
            ExportColumn.currency: _t('usd'),
          },
        ]),
      );

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.errors, hasLength(1));
      expect(plan.operations, isEmpty);
      expect(plan.newAccounts, isEmpty);
      expect(plan.newCategories, isEmpty);
    });

    test('a new name that is too long is a row error and creates nothing', () {
      final long = 'x' * (accountNameMaxLength + 1);
      final parsed = _parse(
        _file([
          _expenseRow(account: long),
          _expenseRow(category: long),
          _expenseRow(sub: long),
        ]),
      );

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.errors.map((e) => e.problem).toSet(), {
        ImportRowProblem.badName,
      });
      expect(plan.errors, hasLength(3));
      expect(plan.operations, isEmpty);
    });

    test('a transfer to the same account is an error', () {
      final parsed = _parse(_file([_transferRow(to: 'ví')]));

      final plan = planTemplateImport(parsed, _context(_household()));

      expect(plan.errors.single.problem, ImportRowProblem.sameAccount);
    });
  });
}
