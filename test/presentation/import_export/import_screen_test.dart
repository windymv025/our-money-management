import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/import_template.dart';
import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/import_export/export_labels.dart';
import 'package:our_money/presentation/import_export/import_screen.dart';

import '../../support/book_harness.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_import_file_picker.dart';
import '../../support/shell_harness.dart';

const String _importPath = '/household/settings/import';

Finder _key(String key) => find.byKey(ValueKey(key));

/// The headers of the template in Vietnamese, as the app writes them.
late List<String> _headers;

Uint8List _workbook(List<List<ExportCell>> rows, {List<String>? headers}) =>
    encodeXlsx([
      ExportTable(
        key: 'transactions',
        title: 'Giao dịch',
        headers: headers ?? _headers,
        rows: rows,
      ),
    ]);

/// One row of the template: date, time, kind, amount, currency, account,
/// to-account, rate, to-amount, fee, category, subcategory, note, tags.
List<ExportCell> _row({
  required int day,
  String kind = 'Chi',
  int amount = 45000,
  String account = 'Ví',
  String category = 'Ăn uống',
  String note = '',
}) => [
  ExportDate(CalendarDay(2026, 11, day)),
  const ExportText('08:30'),
  ExportText(kind),
  ExportNumber(amount, 0),
  const ExportEmpty(),
  ExportText(account),
  const ExportEmpty(),
  const ExportEmpty(),
  const ExportEmpty(),
  const ExportEmpty(),
  ExportText(category),
  const ExportEmpty(),
  ExportText(note),
  const ExportEmpty(),
];

Future<FakeImportFilePicker> _open(
  WidgetTester tester, {
  required MemoryLedgerServer server,
  HouseholdRole role = HouseholdRole.owner,
  FakeFileSharer? sharer,
  FakeImportFilePicker? picker,
  FakeConnectivityService? connectivity,
}) async {
  final chosen = picker ?? FakeImportFilePicker();
  await pumpShell(
    tester,
    location: _importPath,
    households: FakeHouseholdRepository.owner(testHousehold(role: role)),
    ledger: MemoryLedgerBackend(server),
    fileSharer: sharer ?? FakeFileSharer(),
    connectivity: connectivity,
    overrides: [importFilePickerProvider.overrideWithValue(chosen)],
  );
  return chosen;
}

