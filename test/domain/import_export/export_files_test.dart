import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/import_export/csv_encoder.dart';
import 'package:our_money/domain/import_export/export_files.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/ledger_json.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';

final CalendarDay _today = CalendarDay(2026, 12, 4);
final DayRange _period = DayRange(CalendarDay(2026, 11, 5), _today);

List<ExportTable> _tables() => [
  for (final key in ['transactions', 'accounts', 'categories'])
    ExportTable(key: key, title: key, headers: const ['A'], rows: const []),
];

void main() {
  test('names a range by its days and everything by today', () {
    expect(
      exportFileName(range: _period, today: _today),
      'ourmoney-2026-11-05_2026-12-04',
    );
    expect(
      exportFileName(range: null, today: _today),
      'ourmoney-all-2026-12-04',
    );
  });

  test('Excel is one .xlsx file', () {
    final files = buildExportFiles(
      ExportFormat.xlsx,
      _tables(),
      range: _period,
      today: _today,
    );

    expect(files, hasLength(1));
    expect(files.single.name, 'ourmoney-2026-11-05_2026-12-04.xlsx');
    expect(files.single.mimeType, xlsxMimeType);
    // A zip file.
    expect(files.single.bytes.sublist(0, 2), [0x50, 0x4B]);
  });

  test('CSV is one file per table, in order', () {
    final files = buildExportFiles(
      ExportFormat.csv,
      _tables(),
      range: null,
      today: _today,
    );

    expect(
      [for (final file in files) file.name],
      [
        'ourmoney-all-2026-12-04-transactions.csv',
        'ourmoney-all-2026-12-04-accounts.csv',
        'ourmoney-all-2026-12-04-categories.csv',
      ],
    );
    expect({for (final file in files) file.mimeType}, {csvMimeType});
    expect(files.first.bytes.sublist(0, 3), utf8Bom);
  });

  test('the unsynced changes are one .xlsx file named by today', () {
    final file = unsyncedExportFile(_tables().first, today: _today);

    expect(file.name, 'ourmoney-unsynced-2026-12-04.xlsx');
    expect(file.mimeType, xlsxMimeType);
  });

  test('JSON is one ourmoney-all-<today>.json, UTF-8 with no byte order '
      'mark', () {
    final file = ledgerJsonFile('{"note": "Ăn sáng 🎉"}', today: _today);

    expect(file.name, 'ourmoney-all-2026-12-04.json');
    expect(file.mimeType, jsonMimeType);
    expect(jsonMimeType, 'application/json');
    expect(file.bytes.first, '{'.codeUnitAt(0));
    expect(utf8.decode(file.bytes), '{"note": "Ăn sáng 🎉"}');
  });

  test('JSON is not made of tables: buildExportFiles refuses it', () {
    expect(
      () => buildExportFiles(
        ExportFormat.json,
        _tables(),
        range: null,
        today: _today,
      ),
      throwsArgumentError,
    );
  });
}
