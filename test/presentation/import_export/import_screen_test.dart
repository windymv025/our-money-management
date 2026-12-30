import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/import_export/money_manager_backup_reader.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/import_template.dart';
import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/domain/import_export/money_manager_backup_dump.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/import_export/export_labels.dart';
import 'package:our_money/presentation/import_export/import_screen.dart';
import 'package:our_money/presentation/reports/reports_screen.dart'
    show ReportsBody;

import '../../support/book_harness.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_import_file_picker.dart';
import '../../support/shell_harness.dart';

const String _importPath = '/household/settings/import';

Finder _key(String key) => find.byKey(ValueKey(key));

/// Picks the backup source: its segment may be scrolled out of the strip.
Future<void> _chooseBackupSource(WidgetTester tester, String label) async {
  final segment = find.descendant(
    of: _key('import-source-choice'),
    matching: find.text(label),
  );
  await tester.ensureVisible(segment);
  await tester.pumpAndSettle();
  await tester.tap(segment);
  await tester.pumpAndSettle();
}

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

/// How many transactions of an import (any origin) the server holds.
int _inBatches(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/transactions/') &&
        server.document(path)?['import_batch_id'] != null)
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
    await tester.scrollUntilVisible(
      _key('import-error-5'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text(vi.importErrorRow('5', importRowProblemText(vi, _badKind))),
      findsOneWidget,
    );
    await tester.ensureVisible(_key('import-run'));
    await tester.pumpAndSettle();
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

  testWidgets('leaving the screen during an import keeps its progress: back '
      'on it there is no second run, and no undo of the running one', (
    tester,
  ) async {
    final server = bookServer();
    final picker = FakeImportFilePicker()
      ..pick(_workbook([_row(day: 1), _row(day: 2)]));
    final router = await pumpShell(
      tester,
      location: _importPath,
      households: FakeHouseholdRepository.owner(testHousehold()),
      ledger: MemoryLedgerBackend(server),
      fileSharer: FakeFileSharer(),
      overrides: [importFilePickerProvider.overrideWithValue(picker)],
    );
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(_key('import-run'));
    // The server answers only once it is reachable again.
    server.reachable = false;
    await tester.tap(_key('import-run'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_key('import-progress'), findsOneWidget);

    router.go('/home');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(_key('import-progress'), findsNothing);
    router.go(_importPath);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(vi.importProgress('0', '2')), findsOneWidget);
    expect(_key('import-pick'), findsNothing);
    expect(find.text(vi.importUndoAction), findsNothing);

    server.reachable = true;
    await tester.pumpAndSettle();
    expect(find.text(vi.importDone('2')), findsOneWidget);
    expect(_imported(server), 2);
  });

  testWidgets('undo: lists the import, asks with the count, deletes its rows '
      'and proposes what is left; the same file then comes back', (
    tester,
  ) async {
    final server = bookServer();
    final picker = await _open(tester, server: server);
    final file = _workbook([
      _row(day: 1),
      _row(day: 2, account: 'Tiết kiệm', category: 'Du lịch'),
      _row(day: 3, account: 'Tiết kiệm', category: 'Du lịch'),
    ]);
    picker.pick(file);
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(_key('import-run'));
    await tester.tap(_key('import-run'));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-finish'));
    await tester.pumpAndSettle();

    expect(find.text(vi.importHistoryHeading), findsOneWidget);
    final undo = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('import-undo-') &&
          widget is TextButton,
    );
    await tester.tap(undo);
    await tester.pumpAndSettle();
    expect(find.text(vi.importUndoConfirmBody('3')), findsOneWidget);
    await tester.tap(_key('import-undo-confirm'));
    await tester.pumpAndSettle();

    final rows = [
      for (final path in server.paths)
        if (path.startsWith('households/$testHouseholdId/transactions/') &&
            server.document(path)?['import_batch_id'] != null)
          server.document(path)!,
    ];
    expect(rows, hasLength(3));
    expect(rows.every((doc) => doc['deleted_at'] != null), isTrue);
    expect(_key('import-leftovers'), findsOneWidget);
    expect(find.text('Tiết kiệm'), findsOneWidget);
    await tester.tap(_key('import-leftovers-delete'));
    await tester.pumpAndSettle();
    expect(_key('import-leftovers'), findsNothing);
    expect(find.text(vi.importHistoryHeading), findsNothing);

    picker.pick(file);
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();
    expect(find.text(vi.importPreviewRows('3')), findsOneWidget);
    expect(find.text(vi.importPreviewDuplicates('0')), findsNothing);
    await tester.ensureVisible(_key('import-run'));
    await tester.tap(_key('import-run'));
    await tester.pumpAndSettle();

    expect(find.text(vi.importDone('3')), findsOneWidget);
    final back = [
      for (final path in server.paths)
        if (path.startsWith('households/$testHouseholdId/transactions/') &&
            server.document(path)?['import_batch_id'] != null)
          server.document(path)!,
    ];
    expect(back, hasLength(3));
    expect(back.every((doc) => doc['deleted_at'] == null), isTrue);
    expect(back.map((doc) => doc['import_batch_id']).toSet(), hasLength(1));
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

  testWidgets('Money Manager: sets up a new account, imports the file and '
      'the same file again adds nothing', (tester) async {
    final server = bookServer();
    final picker = await _open(tester, server: server);
    final bytes = File(
      'test/fixtures/money_manager/money_manager_export_sample.xlsx',
    ).readAsBytesSync();
    final rows = (parseMoneyManager(
      bytes,
    ) as Ok<ParsedMoneyManager, ImportFileProblem>).value.rows.length;
    picker.pick(bytes);

    await tester.tap(
      find.descendant(
        of: _key('import-source-choice'),
        matching: find.text(vi.importSourceMoneyManager),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();

    expect(find.text(vi.importPreviewRows('$rows')), findsOneWidget);
    final cash = importAccountKey('Tiền mặt (Cash)');
    await tester.ensureVisible(_key('import-setup-$cash'));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-total-$cash'));
    await tester.pumpAndSettle();
    // A fund can be chosen; a card or gold cannot.
    // In the middle: at the top the app bar would cover it.
    await Scrollable.ensureVisible(
      tester.element(_key('import-type-$cash')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(_key('import-type-$cash'));
    await tester.pumpAndSettle();
    expect(find.text(vi.accountTypeGold), findsNothing);
    // It is the last item of a menu that builds what it shows.
    await tester.scrollUntilVisible(
      find.text(vi.accountTypeChoiceFund),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.accountTypeChoiceFund).last);
    await tester.pumpAndSettle();
    // No submit and no focus change: tapping Nhập must still use it.
    await tester.enterText(_key('import-balance-$cash'), '5000000');
    await tester.pump();
    expect(_inBatches(server), 0, reason: 'nothing is written before Nhập');

    await tester.ensureVisible(_key('import-run'));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-run'));
    await tester.pumpAndSettle();

    expect(find.text(vi.importDone('$rows')), findsOneWidget);
    expect(_inBatches(server), greaterThanOrEqualTo(rows));
    final accounts = [
      for (final path in server.paths)
        if (path.startsWith('households/$testHouseholdId/accounts/'))
          server.document(path)!,
    ].where((doc) => doc['name'] == 'Tiền mặt (Cash)').single;
    expect(accounts['include_in_total'], isFalse);
    final group = server.document(
      'households/$testHouseholdId/account_groups/${accounts['group_id']}',
    )!;
    expect(accounts['type'], 'fund');
    expect(group['name'], vi.accountGroupDefaultFund);
    expect(group['default_for_type'], 'fund');
    final calculated = convertMoneyManager(
      (parseMoneyManager(
        bytes,
      ) as Ok<ParsedMoneyManager, ImportFileProblem>).value,
      mainCurrency: 'VND',
    ).accounts.firstWhere((account) => account.name == 'Tiền mặt (Cash)');
    expect(accounts['initial_balance'], 5000000 - calculated.calculatedMinor);

    // Story 9.3: the list of what Money Manager could not export.
    expect(_key('import-redo'), findsOneWidget);
    for (final item in ['cardSettings', 'recurring', 'templates']) {
      expect(_key('import-redo-$item'), findsOneWidget);
    }
    expect(_key('import-redo-open-recurring'), findsOneWidget);
    expect(_key('import-redo-open-budgets'), findsOneWidget);
    expect(_key('import-redo-open-dayNotes'), findsOneWidget);
    final cardTile = find.descendant(
      of: _key('import-redo-cardSettings'),
      matching: find.byType(Checkbox),
    );
    await tester.ensureVisible(find.text(vi.importRedoCardSettings));
    await tester.pumpAndSettle();
    // Below the top bar, which the first scroll leaves it under.
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(cardTile).value, isFalse);
    await tester.tap(find.text(vi.importRedoCardSettings));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(cardTile).value, isTrue);

    await tester.ensureVisible(_key('import-finish'));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-finish'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, 2000),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: _key('import-source-choice'),
        matching: find.text(vi.importSourceMoneyManager),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();

    expect(find.text(vi.importPreviewDuplicates('$rows')), findsOneWidget);
    expect(find.text(vi.importPreviewRows('0')), findsOneWidget);
  });

  testWidgets('Money Manager: the budgets item of the to-do list opens the '
      'budget tab of the reports (Story 10.1)', (tester) async {
    final picker = await _open(tester, server: bookServer());
    picker.pick(
      File('test/fixtures/money_manager/money_manager_export_sample.xlsx')
          .readAsBytesSync(),
    );
    await tester.tap(
      find.descendant(
        of: _key('import-source-choice'),
        matching: find.text(vi.importSourceMoneyManager),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(_key('import-run'));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-run'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(_key('import-redo-open-budgets'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 200));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-redo-open-budgets'));
    await tester.pumpAndSettle();

    expect(_key('budget-tab'), findsOneWidget);
    expect(find.byType(ReportsBody), findsOneWidget);
  });

  testWidgets('Money Manager: the day notes item of the to-do list opens the '
      'book on its Notes view (Story 11.3)', (tester) async {
    final picker = await _open(tester, server: bookServer());
    picker.pick(
      File('test/fixtures/money_manager/money_manager_export_sample.xlsx')
          .readAsBytesSync(),
    );
    await tester.tap(
      find.descendant(
        of: _key('import-source-choice'),
        matching: find.text(vi.importSourceMoneyManager),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(_key('import-run'));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-run'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(_key('import-redo-open-dayNotes'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 200));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-redo-open-dayNotes'));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(BookBody)),
    );
    expect(container.read(bookSelectionProvider).mode, BookViewMode.notes);
    expect(_key('book-notes'), findsOneWidget);
    expect(_key('book-notes-empty'), findsOneWidget);
  });

  testWidgets('Money Manager: a file of another kind is refused with its '
      'name', (tester) async {
    final picker = await _open(tester, server: bookServer());
    picker.pick(_workbook([_row(day: 1)]));

    await tester.tap(
      find.descendant(
        of: _key('import-source-choice'),
        matching: find.text(vi.importSourceMoneyManager),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();

    expect(
      find.text(vi.importWrongFormat(vi.importSourceMoneyManager)),
      findsOneWidget,
    );
  });
  testWidgets('Money Manager backup: a file of another kind is refused with '
      'the way to make a backup', (tester) async {
    final picker = await _open(tester, server: bookServer());
    picker.pick(_workbook([_row(day: 1)]));

    await _chooseBackupSource(tester, vi.importSourceMoneyManagerBackup);
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();

    expect(
      find.text(vi.importWrongFormat(vi.importSourceMoneyManager)),
      findsOneWidget,
    );
    expect(find.text(vi.importBackupHowTo), findsOneWidget);
  });

  testWidgets('Money Manager backup: previews, imports and the same file '
      'again adds nothing', (tester) async {
    final server = bookServer();
    final picker = await _open(tester, server: server);
    final bytes = File(
      'test/fixtures/money_manager/money_manager_backup_sample.mmbak',
    ).readAsBytesSync();
    final dump =
        (await tester.runAsync(() => readMoneyManagerBackup(bytes)))!
            as Ok<MoneyManagerBackupDump, ImportFileProblem>;
    final rows = (parseMoneyManagerBackup(
      dump.value,
    ) as Ok<ParsedMoneyManager, ImportFileProblem>).value.rows.length;
    picker.pick(bytes, name: 'MM(12-10-26-004512).mmbak');

    Future<void> chooseAndPick() async {
      await _chooseBackupSource(tester, vi.importSourceMoneyManagerBackup);
      await tester.tap(_key('import-pick'));
      // The reading starts a frame later and SQLite runs outside fake time.
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pumpAndSettle();
    }

    await chooseAndPick();

    expect(find.text(vi.importPreviewRows('$rows')), findsOneWidget);
    expect(_key('import-preview-backup-deleted'), findsOneWidget);
    expect(_key('import-preview-backup-held-back'), findsOneWidget);
    expect(_key('import-preview-backup-edited'), findsOneWidget);
    expect(_inBatches(server), 0, reason: 'nothing is written before Nhập');

    await tester.ensureVisible(_key('import-run'));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-run'));
    await tester.pumpAndSettle();

    expect(find.text(vi.importDone('$rows')), findsOneWidget);
    expect(_inBatches(server), greaterThanOrEqualTo(rows));

    await tester.ensureVisible(_key('import-finish'));
    await tester.pumpAndSettle();
    await tester.tap(_key('import-finish'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(CustomScrollView).last,
      const Offset(0, 2000),
    );
    await tester.pumpAndSettle();
    await chooseAndPick();

    expect(find.text(vi.importPreviewDuplicates('$rows')), findsOneWidget);
    expect(find.text(vi.importPreviewRows('0')), findsOneWidget);
  });

  testWidgets('Money Manager: a file with another main currency is refused', (
    tester,
  ) async {
    final picker = await _open(tester, server: bookServer());
    picker.pick(
      encodeXlsx([
        ExportTable(
          key: 'mm',
          title: 'Money Manager',
          headers: const [
            'Date',
            'Account',
            'Category',
            'Subcategory',
            'Note',
            'USD',
            'Income/Expense',
            'Tag',
            'Description',
            'Amount',
            'Currency',
            'Account',
          ],
          rows: const [
            [
              ExportText('2026-12-01 08:30'),
              ExportText('Cash'),
              ExportText('Food'),
              ExportText(''),
              ExportText(''),
              ExportNumber(10, 0),
              ExportText('Expense'),
              ExportText(''),
              ExportText(''),
              ExportText('10.0'),
              ExportText('USD'),
              ExportNumber(10, 0),
            ],
          ],
        ),
      ]),
    );

    await tester.tap(
      find.descendant(
        of: _key('import-source-choice'),
        matching: find.text(vi.importSourceMoneyManager),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_key('import-pick'));
    await tester.pumpAndSettle();

    expect(_key('import-rejected'), findsOneWidget);
    expect(find.text(vi.importOtherMainCurrency), findsOneWidget);
  });
}

const ImportRowProblem _badKind = ImportRowProblem.badKind;

ExportLabels _viLabels(AppLocalizations l10n) => exportLabelsOf(l10n, null);
