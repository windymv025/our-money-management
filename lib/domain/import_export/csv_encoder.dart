// CSV of an export table (Story 5.1): UTF-8 with a byte order mark, so
// spreadsheet apps read Vietnamese right; commas; CRLF; quoting as in
// RFC 4180.

import 'dart:convert';
import 'dart:typed_data';

import 'package:our_money/domain/import_export/export_table.dart';

/// The MIME type of a CSV file.
const String csvMimeType = 'text/csv';

/// The UTF-8 byte order mark.
const List<int> utf8Bom = [0xEF, 0xBB, 0xBF];

/// The characters that make a spreadsheet read a text cell as a formula
/// when it starts with one.
const List<String> _formulaStarts = ['=', '+', '-', '@', '\t', '\r'];

/// [table] as CSV: the headers, then each row, every line ended by CRLF.
///
/// - A cell holding `,`, `"`, CR or LF is put in double quotes, its `"`
///   doubled.
/// - A text cell starting with `=`, `+`, `-`, `@`, a tab or CR gets a `'`
///   in front, so no spreadsheet runs it as a formula; numbers are never
///   changed.
/// - A day is `YYYY-MM-DD`; a number is plain decimal text (`-392000`,
///   `12.50`).
Uint8List encodeCsv(ExportTable table) {
  final out = StringBuffer();
  void writeLine(Iterable<String> fields) {
    out
      ..writeAll(fields.map(_quoted), ',')
      ..write('\r\n');
  }

  writeLine(table.headers.map(_guarded));
  for (final row in table.rows) {
    writeLine(row.map(csvField));
  }
  return Uint8List.fromList([...utf8Bom, ...utf8.encode(out.toString())]);
}

/// The text of [cell] in a CSV file, before quoting.
String csvField(ExportCell cell) => switch (cell) {
  ExportText(:final text) => _guarded(text),
  ExportNumber() => cell.decimal,
  ExportDate(:final day) => day.iso,
  ExportEmpty() => '',
};

String _guarded(String text) =>
    _formulaStarts.any(text.startsWith) ? "'$text" : text;

String _quoted(String field) {
  final needsQuotes =
      field.contains(',') ||
      field.contains('"') ||
      field.contains('\r') ||
      field.contains('\n');
  return needsQuotes ? '"${field.replaceAll('"', '""')}"' : field;
}
