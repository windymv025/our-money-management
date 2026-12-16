import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/import_export/money_manager_backup_reader.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/money_manager_backup_dump.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/transaction.dart';

late MoneyManagerBackupDump _dump;

ParsedMoneyManager _read([MoneyManagerBackupDump? dump]) =>
    (parseMoneyManagerBackup(
      dump ?? _dump,
    ) as Ok<ParsedMoneyManager, ImportFileProblem>).value;

MoneyManagerConversion _convert(ParsedMoneyManager file) => convertMoneyManager(
  file,
  mainCurrency: 'VND',
  rates: const {'USD': '25000'},
);

ImportContext _context(
  MoneyManagerConversion conversion, {
  LedgerSnapshot? snapshot,
}) => ImportContext(
  householdId: 'hid',
  snapshot: snapshot ?? LedgerSnapshot(),
  mainCurrency: 'VND',
  batchId: 'batch-1',
  feeCategoryName: 'Phí',
  adjustmentCategoryName: 'Điều chỉnh số dư',
  accountSetups: conversion.setups,
  rates: const {'USD': '25000'},
  source: moneyManagerBackupSource,
);

List<Transaction> _transactions(ImportPlan plan) => [
  for (final operation in plan.operations)
    for (final change in operation.changes)
      if (change is TransactionChange) change.after,
];

