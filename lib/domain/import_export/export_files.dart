// The files of an export (Story 5.1): their technical names and types.

import 'package:our_money/domain/import_export/csv_encoder.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';

/// The format of an export.
enum ExportFormat {
  /// One Excel workbook (`.xlsx`).
  xlsx,

  /// One CSV file per table.
  csv,
}

/// The start of every export file name.
const String exportFilePrefix = 'ourmoney';

/// The name of an export file without its extension, ASCII:
/// `ourmoney-2026-11-05_2026-12-04` for [range], `ourmoney-all-<today>`
/// for everything (no [range]).
String exportFileName({required DayRange? range, required CalendarDay today}) =>
    range == null
    ? '$exportFilePrefix-all-${today.iso}'
    : '$exportFilePrefix-${range.first.iso}_${range.last.iso}';

/// The files of [tables] in [format]:
///
/// - [ExportFormat.xlsx]: one `<name>.xlsx`, a sheet per table, then the
///   [info] sheet when given;
/// - [ExportFormat.csv]: one `<name>-<table key>.csv` per table, in
///   order ([info] is not in it).
///
/// `<name>` is [exportFileName] of [range] and [today].
List<ExportFile> buildExportFiles(
  ExportFormat format,
  List<ExportTable> tables, {
  required DayRange? range,
  required CalendarDay today,
  ExportInfo? info,
}) {
  final name = exportFileName(range: range, today: today);
  return switch (format) {
    ExportFormat.xlsx => [
      ExportFile(
        name: '$name.xlsx',
        mimeType: xlsxMimeType,
        bytes: encodeXlsx(tables, info: info),
      ),
    ],
    ExportFormat.csv => [
      for (final table in tables)
        ExportFile(
          name: '$name-${table.key}.csv',
          mimeType: csvMimeType,
          bytes: encodeCsv(table),
        ),
    ],
  };
}

/// The file of the changes not on the server yet ("Xuất ra file"):
/// `ourmoney-unsynced-<today>.xlsx` with [table] as its only sheet.
ExportFile unsyncedExportFile(
  ExportTable table, {
  required CalendarDay today,
}) => ExportFile(
  name: '$exportFilePrefix-unsynced-${today.iso}.xlsx',
  mimeType: xlsxMimeType,
  bytes: encodeXlsx([table]),
);