int _imported(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/transactions/') &&
        server.document(path)?['origin'] == 'import')
      path,
].length;

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    _headers = [
      for (final header in readXlsx(
        importTemplateFile(
          _viLabels(vi),
          infoTitle: vi.importTemplateInfoSheet,
          versionLabel: vi.importTemplateVersionLabel,
        ).bytes,
      ).first.rows.first)
        header.value,
    ];
  });

  testWidgets('the owner downloads the template: a workbook with the export '
      'columns and its version', (tester) async {
    final sharer = FakeFileSharer();
    await _open(tester, server: bookServer(), sharer: sharer);

    expect(find.byType(ImportScreen), findsOneWidget);
    expect(find.text(vi.importTitle), findsWidgets);
    expect(_key('import-source'), findsOneWidget);
    await tester.tap(_key('import-download-template'));
    await tester.pumpAndSettle();

    final file = sharer.lastFiles.single;
    expect(file.name, importTemplateFileName);
    final sheets = readXlsx(file.bytes);
    expect(sheets.first.rows.first.map((cell) => cell.value), _headers);
    expect(_headers, hasLength(14));
    expect(sheets.last.rows.single.last.value, '$importTemplateVersion');
  });

  testWidgets('a member who is not the owner cannot import', (tester) async {
    await _open(tester, server: bookServer(), role: HouseholdRole.editor);

    expect(_key('import-owner-only'), findsOneWidget);
    expect(_key('import-pick'), findsNothing);
  });

  testWidgets('preview first, nothing written; then import, and the same file '
      'again adds nothing', (tester) async {
    final server = bookServer();
    final picker = await _open(tester, server: server);
    picker.pick(
      _workbook([
        _row(day: 1, note: 'phở'),
        _row(day: 2, amount: 90000, account: 'Tiết kiệm'),
        _row(day: 3, category: 'Du lịch'),
        _row(day: 4, kind: 'Vay'),
      ]),
    );

    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();

    expect(find.text(vi.importPreviewRows('3')), findsOneWidget);
    expect(find.text(vi.importPreviewErrors('1')), findsOneWidget);
    expect(
      find.text(vi.importErrorRow('5', importRowProblemText(vi, _badKind))),
      findsOneWidget,
    );
    expect(find.text(vi.importNewAccountsHeading), findsOneWidget);
    expect(find.text(vi.importNewCategoriesHeading), findsOneWidget);
    expect(_imported(server), 0, reason: 'nothing is written before Nhập');

    await tester.tap(_key('import-run'));
    await tester.pumpAndSettle();

    expect(find.text(vi.importDone('3')), findsOneWidget);
    expect(_imported(server), 3);
    final stored = [
      for (final path in server.paths)
        if (path.startsWith('households/$testHouseholdId/transactions/') &&
            server.document(path)?['origin'] == 'import')
          server.document(path)!,
    ];
    expect(stored.map((doc) => doc['import_batch_id']).toSet(), hasLength(1));
    expect(stored.every((doc) => doc['import_batch_id'] != null), isTrue);

    await tester.tap(_key('import-finish'));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();

    expect(find.text(vi.importPreviewDuplicates('3')), findsOneWidget);
    expect(find.text(vi.importPreviewRows('0')), findsOneWidget);
    expect(tester.widget<FilledButton>(_key('import-run')).onPressed, isNull);
    expect(_imported(server), 3);
  });

  testWidgets('mapping a new name to an existing account uses it and '
      'creates none', (tester) async {
    final server = bookServer();
    final picker = await _open(tester, server: server);
    picker.pick(_workbook([_row(day: 1, account: 'Tiền mặt')]));
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();
    expect(find.text(vi.importNewAccountsHeading), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: _key('import-map-account-${importAccountKey('Tiền mặt')}'),
        matching: find.byType(DropdownButton<String?>),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ví').last);
    await tester.pumpAndSettle();

    expect(find.text(vi.importNewAccountsHeading), findsNothing);
    await tester.tap(_key('import-run'));
    await tester.pumpAndSettle();

    expect(find.text(vi.importDone('1')), findsOneWidget);
    final accounts = [
      for (final path in server.paths)
        if (path.startsWith('households/$testHouseholdId/accounts/')) path,
    ];
    expect(accounts, hasLength(bookAccounts.length));
    final stored = [
      for (final path in server.paths)
        if (path.startsWith('households/$testHouseholdId/transactions/') &&
            server.document(path)?['origin'] == 'import')
          server.document(path)!,
    ];
    expect(stored.single['account_id'], bookWalletId);
  });

  testWidgets('a file that is not the template says so and offers the '
      'template again', (tester) async {
    final picker = await _open(tester, server: bookServer());
    picker.pick(_workbook(const [], headers: const ['A', 'B']));

    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();

    expect(
      find.text(vi.importWrongFormat(vi.importSourceTemplate)),
      findsOneWidget,
    );
    expect(_key('import-download-template'), findsOneWidget);
    expect(_key('import-pick'), findsOneWidget);
  });

  testWidgets('a cancelled pick changes nothing', (tester) async {
    final picker = await _open(tester, server: bookServer());

    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();

    expect(picker.opened, 1);
    expect(_key('import-pick'), findsOneWidget);
    expect(_key('import-reading'), findsNothing);
  });

  testWidgets('offline: Nhập is off with its reason', (tester) async {
    final picker = await _open(
      tester,
      server: bookServer(),
      connectivity: FakeConnectivityService.offline(),
    );
    picker.pick(_workbook([_row(day: 1)]));

    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();

    expect(tester.widget<FilledButton>(_key('import-run')).onPressed, isNull);
    expect(find.text(vi.importOfflineReason), findsOneWidget);
  });
}

const ImportRowProblem _badKind = ImportRowProblem.badKind;

ExportLabels _viLabels(AppLocalizations l10n) => exportLabelsOf(l10n, null);
