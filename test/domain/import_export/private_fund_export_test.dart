import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/export_files.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/domain/import_export/ledger_json.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/import_export/export_labels.dart';

import '../../support/fake_household_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/private_fund_household.dart';

// Story 6.4 (FR-31, D-3, CR-3): what each member's export holds of Lan's
// private fund. In Minh's files a transfer into or out of it is "Quỹ
// riêng" (never a name) and nothing else of it is there; Lan's files hold
// all of it.

const Map<String, String?> _memberNames = {
  'test-uid': 'Minh',
  'uid-lan': 'Lan',
};

/// The rows of [table] as text.
List<List<String>> _text(ExportTable table) => [
  for (final row in table.rows)
    [
      for (final cell in row)
        switch (cell) {
          ExportText(:final text) => text,
          ExportNumber() => cell.decimal,
          ExportDate(:final day) => day.iso,
          ExportEmpty() => '',
        },
    ],
];

/// The transaction row of [id] in [tables].
List<String> _row(List<ExportTable> tables, String id) => _text(
  tables.first,
).singleWhere((row) => row[transactionColumns.indexOf(ExportColumn.id)] == id);

String _cell(List<String> row, ExportColumn column) =>
    row[transactionColumns.indexOf(column)];

/// The text of every file of [snapshot] in [format]: CSV as it is, the
/// workbook's XML parts unzipped.
String _filesText(
  LedgerSnapshot snapshot,
  ExportFormat format,
  ExportLabels labels,
) {
  final files = buildExportFiles(
    format,
    ledgerExportTables(snapshot, labels: labels),
    range: null,
    today: fixedDay,
  );
  Iterable<String> partsOf(ExportFile file) => format == ExportFormat.xlsx
      ? [
          for (final part in ZipDecoder().decodeBytes(file.bytes).files)
            if (part.isFile) utf8.decode(part.content),
        ]
      : [utf8.decode(file.bytes)];
  return [for (final file in files) ...partsOf(file)].join('\n');
}

String _json(LedgerSnapshot snapshot) => encodeLedgerJson(
  snapshot,
  household: LedgerJsonHousehold.of(testHousehold()),
  memberNames: _memberNames,
  exportedAt: testNow,
);

List<Map<String, Object?>> _array(Map<String, Object?> document, String key) =>
    (document[key]! as List<Object?>).cast<Map<String, Object?>>();

Map<String, Object?> _byId(
  Map<String, Object?> document,
  String key,
  String id,
) => _array(document, key).singleWhere((item) => item['id'] == id);

