import 'dart:async';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/import_export/csv_encoder.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/import_export/export_sheet.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:xml/xml.dart';

import '../../support/book_harness.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_household_repository.dart' show testNow;

const String _main =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';

/// The sheet names of the workbook [file], in order.
List<String> _sheetNames(ExportFile file) {
  final archive = ZipDecoder().decodeBytes(file.bytes);
  final workbook = XmlDocument.parse(
    utf8.decode(archive.findFile('xl/workbook.xml')!.content),
  );
  return [
    for (final sheet in workbook.findAllElements('sheet', namespaceUri: _main))
      sheet.getAttribute('name')!,
  ];
}

/// [finder] inside the export sheet.
Finder _inSheet(Finder finder) =>
    find.descendant(of: find.byType(ExportSheet), matching: finder);

/// The lines of the CSV [file], without the byte order mark.
List<String> _csvLines(ExportFile file) =>
    utf8.decode(file.bytes.sublist(3)).split('\r\n')..removeLast();

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  /// The book as [role], then ⋮ › Xuất.
  Future<FakeFileSharer> openFromBook(
    WidgetTester tester, {
    HouseholdRole role = HouseholdRole.owner,
    Locale locale = fallbackLocale,
    FakeFileSharer? sharer,
  }) async {
    final files = sharer ?? FakeFileSharer();
    await pumpBook(tester, role: role, locale: locale, fileSharer: files);
    await tester.tap(find.byKey(const ValueKey('book-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('book-export')));
    await tester.pumpAndSettle();
    expect(find.byType(ExportSheet), findsOneWidget);
    return files;
  }

  bool selected(WidgetTester tester, String key) =>
      tester.widget<SettingsChoiceRow>(find.byKey(ValueKey(key))).selected;

  Future<void> tapInSheet(WidgetTester tester, String key) async {
    final target = find.byKey(ValueKey(key));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('opens on Excel and the period of the book, with one main '
      'button that says what it does', (tester) async {
    await openFromBook(tester);

    expect(find.text(vi.exportTitle), findsOneWidget);
    expect(find.text(vi.exportFormatHeading), findsOneWidget);
    expect(find.text(vi.exportRangeHeading), findsOneWidget);
    expect(selected(tester, 'export-format-xlsx'), isTrue);
    expect(selected(tester, 'export-format-csv'), isFalse);
    expect(selected(tester, 'export-range-viewed'), isTrue);
    expect(_inSheet(find.text('01/11/2026 – 30/11/2026')), findsOneWidget);
    expect(find.text('Xuất Excel · 01/11 – 30/11/2026'), findsOneWidget);
    // The choice shows with a check, not colour alone.
    expect(_inSheet(find.byIcon(Icons.check)), findsNWidgets(2));
  });

  testWidgets('a viewer exports CSV of the period: three files of the '
      'period with a byte order mark, and the sheet closes', (tester) async {
    final sharer = await openFromBook(tester, role: HouseholdRole.viewer);

    await tapInSheet(tester, 'export-format-csv');
    expect(find.text('Xuất CSV · 01/11 – 30/11/2026'), findsOneWidget);
    await tapInSheet(tester, 'export-run');

    expect(find.byType(ExportSheet), findsNothing);
    final files = sharer.shares.single;
    expect(
      [for (final file in files) file.name],
      [
        'ourmoney-2026-11-01_2026-11-30-transactions.csv',
        'ourmoney-2026-11-01_2026-11-30-accounts.csv',
        'ourmoney-2026-11-01_2026-11-30-categories.csv',
      ],
    );
    expect({for (final file in files) file.mimeType}, {csvMimeType});
    final lines = _csvLines(files.first);
    expect(lines.first, startsWith('Ngày,Giờ,Loại,Số tiền,Tiền tệ'));
    expect(lines.first, endsWith('Điều chỉnh số dư,Người ghi,ID'));
    // The expense, the income and the transfer with its fee on its row.
    expect(lines, hasLength(4));
    expect(lines.where((line) => line.endsWith(',tx-ck-fee')), isEmpty);
    final transferLine = lines.singleWhere((line) => line.endsWith(',tx-ck'));
    expect(transferLine, contains('Chuyển khoản nội bộ,2000000,VND'));
    expect(transferLine, contains('Techcombank,MoMo,,,3300'));
    expect(
      lines.singleWhere((line) => line.endsWith(',tx-chi')),
      contains('Lan'),
    );
  });

  testWidgets('"Toàn bộ dữ liệu": the button and the file name say so', (
    tester,
  ) async {
    final sharer = await openFromBook(tester);

    await tapInSheet(tester, 'export-range-all');
    expect(selected(tester, 'export-range-all'), isTrue);
    expect(find.text('Xuất Excel · Toàn bộ dữ liệu'), findsOneWidget);
    await tapInSheet(tester, 'export-run');

    final file = sharer.shares.single.single;
    expect(file.name, 'ourmoney-all-2026-11-24.xlsx');
    expect(file.mimeType, xlsxMimeType);
    expect(_sheetNames(file), [
      'Giao dịch',
      'Tài khoản tiền',
      'Danh mục',
      'Thông tin',
    ]);
  });

  testWidgets('in English: the button, the sheet names and the columns are '
      'English', (tester) async {
    final sharer = await openFromBook(tester, locale: const Locale('en'));

    expect(find.text(en.exportTitle), findsOneWidget);
    expect(find.text('Export Excel · Nov 1 – Nov 30, 2026'), findsOneWidget);
    await tapInSheet(tester, 'export-run');

    final file = sharer.shares.single.single;
    expect(_sheetNames(file), [
      'Transactions',
      'Accounts',
      'Categories',
      'Info',
    ]);
    final archive = ZipDecoder().decodeBytes(file.bytes);
    final sheet = utf8.decode(
      archive.findFile('xl/worksheets/sheet1.xml')!.content,
    );
    expect(sheet, contains('>Date<'));
    expect(sheet, contains('>Recorded by<'));
  });

  testWidgets('"Tuỳ chọn" opens the date range picker; closing it keeps the '
      'choice, saving it picks the days', (tester) async {
    await openFromBook(tester);

    await tapInSheet(tester, 'export-range-custom');
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(selected(tester, 'export-range-viewed'), isTrue);
    expect(selected(tester, 'export-range-custom'), isFalse);

    await tapInSheet(tester, 'export-range-custom');
    final context = tester.element(find.byType(DateRangePickerDialog));
    await tester.tap(
      find.text(MaterialLocalizations.of(context).saveButtonLabel),
    );
    await tester.pumpAndSettle();
    expect(selected(tester, 'export-range-custom'), isTrue);
    // The days picked, under "Tuỳ chọn" as under "Kỳ đang xem".
    expect(_inSheet(find.text('01/11/2026 – 30/11/2026')), findsNWidgets(2));
    expect(find.text('Xuất Excel · 01/11 – 30/11/2026'), findsOneWidget);
  });

  testWidgets('while the file is made: "Đang tạo file…", a progress bar and '
      'the choices locked; then the sheet closes', (tester) async {
    final sharer = FakeFileSharer()..gate = Completer<void>();
    await openFromBook(tester, sharer: sharer);

    await tester.tap(find.byKey(const ValueKey('export-run')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const ValueKey('export-working')), findsOneWidget);
    expect(find.text(vi.exportWorking), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byKey(const ValueKey('export-run')), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('export-format-csv')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(selected(tester, 'export-format-xlsx'), isTrue);

    sharer.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(ExportSheet), findsNothing);
    expect(sharer.shares.single.single.name, endsWith('.xlsx'));
  });

  testWidgets('a failure: "Không tạo được file" and "Thử lại", which runs '
      'the same export again', (tester) async {
    final sharer = FakeFileSharer()..succeeds = false;
    await openFromBook(tester, sharer: sharer);
    await tapInSheet(tester, 'export-format-csv');

    await tapInSheet(tester, 'export-run');

    expect(find.byType(ExportSheet), findsOneWidget);
    expect(find.text(vi.exportFailed), findsOneWidget);
    expect(find.byKey(const ValueKey('export-run')), findsNothing);

    sharer.succeeds = true;
    await tapInSheet(tester, 'export-retry');

    expect(find.byType(ExportSheet), findsNothing);
    expect(sharer.shares, hasLength(2));
    expect(
      [for (final file in sharer.shares.last) file.name],
      [for (final file in sharer.shares.first) file.name],
    );
  });

  testWidgets('a sharer that throws fails the same way', (tester) async {
    final sharer = FakeFileSharer()..throws = true;
    await openFromBook(tester, sharer: sharer);

    await tapInSheet(tester, 'export-run');

    expect(find.text(vi.exportFailed), findsOneWidget);
    expect(find.byKey(const ValueKey('export-retry')), findsOneWidget);
  });

  testWidgets('changing a choice after a failure brings back the main '
      'button', (tester) async {
    final sharer = FakeFileSharer()..succeeds = false;
    await openFromBook(tester, sharer: sharer);
    await tapInSheet(tester, 'export-run');
    expect(find.text(vi.exportFailed), findsOneWidget);

    await tapInSheet(tester, 'export-range-all');

    expect(find.text(vi.exportFailed), findsNothing);
    expect(find.text('Xuất Excel · Toàn bộ dữ liệu'), findsOneWidget);
  });

  testWidgets('offline: the file is made from the ledger on the device as '
      'usual', (tester) async {
    final sharer = FakeFileSharer();
    await pumpBook(
      tester,
      fileSharer: sharer,
      overrides: [
        connectivityServiceProvider.overrideWithValue(
          FakeConnectivityService.offline(),
        ),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('book-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('book-export')));
    await tester.pumpAndSettle();

    await tapInSheet(tester, 'export-format-csv');
    await tapInSheet(tester, 'export-run');

    expect(find.byType(ExportSheet), findsNothing);
    final files = sharer.shares.single;
    expect(files, hasLength(3));
    // The expense, the income and the transfer with its fee on its row.
    expect(_csvLines(files.first), hasLength(4));
  });

  testWidgets('while the ledger is on its first load: "Không tạo được file" '
      'and nothing is shared, rather than empty tables', (tester) async {
    final ledger = TestLedger(bookLedger());
    final sharer = FakeFileSharer();
    await pumpBook(tester, ledger: ledger, fileSharer: sharer);
    await tester.tap(find.byKey(const ValueKey('book-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('book-export')));
    await tester.pumpAndSettle();

    ledger.emit(bookLedger(), loaded: false);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('export-run')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(sharer.shares, isEmpty);
    expect(find.text(vi.exportFailed), findsOneWidget);
    expect(find.byType(ExportSheet), findsOneWidget);
  });

  testWidgets('"Tuỳ chọn": the days typed in the picker are the ones of the '
      'button and of the file', (tester) async {
    final sharer = await openFromBook(tester);

    await tapInSheet(tester, 'export-range-custom');
    final picker = find.byType(DateRangePickerDialog);
    await tester.tap(
      find.descendant(of: picker, matching: find.byIcon(Icons.edit_outlined)),
    );
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: picker,
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, '05/11/2026');
    await tester.enterText(fields.last, '20/11/2026');
    final context = tester.element(picker);
    // In input mode the picker confirms with "OK".
    await tester.tap(
      find.text(MaterialLocalizations.of(context).okButtonLabel),
    );
    await tester.pumpAndSettle();

    expect(selected(tester, 'export-range-custom'), isTrue);
    expect(_inSheet(find.text('05/11/2026 – 20/11/2026')), findsOneWidget);
    expect(find.text('Xuất Excel · 05/11 – 20/11/2026'), findsOneWidget);
    await tapInSheet(tester, 'export-run');

    expect(
      sharer.shares.single.single.name,
      'ourmoney-2026-11-05_2026-11-20.xlsx',
    );
  });

  testWidgets('the "Thông tin" sheet: format version 1, the range and the '
      'moment of the export', (tester) async {
    final sharer = await openFromBook(tester);
    await tapInSheet(tester, 'export-run');
    await openFromBook(tester, sharer: sharer);
    await tapInSheet(tester, 'export-range-all');
    await tapInSheet(tester, 'export-run');

    String infoOf(ExportFile file) => utf8.decode(
      ZipDecoder()
          .decodeBytes(file.bytes)
          .findFile('xl/worksheets/sheet4.xml')!
          .content,
    );
    final local = testNow.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    final moment =
        '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
    final period = infoOf(sharer.shares.first.single);
    expect(period, contains('>${vi.exportInfoFormatVersion}<'));
    expect(period, contains('<v>1</v>'));
    expect(period, contains('>${vi.exportInfoRange}<'));
    expect(period, contains('>01/11/2026 – 30/11/2026<'));
    expect(period, contains('>${vi.exportInfoExportedAt}<'));
    expect(period, contains('>$moment<'));
    expect(
      infoOf(sharer.shares.last.single),
      contains('>${vi.exportRangeAll}<'),
    );
  });
}