LedgerSnapshot _snapshotOf(ImportPlan plan) => LedgerSnapshot(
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

/// The dump with [change] applied to a copy of the rows of [table].
MoneyManagerBackupDump _with(
  String table,
  List<Map<String, Object?>> Function(List<Map<String, Object?>> rows) change,
) => MoneyManagerBackupDump(
  userVersion: _dump.userVersion,
  columns: _dump.columns,
  rows: {
    ..._dump.rows,
    table: change([
      for (final row in _dump.rows[table]!) {...row},
    ]),
  },
);

void main() {
  setUpAll(() async {
    final bytes = File(
      'test/fixtures/money_manager/money_manager_backup_sample.mmbak',
    ).readAsBytesSync();
    _dump = ((await readMoneyManagerBackup(
      bytes,
    )) as Ok<MoneyManagerBackupDump, ImportFileProblem>).value;
  });

  group('parseMoneyManagerBackup', () {
    test('reads the sample: counts by kind, no errors', () {
      final file = _read();
      final kinds = <TransactionKind, int>{};
      for (final row in file.rows) {
        kinds[row.kind] = (kinds[row.kind] ?? 0) + 1;
      }

      expect(file.mainCurrency, 'VND');
      expect(file.source, moneyManagerBackupSource);
      expect(file.errors, isEmpty);
      expect(kinds[TransactionKind.income], 29);
      expect(kinds[TransactionKind.expense], 119);
      // 47 pairs, one of them in the gold unit the owner created.
      expect(kinds[TransactionKind.transfer], 46);
      expect(file.backup!.version, 19);
      expect(file.backup!.otherVersion, isFalse);
    });

    test('skips the deleted row and counts it', () {
      expect(_read().backup!.deletedRows, 1);
    });

    test('holds back what uses the unit the owner created', () {
      final backup = _read().backup!;

      // One gold expense and one transfer into the gold account.
      expect(backup.heldBackRows, 2);
      expect(backup.heldBackAccounts, 1);
    });

    test('makes the fee of a transfer, and drops a link with no fee', () {
      final withFee = _read().rows.where((row) => row.fee.isNotEmpty).toList();

      expect(withFee, hasLength(3));
      expect(
        withFee.every((row) => row.kind == TransactionKind.transfer),
        isTrue,
      );
      expect(withFee.every((row) => row.feeCategory.isNotEmpty), isTrue);
      // Fee rows are not expenses of their own: 123 expense rows, 3 fees,
      // 1 held back.
      expect(
        _read().rows.where((r) => r.kind == TransactionKind.expense),
        hasLength(119),
      );
    });

    test('turns Modified Bal. and DO_TYPE 7 into adjustments', () {
      final file = _read();
      final adjustments = file.rows.where((row) => row.isAdjustment).toList();

      expect(adjustments, hasLength(4));
      expect(
        adjustments.where((row) => row.kind == TransactionKind.expense),
        hasLength(1),
      );
      expect(adjustments.where((row) => row.flagged), hasLength(1));
    });

    test('keeps both amounts of a transfer between currencies', () {
      final across = _read().rows.where((row) => row.toAmount.isNotEmpty);

      expect(across, hasLength(2));
      expect(across.every((row) => row.flagged), isTrue);
    });

    test('lists the transfers between currencies and DO_TYPE 7 to check', () {
      final conversion = _convert(_read());

      expect(conversion.checkRows, hasLength(3));
      expect(_read().backup!.checkRows, 3);
    });

    test('reads amounts as decimal text, including the E form', () {
      final rows = _read().rows;

      expect(
        rows.every(
          (row) => RegExp(r'^\d+(\.\d+)?$').hasMatch(row.accountAmount),
        ),
        isTrue,
      );
      expect(rows.any((row) => row.accountAmount.length > 7), isTrue);
    });

    test('takes the day from WDATE and the instant from ZDATE', () {
      final local = [
        for (final row in _read().rows)
          (
            row,
            DateTime.fromMillisecondsSinceEpoch(
              row.instantMs!,
              isUtc: true,
            ).add(const Duration(hours: 7)),
          ),
      ];

      for (final (row, instant) in local) {
        expect(row.day.iso, instant.toIso8601String().substring(0, 10));
      }
      // 23:59:59.999 and 00:00:00.000 each stay on their own day.
      expect(
        local.any((e) => e.$2.hour == 23 && e.$2.millisecond == 999),
        isTrue,
      );
      expect(
        local.any(
          (e) => e.$2.hour == 0 && e.$2.minute == 0 && e.$2.second == 0,
        ),
        isTrue,
      );
    });

    test('adds the names of the live tag links only', () {
      final tagged = _read().rows.where((row) => row.tags.isNotEmpty);

      expect(tagged, hasLength(4));
      expect(_read().backup!.unusedTags, 0);
    });

    test('makes a deleted category that is still used hidden', () {
      final hidden = _read().rows.where(
        (row) => row.categoryHidden || row.subcategoryHidden,
      );

      expect(hidden, isNotEmpty);
    });

    test('suggests the account type from the group', () {
      final types = _read().backup!.suggestedTypes.values.toSet();

      expect(types, containsAll([AccountType.bank, AccountType.savings]));
    });

    test('a fee on another account, or a second fee, is an error row', () {
      MoneyManagerBackupDump broken(
        void Function(List<Map<String, Object?>>, Map<String, Object?>) edit,
      ) => _with('INOUTCOME', (rows) {
        final fee = rows.firstWhere(
          (row) =>
              row['DO_TYPE'] == '1' &&
              rows.any(
                (r) =>
                    r['DO_TYPE'] == '3' &&
                    '${r['txUidFee'] ?? ''}'.isNotEmpty &&
                    r['txUidFee'] == row['txUidFee'],
              ),
        );
        edit(rows, fee);
        return rows;
      });

      final otherAccount = _read(
        broken((rows, fee) => fee['assetUid'] = 'no-such-account'),
      );
      final twice = _read(
        broken(
          (rows, fee) => rows.add({...fee, 'uid': 'twin-fee', 'AID': 99999999}),
        ),
      );
      final badFee = _read(broken((rows, fee) => fee['IN_ZMONEY'] = 'abc'));

      expect(
        otherAccount.errors.map((e) => e.problem),
        contains(ImportRowProblem.invalid),
      );
      expect(
        twice.errors.map((e) => e.problem),
        contains(ImportRowProblem.invalid),
      );
      expect(
        badFee.errors.map((e) => e.problem),
        contains(ImportRowProblem.badFee),
      );
    });

    test('a ZDATE outside the range of a date is a bad date, not a crash', () {
      final far = _with('INOUTCOME', (rows) {
        rows.firstWhere((row) => row['DO_TYPE'] == '0')['ZDATE'] =
            9000000000000000;
        return rows;
      });
      final file = _read(far);

      expect(file.errors.single.problem, ImportRowProblem.badDate);
    });

    test('lists a row it cannot read, by AID', () {
      final broken = _with('INOUTCOME', (rows) {
        rows.firstWhere((row) => row['DO_TYPE'] == '0')['IN_ZMONEY'] = 'abc';
        return rows;
      });
      final file = _read(broken);

      expect(file.errors, hasLength(1));
      expect(file.errors.single.problem, ImportRowProblem.badAmount);
    });

    test('a transfer row without its pair is an error', () {
      final lonely = _with('INOUTCOME', (rows) {
        final out = rows.firstWhere(
          (row) => row['DO_TYPE'] == '3' && '${row['txUidFee'] ?? ''}'.isEmpty,
        );
        rows.removeWhere(
          (row) =>
              row['DO_TYPE'] == '4' && row['txUidTrans'] == out['txUidTrans'],
        );
        return rows;
      });
      final file = _read(lonely);

      expect(file.errors.map((error) => error.problem).toSet(), {
        ImportRowProblem.invalid,
      });
      expect(file.errors, hasLength(1));
    });

    test('rejects a dump without the tables or columns it needs', () {
      const noTable = MoneyManagerBackupDump(
        userVersion: 19,
        columns: {
          'android_metadata': ['locale'],
        },
        rows: {},
      );
      final noColumn = MoneyManagerBackupDump(
        userVersion: 19,
        columns: {
          ..._dump.columns,
          'INOUTCOME': [
            for (final name in _dump.columns['INOUTCOME']!)
              if (name != 'IN_ZMONEY') name,
          ],
        },
        rows: _dump.rows,
      );

      for (final dump in [noTable, noColumn]) {
        expect(
          parseMoneyManagerBackup(dump),
          const Err<ParsedMoneyManager, ImportFileProblem>(
            ImportFileProblem.wrongFormat,
          ),
        );
      }
    });

    test('reads another user_version with the needed columns', () {
      final other = MoneyManagerBackupDump(
        userVersion: 21,
        columns: _dump.columns,
        rows: _dump.rows,
      );
      final file = _read(other);

      expect(file.backup!.version, 21);
      expect(file.backup!.otherVersion, isTrue);
      expect(file.rows, hasLength(_read().rows.length));
    });

    test('a file that is not SQLite is unreadable before the domain', () async {
      final result = await readMoneyManagerBackup(
        Uint8List.fromList([0x50, 0x4b, 3, 4]),
      );

      expect(result, isA<Err<MoneyManagerBackupDump, ImportFileProblem>>());
    });
  });

  group('planning a backup', () {
    test('every row becomes a valid transaction with the batch id', () {
      final conversion = _convert(_read());
      final plan = planTemplateImport(conversion.parsed, _context(conversion));

      expect(conversion.parsed.errors, isEmpty);
      expect(plan.errors, isEmpty);
      expect(plan.rowCount, _read().rows.length);
      expect(
        _transactions(plan).every((t) => t.importBatchId == 'batch-1'),
        isTrue,
      );
    });

    test('a transfer between currencies keeps both amounts', () {
      final conversion = _convert(_read());
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final across = _transactions(plan)
          .whereType<Transfer>()
          .where((t) => t.toAmount != null)
          .toList();

      expect(across, hasLength(2));
      expect(
        across.map((t) => (t.amount.currency, t.toAmount!.currency)).toSet(),
        {('VND', 'USD'), ('USD', 'VND')},
      );
    });

    test('a fee is a fee_of record in the category of the fee row', () {
      final conversion = _convert(_read());
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final fees = _transactions(plan)
          .where((t) => t.origin == TransactionOrigin.fee)
          .toList();

      expect(fees, hasLength(3));
      expect(fees.every((fee) => fee is Expense && fee.feeOf != null), isTrue);
    });

    test('occurred_at is the ZDATE instant, not the minute of the day', () {
      final file = _read();
      final conversion = _convert(file);
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final instants = {
        for (final row in file.rows)
          DateTime.fromMillisecondsSinceEpoch(row.instantMs!, isUtc: true),
      };
      final planned = _transactions(plan)
          .where((t) => t.origin != TransactionOrigin.fee);

      expect(planned.every((t) => instants.contains(t.occurredAt)), isTrue);
      expect(
        planned.map((t) => t.occurredAt.millisecond).toSet(),
        contains(999),
      );
    });

    test('a fee keeps the category of the fee row', () {
      final file = _read();
      final withFee = file.rows.firstWhere((row) => row.fee.isNotEmpty);
      final conversion = _convert(file);
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final names = {
        for (final operation in plan.operations)
          if (operation.primary case CategoryChange(:final after))
            after.id: after.name,
      };
      final fees = _transactions(plan)
          .where((t) => t.origin == TransactionOrigin.fee)
          .whereType<Expense>();
      final expected = withFee.feeSubcategory.isEmpty
          ? withFee.feeCategory
          : withFee.feeSubcategory;

      expect(withFee.feeCategory, isNotEmpty);
      expect(fees.map((fee) => names[fee.categoryId]), contains(expected));
    });

    test('the balance seen gives an opening balance that counts the fees', () {
      final file = _read();
      final source = file.rows.firstWhere((row) => row.fee.isNotEmpty).account;
      final key = importAccountKey(source);
      final plain = _convert(file);
      final calculated = plain.accounts
          .firstWhere((account) => account.key == key)
          .calculatedMinor;
      final conversion = convertMoneyManager(
        file,
        mainCurrency: 'VND',
        rates: const {'USD': '25000'},
        choices: {key: const MoneyManagerChoice(seenBalance: '1000000')},
      );
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final snapshot = _snapshotOf(plan);
      final account = snapshot.accounts.firstWhere((a) => a.name == source);

      expect(account.initialBalance.minor, 1000000 - calculated);
      expect(accountBalances(snapshot)[account.id]?.minor, 1000000);
    });

    test('an account takes the type its group suggests', () {
      final conversion = _convert(_read());
      final types = {for (final setup in conversion.setups.values) setup.type};

      expect(
        conversion.accounts.map((account) => account.suggestedType).toSet(),
        types,
      );
      expect(types, containsAll([AccountType.bank, AccountType.savings]));
    });

    test('adjustments get origin adjustment', () {
      final conversion = _convert(_read());
      final plan = planTemplateImport(conversion.parsed, _context(conversion));

      expect(
        _transactions(plan)
            .where((t) => t.origin == TransactionOrigin.adjustment),
        hasLength(4),
      );
    });

    test('the hidden category is made hidden', () {
      final conversion = _convert(_read());
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final hidden = [
        for (final operation in plan.operations)
          if (operation.primary case CategoryChange(:final after))
            if (after.hidden && after.kind == CategoryKind.expense) after,
      ];

      expect(hidden, isNotEmpty);
    });

    test('two identical rows at the same instant are two transactions', () {
      final twin = _with('INOUTCOME', (rows) {
        final source = rows.firstWhere(
          (row) => row['DO_TYPE'] == '1' && '${row['txUidFee'] ?? ''}'.isEmpty,
        );
        rows.add({...source, 'uid': 'twin-uid', 'AID': 99999});
        return rows;
      });
      final conversion = _convert(_read(twin));
      final plan = planTemplateImport(conversion.parsed, _context(conversion));

      expect(plan.rowCount, _read().rows.length + 1);
      expect(
        _transactions(plan).map((t) => t.id).toSet(),
        hasLength(_transactions(plan).length),
      );
    });

    test('the balance of every account is the sum of its rows', () {
      final conversion = _convert(_read());
      final plan = planTemplateImport(conversion.parsed, _context(conversion));
      final snapshot = _snapshotOf(plan);
      final balances = accountBalances(snapshot);
      final iso = {
        for (final row in _dump.rows['CURRENCY']!)
          row['uid']! as String: row['ISO']! as String,
      };
      final assets = {
        for (final row in _dump.rows['ASSETS']!) row['uid']! as String: row,
      };
      final expected = <String, int>{};
      int minor(Object? text, String currency) => importMinorOf(
        readImportDecimal(XlsxCell(XlsxCellKind.text, text! as String))!,
        currency,
      )!;
      for (final row in _dump.rows['INOUTCOME']!) {
        if (row['IS_DEL'] == 1) continue;
        final asset = assets[row['assetUid']]!;
        final currency = iso[asset['currencyUid']]!;
        if (currency.isEmpty) continue;
        final amount = minor(row['IN_ZMONEY'], currency);
        final name = asset['NIC_NAME']! as String;
        final sign = switch (row['DO_TYPE']) {
          '0' || '4' || '7' => 1,
          _ => -1,
        };
        // A transfer with a gold side is held back whole.
        if (row['DO_TYPE'] == '3' || row['DO_TYPE'] == '4') {
          final other = assets[row['toAssetUid']]!;
          if (iso[other['currencyUid']]!.isEmpty) continue;
        }
        expected[name] = (expected[name] ?? 0) + sign * amount;
      }

      expect(expected, isNotEmpty);
      for (final account in snapshot.accounts) {
        expect(
          balances[account.id]?.minor,
          expected[account.name] ?? 0,
          reason: 'balance of an account',
        );
      }
    });

    test('importing twice gives the same IDs and no duplicates', () {
      final conversion = _convert(_read());
      final first = planTemplateImport(conversion.parsed, _context(conversion));
      final second = planTemplateImport(
        _convert(_read()).parsed,
        _context(conversion, snapshot: _snapshotOf(first)),
      );

      expect(second.rowCount, 0);
      expect(second.duplicateCount, first.rowCount);
      final again = planTemplateImport(
        _convert(_read()).parsed,
        _context(conversion),
      );
      expect(
        _transactions(again).map((t) => t.id).toList(),
        _transactions(first).map((t) => t.id).toList(),
      );
    });

    test('a newer backup of the same phone adds only the new rows', () {
      final conversion = _convert(_read());
      final first = planTemplateImport(conversion.parsed, _context(conversion));
      final newer = _with('INOUTCOME', (rows) {
        final source = rows.firstWhere(
          (row) => row['DO_TYPE'] == '0' && row['IS_DEL'] == 0,
        );
        rows.add({...source, 'uid': 'later-uid', 'AID': 100000});
        return rows;
      });
      final second = planTemplateImport(
        _convert(_read(newer)).parsed,
        _context(conversion, snapshot: _snapshotOf(first)),
      );

      expect(second.rowCount, 1);
      expect(second.duplicateCount, first.rowCount);
    });
  });
}
