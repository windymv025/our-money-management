import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/import_template.dart';
import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

const String _cash = 'Tiền mặt (Cash)';
const String _usd = '💵 USD Wallet';
const String _gold = '🪙 Vàng SJC (chỉ)';
const String _shared = '👨‍👩‍👧 MoMo - Quỹ chung';

Uint8List _sample() =>
    File('test/fixtures/money_manager/money_manager_export_sample.xlsx')
        .readAsBytesSync();

ParsedMoneyManager _read([List<List<ExportCell>>? rows]) {
  final bytes = rows == null ? _sample() : _file(rows);
  return (parseMoneyManager(
    bytes,
  ) as Ok<ParsedMoneyManager, ImportFileProblem>).value;
}

/// A Money Manager workbook with [rows] under the real header.
Uint8List _file(List<List<ExportCell>> rows) => encodeXlsx([
  ExportTable(
    key: 'mm',
    title: 'Money Manager',
    headers: const [
      'Date',
      'Account',
      'Category',
      'Subcategory',
      'Note',
      'VND',
      'Income/Expense',
      'Tag',
      'Description',
      'Amount',
      'Currency',
      'Account',
    ],
    rows: rows,
  ),
]);

List<ExportCell> _row({
  String date = '2026-12-01 08:30',
  String account = 'Cash',
  String category = 'Food',
  String note = '',
  int main = 14000,
  String kind = 'Expense',
  String description = '',
  String amount = '14000.0',
  String currency = 'VND',
}) => [
  ExportText(date),
  ExportText(account),
  ExportText(category),
  const ExportText(''),
  ExportText(note),
  ExportNumber(main, 0),
  ExportText(kind),
  const ExportText(''),
  ExportText(description),
  ExportText(amount),
  ExportText(currency),
  const ExportNumber(14000, 0),
];

MoneyManagerConversion _convert({
  Map<String, MoneyManagerChoice> choices = const {},
  Map<String, String> rates = const {},
}) => convertMoneyManager(
  _read(),
  mainCurrency: 'VND',
  rates: rates,
  choices: choices,
);

ImportContext _context(
  MoneyManagerConversion conversion, {
  LedgerSnapshot? snapshot,
  Map<AccountType, String> groupNames = const {},
}) => ImportContext(
  householdId: 'hid',
  snapshot: snapshot ?? LedgerSnapshot(),
  mainCurrency: 'VND',
  batchId: 'batch-1',
  feeCategoryName: 'Phí',
  adjustmentCategoryName: 'Điều chỉnh số dư',
  accountSetups: conversion.setups,
  groupNames: groupNames,
  source: moneyManagerSource,
);

List<Transaction> _transactions(ImportPlan plan) => [
  for (final operation in plan.operations)
    for (final change in operation.changes)
      if (change is TransactionChange) change.after,
];