void main() {
  late PrivateFundHousehold household;
  late AppLocalizations vi;
  late ExportLabels labels;

  setUpAll(() async {
    household = await PrivateFundHousehold.build();
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    labels = exportLabelsOf(vi, _memberNames);
  });

  /// Expects [text] to hold nothing of Lan's private fund but the label
  /// "Tài khoản riêng": no name, note or amount of it, no "Tài khoản riêng
  /// của", and no membership ID.
  void expectSealed(String text, {required String reason}) {
    for (final word in [
      ...privateTexts,
      for (final amount in privateAmounts) '$amount',
      vi.bookPrivateFundOf('Lan'),
      'Tài khoản riêng của',
      lanMembershipId,
      secretFundId,
    ]) {
      expect(text, isNot(contains(word)), reason: '$reason: $word');
    }
  }

  group("Minh's export", () {
    test(
      'Excel and CSV tables: both transfers have "Tài khoản riêng" on the side '
      'of the fund; the totals of Techcombank are all there',
      () {
        final tables = ledgerExportTables(
          household.minhSnapshot,
          labels: labels,
        );

        final into = _row(tables, household.transferInId);
        expect(_cell(into, ExportColumn.account), 'Techcombank');
        expect(_cell(into, ExportColumn.toAccount), vi.exportPrivateFund);
        expect(vi.exportPrivateFund, 'Tài khoản riêng');
        expect(_cell(into, ExportColumn.amount), '$transferIn');
        final out = _row(tables, household.transferOutId);
        expect(_cell(out, ExportColumn.account), vi.exportPrivateFund);
        expect(_cell(out, ExportColumn.toAccount), 'Techcombank');
        // The shared rows and the transfers, nothing else.
        expect(
          {for (final row in _text(tables.first)) _cell(row, ExportColumn.id)},
          {
            sharedIncomeId,
            sharedExpenseId,
            household.transferInId,
            household.transferOutId,
          },
        );
        // Only Techcombank in the accounts table.
        expect(_text(tables[1]).map((row) => row.first), ['Techcombank']);
      },
    );

    for (final format in [ExportFormat.csv, ExportFormat.xlsx]) {
      test(
        '${format.name}: "Tài khoản riêng" and nothing else of the fund',
        () {
          final text = _filesText(household.minhSnapshot, format, labels);

          expect(text, contains(vi.exportPrivateFund));
          expect(text, contains(sharedIncomeNote));
          expectSealed(text, reason: format.name);
        },
      );
    }

    test('JSON: the side of the fund is pf:1, no private account, no '
        'default receiving fund', () {
      final text = _json(household.minhSnapshot);
      final document = jsonDecode(text) as Map<String, Object?>;

      expect(
        _byId(
          document,
          'transactions',
          household.transferInId,
        )['to_account_id'],
        'pf:1',
      );
      expect(
        _byId(document, 'transactions', household.transferOutId)['account_id'],
        'pf:1',
      );
      expect(
        _array(document, 'accounts').where((item) => item['zone'] != 'shared'),
        isEmpty,
      );
      expect(document.containsKey('default_receiving_fund_id'), isTrue);
      expect(document['default_receiving_fund_id'], isNull);
      expect(_array(document, 'templates').map((item) => item['name']), [
        sharedTemplateName,
      ]);
      // The edit of Minh's transfer, never Lan's edit.
      expect(
        _array(document, 'history').map((item) => item['transaction_id']),
        everyElement(household.transferInId),
      );
      expectSealed(text, reason: 'json');
    });
  });

  group("Lan's export", () {
    test('Excel and CSV tables: her fund, its income and expense, and both '
        'transfers with the name of the fund', () {
      final tables = ledgerExportTables(household.lanSnapshot, labels: labels);

      final fund = _text(tables[1])
          .singleWhere((row) => row.first == secretFundName);
      expect(fund[1], vi.exportPrivateFund);
      expect(fund.last, secretFundId);
      final salary = _row(tables, household.privateIncomeId);
      expect(_cell(salary, ExportColumn.account), secretFundName);
      expect(_cell(salary, ExportColumn.note), privateIncomeNote);
      expect(_cell(salary, ExportColumn.amount), '$privateIncome');
      final spent = _row(tables, household.privateExpenseId);
      expect(_cell(spent, ExportColumn.note), privateExpenseNote);
      expect(_cell(spent, ExportColumn.amount), '$privateExpense');
      expect(
        _cell(_row(tables, household.transferInId), ExportColumn.toAccount),
        secretFundName,
      );
      expect(
        _cell(_row(tables, household.transferOutId), ExportColumn.account),
        secretFundName,
      );
    });

    for (final format in [ExportFormat.csv, ExportFormat.xlsx]) {
      test('${format.name}: the name, notes and amounts of her fund', () {
        final text = _filesText(household.lanSnapshot, format, labels);

        for (final word in [
          secretFundName,
          privateIncomeNote,
          privateExpenseNote,
          '$privateIncome',
          '$privateExpense',
        ]) {
          expect(text, contains(word), reason: word);
        }
        expect(text, isNot(contains('Tài khoản riêng của')));
        expect(text, isNot(contains(lanMembershipId)));
      });
    }

    test('JSON: her fund, its income, expense, template and edit history, '
        'and her default receiving fund', () {
      final text = _json(household.lanSnapshot);
      final document = jsonDecode(text) as Map<String, Object?>;

      final fund = _byId(document, 'accounts', secretFundId);
      expect(fund['name'], secretFundName);
      expect(fund['zone'], 'private');
      expect(document['default_receiving_fund_id'], secretFundId);
      expect(
        _byId(document, 'transactions', household.privateIncomeId)['note'],
        privateIncomeNote,
      );
      final spent = _byId(document, 'transactions', household.privateExpenseId);
      expect(spent['amount'], privateExpense);
      expect(spent['account_id'], secretFundId);
      expect(
        _byId(
          document,
          'transactions',
          household.transferInId,
        )['to_account_id'],
        secretFundId,
      );
      expect(
        _byId(document, 'transactions', household.transferOutId)['account_id'],
        secretFundId,
      );
      final template = _array(
        document,
        'templates',
      ).singleWhere((item) => item['name'] == privateTemplateName);
      expect(template['account_id'], secretFundId);
      final edit = _array(document, 'history').singleWhere(
        (item) => item['transaction_id'] == household.privateExpenseId,
      );
      expect((edit['before']! as Map)['amount'], privateExpenseBefore);
      expect((edit['after']! as Map)['amount'], privateExpense);
      expect(text, isNot(contains(lanMembershipId)));

      // It reads back with her default receiving fund.
      final read = decodeLedgerJson(text, membershipId: lanMembershipId);
      expect(
        (read as Ok<LedgerJson, Failure>).value.snapshot.privateZone,
        const PrivateZone(
          membershipId: lanMembershipId,
          defaultReceivingFundId: secretFundId,
        ),
      );
    });
  });
}