void main() {
  group('parseMoneyManager', () {
    test('reads the sample: rows by position, no errors', () {
      final file = _read();

      expect(file.mainCurrency, 'VND');
      expect(file.errors, isEmpty);
      expect(file.rows.length, greaterThan(200));
      expect(
        file.rows.map((row) => row.kind).toSet(),
        TransactionKind.values.toSet(),
      );
    });

    test('keeps the local day of a row at 23:58', () {
      final late = _read().rows.firstWhere(
        (row) => row.minutes == 23 * 60 + 59,
      );

      expect(late.day.iso, '2025-12-31');
    });

    test('reads amounts as decimal text, even with an exponent', () {
      final rows = _read().rows;

      expect(
        rows.every(
          (row) => RegExp(r'^\d+(\.\d+)?$').hasMatch(row.accountAmount),
        ),
        isTrue,
      );
      expect(rows.any((row) => row.accountAmount.length > 7), isTrue);
    });

    test('joins the description to the note on a new line', () {
      final rows = _read([
        _row(note: 'Lãi', description: '6.0% / năm '),
        _row(description: 'Chỉ mô tả'),
        _row(note: 'Chỉ ghi chú'),
      ]).rows;

      expect(rows.map((row) => row.note), [
        'Lãi\n6.0% / năm',
        'Chỉ mô tả',
        'Chỉ ghi chú',
      ]);
    });

    test('lists a row that cannot be read with its row number', () {
      final file = _read([
        _row(date: 'không phải ngày'),
        _row(kind: 'Transfer-In'),
        _row(currency: 'đồng'),
        _row(),
      ]);

      expect(file.errors.map((error) => (error.row, error.problem)), [
        (2, ImportRowProblem.badDate),
        (3, ImportRowProblem.badKind),
        (4, ImportRowProblem.badCurrency),
      ]);
      expect(file.rows.single.row, 5);
    });

    test('rejects a file that is not a Money Manager export', () {
      final template = importTemplateFile(
        ExportLabels(
          column: (column) => column.name,
          transactionsTitle: 'T',
          accountsTitle: 'A',
          categoriesTitle: 'C',
          income: 'Thu',
          expense: 'Chi',
          transfer: 'Chuyển',
          incomeCategory: 'Thu',
          expenseCategory: 'Chi',
          accountType: (type) => type.name,
          privateFund: 'Tài khoản riêng',
          yes: 'Có',
          memberName: (uid) => uid,
        ),
        infoTitle: 'Info',
        versionLabel: 'Version',
      );

      expect(
        parseMoneyManager(template.bytes),
        const Err<ParsedMoneyManager, ImportFileProblem>(
          ImportFileProblem.wrongFormat,
        ),
      );
      expect(
        parseMoneyManager(Uint8List.fromList([1, 2, 3])),
        const Err<ParsedMoneyManager, ImportFileProblem>(
          ImportFileProblem.unreadable,
        ),
      );
    });
  });

  group('convertMoneyManager and planning', () {
    test('turns every row into a valid transaction', () {
      final conversion = _convert();
      final plan = planTemplateImport(conversion.parsed, _context(conversion));

      expect(conversion.parsed.errors, isEmpty);
      expect(plan.errors, isEmpty);
      expect(plan.rowCount, _read().rows.length);
      expect(
        _transactions(plan).every((t) => t.importBatchId == 'batch-1'),
        isTrue,
      );
      expect(
        _transactions(plan).every((t) => t.origin != TransactionOrigin.fee),
        isTrue,
      );
    });

    test('makes a transfer out one transfer to the named account', () {
      final conversion = _convert();
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final transfers = _transactions(plan).whereType<Transfer>();

      expect(
        transfers.length,
        _read().rows
            .where((row) => row.kind == TransactionKind.transfer)
            .length,
      );
      expect(
        plan.newAccounts.map((entry) => entry.name),
        containsAll([_cash, _usd, _shared]),
      );
    });

    test('makes Modified Bal. a balance adjustment in the hidden category', () {
      final conversion = _convert();
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final adjustments = _transactions(plan)
          .where((t) => t.origin == TransactionOrigin.adjustment)
          .toList();

      expect(adjustments.whereType<Income>(), isNotEmpty);
      expect(adjustments.whereType<Expense>(), isNotEmpty);
      final income = adjustments.whereType<Income>().first;
      expect(
        income.categoryId,
        adjustmentCategoryId('hid', CategoryKind.income),
      );
      final created = [
        for (final operation in plan.operations)
          for (final change in operation.changes)
            if (change is CategoryChange) change.after,
      ];
      expect(
        created.where((category) => category.hidden).map((c) => c.kind).toSet(),
        {CategoryKind.income, CategoryKind.expense},
      );
      expect(
        plan.newCategories.where((c) => c.name == 'Modified Bal.'),
        isEmpty,
      );
    });

    test('writes a USD account in USD at the rate F / J', () {
      final conversion = _convert();
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final account = conversion.accounts.firstWhere((a) => a.name == _usd);
      final created = [
        for (final operation in plan.operations)
          if (operation.primary case AccountChange(:final after))
            if (after.name == _usd) after,
      ].single;
      final income = _transactions(plan)
          .whereType<Income>()
          .firstWhere((t) => t.account == owned(created.id));

      expect(account.currency, 'USD');
      expect(created.initialBalance.currency, 'USD');
      expect(income.amount.currency, 'USD');
      expect(income.amount.minor, 10000);
      expect(income.fxToMain, '26300');
    });

    test('asks about an account counted in units and defaults to value', () {
      final conversion = _convert();
      final gold = conversion.accounts.firstWhere((a) => a.name == _gold);

      expect(gold.needsCurrencyChoice, isTrue);
      expect(gold.currency, 'VND');
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final created = [
        for (final operation in plan.operations)
          if (operation.primary case AccountChange(:final after))
            if (after.name == _gold) after,
      ].single;
      final income = _transactions(plan)
          .whereType<Income>()
          .firstWhere((t) => t.account == owned(created.id));
      expect(income.amount.minor, 17200000);
    });

    test('flags a transfer between two currencies to check', () {
      final file = _read([
        _row(
          account: 'USD',
          category: 'Gửi',
          kind: 'Income',
          main: 2630000,
          amount: '100.0',
          currency: 'USD',
        ),
        _row(
          account: 'USD',
          category: 'Bank',
          kind: 'Transfer-Out',
          main: 1300000,
          amount: '50.0',
          currency: 'USD',
        ),
      ]);
      final conversion = convertMoneyManager(file, mainCurrency: 'VND');
      final plan = planTemplateImport(conversion.parsed, _context(conversion));

      expect(conversion.checkRows, {3});
      expect(plan.errors, isEmpty);
      final transfer = _transactions(plan).whereType<Transfer>().single;
      expect(transfer.amount, usd(5000));
      expect(transfer.toAmount, vnd(1300000));
      expect(transfer.fxToMain, '26000');
    });

    test('fails a row in a third currency than its account', () {
      final file = _read([
        _row(account: 'A', amount: '100.0', currency: 'USD', main: 2630000),
        _row(account: 'A', amount: '10.0', currency: 'EUR', main: 300000),
      ]);
      final conversion = convertMoneyManager(file, mainCurrency: 'VND');

      expect(
        conversion.parsed.errors.single.problem,
        ImportRowProblem.currencyMismatch,
      );
    });

    test('lets the same rows import again without duplicates', () {
      final conversion = _convert();
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final again = planTemplateImport(
        _convert().parsed,
        _context(
          conversion,
          snapshot: LedgerSnapshot(transactions: _transactions(plan)),
        ),
      );

      expect(again.rowCount, 0);
      expect(again.duplicateCount, plan.rowCount);
    });

    test('gives identical rows their own IDs, the same in every run', () {
      final conversion = _convert();
      final first = _transactions(
        planTemplateImport(conversion.parsed, _context(conversion)),
      );
      final second = _transactions(
        planTemplateImport(_convert().parsed, _context(_convert())),
      );

      expect(first.map((t) => t.id).toSet().length, first.length);
      expect(first.map((t) => t.id).toList(), second.map((t) => t.id).toList());
    });

    test('does not change an ID when the owner changes an account choice', () {
      final plain = _convert();
      final chosen = _convert(
        choices: {
          importAccountKey(_cash): const MoneyManagerChoice(
            type: AccountType.bank,
            seenBalance: '1.000.000',
          ),
        },
      );

      expect(
        _transactions(planTemplateImport(plain.parsed, _context(plain)))
            .map((t) => t.id),
        _transactions(planTemplateImport(chosen.parsed, _context(chosen)))
            .map((t) => t.id),
      );
    });

    test('sets the opening balance to the balance seen minus the sum', () {
      final plain = _convert();
      final calculated = plain.accounts
          .firstWhere((account) => account.name == _cash)
          .calculatedMinor;
      final conversion = _convert(
        choices: {
          importAccountKey(_cash): const MoneyManagerChoice(
            type: AccountType.eWallet,
            includeInTotal: false,
            seenBalance: '2500000',
          ),
        },
      );
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final cash = [
        for (final operation in plan.operations)
          if (operation.primary case AccountChange(:final after))
            if (after.name == _cash) after,
      ].single;

      expect(cash.initialBalance.minor, 2500000 - calculated);
      expect(cash.type, AccountType.eWallet);
      expect(cash.includeInTotal, isFalse);
      final snapshot = LedgerSnapshot(
        accounts: [
          for (final operation in plan.operations)
            if (operation.primary case AccountChange(:final after)) after,
        ],
        categories: [
          for (final operation in plan.operations)
            if (operation.primary case CategoryChange(:final after)) after,
        ],
        transactions: _transactions(plan),
      );
      expect(accountBalances(snapshot)[cash.id]?.minor, 2500000);
    });

    test('restores a deleted adjustment category once', () {
      final conversion = _convert();
      final deleted = [
        for (final kind in CategoryKind.values)
          category(
            adjustmentCategoryId('hid', kind),
            name: 'Điều chỉnh số dư',
            kind: kind,
            deletedAt: DateTime.utc(2026),
          ),
      ];
      final plan = planTemplateImport(
        conversion.parsed,
        _context(conversion, snapshot: LedgerSnapshot(categories: deleted)),
      );
      final changes = [
        for (final operation in plan.operations)
          if (operation.primary case CategoryChange(:final op, :final after))
            (op, after.id),
      ];

      expect(
        changes.where((change) => change.$1 == WriteOp.restore),
        hasLength(2),
      );
      expect(
        changes.where(
          (change) =>
              change.$1 == WriteOp.create &&
              deleted.any((category) => category.id == change.$2),
        ),
        isEmpty,
      );
    });

    test('flags a balance that cannot be read and keeps the opening at 0', () {
      final conversion = _convert(
        choices: {
          importAccountKey(_cash): const MoneyManagerChoice(
            seenBalance: 'abc',
            groupId: 'group-1',
          ),
        },
      );
      final cash = conversion.accounts.firstWhere((a) => a.name == _cash);

      expect(cash.seenBalanceInvalid, isTrue);
      expect(conversion.setups[cash.key]?.openingMinor, 0);
      expect(conversion.setups[cash.key]?.groupId, 'group-1');
    });

    test('puts new accounts in the default group of their type, made once '
        'before them; the owner can choose another or none', () {
      final conversion = _convert(
        choices: {
          importAccountKey(_cash): const MoneyManagerChoice(
            groupId: noImportGroup,
          ),
        },
      );
      final plan = planTemplateImport(
        conversion.parsed,
        _context(
          conversion,
          groupNames: {for (final type in AccountType.values) type: type.name},
        ),
      );
      final groups = [
        for (final operation in plan.operations)
          if (operation.primary case AccountGroupChange(:final after)) after,
      ];
      final accounts = [
        for (final operation in plan.operations)
          if (operation.primary case AccountChange(:final after)) after,
      ];
      expect(accounts.length, greaterThan(2));
      expect(groups, hasLength(1));
      expect(groups.single.defaultForType, AccountType.cash);
      for (final account in accounts) {
        expect(
          account.groupId,
          account.name == _cash ? isNull : groups.single.id,
        );
      }

      // The household has the group by now: it is used.
      final again = planTemplateImport(
        conversion.parsed,
        _context(
          conversion,
          snapshot: LedgerSnapshot(accountGroups: [groups.single]),
          groupNames: {for (final type in AccountType.values) type: type.name},
        ),
      );
      expect(
        again.operations.where((op) => op.primary is AccountGroupChange),
        isEmpty,
      );
    });

    test('leaves the opening balance at 0 when none is given', () {
      final conversion = _convert();
      final plan = planTemplateImport(conversion.parsed, _context(conversion));

      expect([
        for (final operation in plan.operations)
          if (operation.primary case AccountChange(:final after))
            after.initialBalance.minor,
      ], everyElement(0));
    });

    test('uses the currency of an existing account', () {
      final conversion = convertMoneyManager(
        _read(),
        mainCurrency: 'VND',
        forcedCurrency: (key) => key == importAccountKey(_usd) ? 'VND' : null,
      );
      final account = conversion.accounts.firstWhere((a) => a.name == _usd);

      expect(account.currency, 'VND');
    });
  });
}
