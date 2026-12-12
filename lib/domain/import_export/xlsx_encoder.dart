// A minimal `.xlsx` writer (Story 5.1): SpreadsheetML parts zipped with
// `archive`, pure Dart. Text is always an inline string (never a formula),
// amounts are numbers, days are real dates.
//
// The XML parts are built from adjacent strings with no space between tags.
// ignore_for_file: missing_whitespace_between_adjacent_strings

import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:our_money/domain/import_export/export_table.dart';

/// The MIME type of an `.xlsx` file.
const String xlsxMimeType =
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// The longest sheet name a spreadsheet accepts.
const int maxSheetNameLength = 31;

/// The style of a header cell: bold.
const int xlsxHeaderStyle = 1;

/// The style of a whole number: `#,##0` (built-in format 3).
const int xlsxWholeNumberStyle = 2;

/// The style of a number with two decimals: `#,##0.00` (built-in format 4).
const int xlsxDecimalNumberStyle = 3;

/// The style of a day: the short date (built-in format 14).
const int xlsxDateStyle = 4;

/// Day 0 of the spreadsheet date serials.
final DateTime _serialEpoch = DateTime.utc(1899, 12, 30);

const String _mainNs =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const String _relNs =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const String _packageRelNs =
    'http://schemas.openxmlformats.org/package/2006/relationships';
const String _xmlHeader =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';

/// [tables] as one `.xlsx` workbook, one sheet per table in order, then a
/// sheet for [info] when given.
///
/// Row 1 of each table is its headers, in bold; on the [info] sheet the
/// names of the items are bold. Sheet names are cut to
/// [maxSheetNameLength] characters, without the characters a sheet name
/// cannot hold. A [ExportTable.hidden] table is a hidden sheet; its
/// [ExportTable.validations] become drop-down lists that point at the sheet
/// of another table (Story 15.6).
Uint8List encodeXlsx(List<ExportTable> tables, {ExportInfo? info}) {
  final names = _sheetNames([
    for (final table in tables) table.title,
    if (info != null) info.title,
  ]);
  final nameOfKey = <String, String>{};
  for (final (index, table) in tables.indexed) {
    nameOfKey.putIfAbsent(table.key, () => names[index]);
  }
  final sheets = <String>[
    for (final table in tables) _tableSheet(table, nameOfKey),
    if (info != null) _infoSheet(info),
  ];
  final hidden = [
    for (final table in tables) table.hidden,
    if (info != null) false,
  ];
  final archive = Archive()
    ..add(
      ArchiveFile.string('[Content_Types].xml', _contentTypes(sheets.length)),
    )
    ..add(ArchiveFile.string('_rels/.rels', _rootRels))
    ..add(ArchiveFile.string('xl/workbook.xml', _workbook(names, hidden)))
    ..add(
      ArchiveFile.string(
        'xl/_rels/workbook.xml.rels',
        _workbookRels(sheets.length),
      ),
    )
    ..add(ArchiveFile.string('xl/styles.xml', _styles));
  for (final (index, xml) in sheets.indexed) {
    archive.add(ArchiveFile.string('xl/worksheets/sheet${index + 1}.xml', xml));
  }
  return ZipEncoder().encodeBytes(archive);
}

/// The column name of the 0-based [index]: `A`, …, `Z`, `AA`, ….
String xlsxColumnName(int index) {
  var rest = index + 1;
  final letters = <int>[];
  while (rest > 0) {
    final letter = (rest - 1) % 26;
    letters.insert(0, 0x41 + letter);
    rest = (rest - 1) ~/ 26;
  }
  return String.fromCharCodes(letters);
}

/// [text] fit for XML text and attributes: `& < > " '` escaped, and the
/// characters XML 1.0 does not allow (control characters, lone surrogates,
/// U+FFFE and U+FFFF) left out.
String xmlText(String text) {
  final out = StringBuffer();
  for (final rune in text.runes) {
    switch (rune) {
      case 0x26:
        out.write('&amp;');
      case 0x3C:
        out.write('&lt;');
      case 0x3E:
        out.write('&gt;');
      case 0x22:
        out.write('&quot;');
      case 0x27:
        out.write('&apos;');
      case _ when _isXmlChar(rune):
        out.writeCharCode(rune);
      case _:
        break;
    }
  }
  return out.toString();
}

bool _isXmlChar(int rune) =>
    rune == 0x9 ||
    rune == 0xA ||
    rune == 0xD ||
    (rune >= 0x20 && rune <= 0xD7FF) ||
    (rune >= 0xE000 && rune <= 0xFFFD) ||
    (rune >= 0x10000 && rune <= 0x10FFFF);

/// The spreadsheet serial of a day: days since 1899-12-30.
int _serialOf(ExportDate cell) =>
    cell.day.utcMidnight.difference(_serialEpoch).inDays;

String _tableSheet(ExportTable table, Map<String, String> nameOfKey) {
  final rows = StringBuffer();
  _writeRow(rows, 1, [
    for (final header in table.headers) (ExportText(header), xlsxHeaderStyle),
  ]);
  for (final (index, row) in table.rows.indexed) {
    _writeRow(rows, index + 2, [for (final cell in row) (cell, null)]);
  }
  return _worksheet(rows, validations: _validations(table, nameOfKey));
}

/// The most rows a drop-down list covers.
const int _validationLastRow = 2000;

/// The `dataValidations` element of [table]: one list for each validation
/// whose list table is there and has choices; empty when there is none.
String _validations(ExportTable table, Map<String, String> nameOfKey) {
  final out = StringBuffer();
  var count = 0;
  for (final validation in table.validations) {
    final listName = nameOfKey[validation.listKey];
    if (listName == null || validation.count <= 0) continue;
    final listColumn = xlsxColumnName(validation.listColumn);
    final column = xlsxColumnName(validation.column);
    final quoted = listName.replaceAll("'", "''");
    final last = validation.count + 1;
    final source = "'$quoted'!\$$listColumn\$2:\$$listColumn\$$last";
    out.write(
      '<dataValidation type="list" allowBlank="1" showErrorMessage="1" '
      'errorStyle="warning" '
      'sqref="${column}2:$column$_validationLastRow">'
      '<formula1>${xmlText(source)}</formula1></dataValidation>',
    );
    count++;
  }
  if (count == 0) return '';
  return '<dataValidations count="$count">$out</dataValidations>';
}

String _infoSheet(ExportInfo info) {
  final rows = StringBuffer();
  for (final (index, (name, value)) in info.rows.indexed) {
    _writeRow(rows, index + 1, [
      (ExportText(name), xlsxHeaderStyle),
      (value, null),
    ]);
  }
  return _worksheet(rows);
}

String _worksheet(StringBuffer rows, {String validations = ''}) =>
    '$_xmlHeader<worksheet xmlns="$_mainNs"><sheetData>$rows</sheetData>'
    '$validations</worksheet>';

/// Writes row [number] (1-based) of [cells], each with its style, or its
/// type's style when `null`. Empty cells are left out.
void _writeRow(StringBuffer out, int number, List<(ExportCell, int?)> cells) {
  out.write('<row r="$number">');
  for (final (index, (cell, style)) in cells.indexed) {
    final ref = '${xlsxColumnName(index)}$number';
    switch (cell) {
      case ExportText(:final text):
        out
          ..write('<c r="$ref" t="inlineStr"')
          ..write(style == null ? '' : ' s="$style"')
          ..write('><is><t xml:space="preserve">${xmlText(text)}</t></is></c>');
      case ExportNumber(:final digits):
        final numberStyle =
            style ??
            (digits == 0 ? xlsxWholeNumberStyle : xlsxDecimalNumberStyle);
        out.write('<c r="$ref" s="$numberStyle"><v>${cell.decimal}</v></c>');
      case ExportDate():
        out.write(
          '<c r="$ref" s="${style ?? xlsxDateStyle}"><v>${_serialOf(cell)}</v>'
          '</c>',
        );
      case ExportEmpty():
        break;
    }
  }
  out.write('</row>');
}

/// Unique sheet names: without `: \ / ? * [ ]`, at most
/// [maxSheetNameLength] characters, never blank.
List<String> _sheetNames(List<String> titles) {
  final used = <String>{};
  final names = <String>[];
  for (final (index, title) in titles.indexed) {
    var name = title.replaceAll(RegExp(r'[:\\/?*\[\]]'), ' ').trim();
    if (name.isEmpty) name = 'Sheet${index + 1}';
    name = _cut(name, maxSheetNameLength);
    final base = name;
    var copy = 2;
    while (!used.add(name.toLowerCase())) {
      final suffix = ' ($copy)';
      name = '${_cut(base, maxSheetNameLength - suffix.length)}$suffix';
      copy++;
    }
    names.add(name);
  }
  return names;
}

String _cut(String text, int length) {
  final runes = text.runes.toList();
  return runes.length <= length
      ? text
      : String.fromCharCodes(runes.sublist(0, length));
}

String _contentTypes(int sheetCount) {
  final out = StringBuffer(
    '$_xmlHeader<Types xmlns="http://schemas.openxmlformats.org/package/2006/'
    'content-types">'
    '<Default Extension="rels" ContentType="application/'
    'vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/xl/workbook.xml" ContentType="application/'
    'vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
    '<Override PartName="/xl/styles.xml" ContentType="application/'
    'vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>',
  );
  for (var i = 1; i <= sheetCount; i++) {
    out.write(
      '<Override PartName="/xl/worksheets/sheet$i.xml" '
      'ContentType="application/'
      'vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
    );
  }
  out.write('</Types>');
  return out.toString();
}

const String _rootRels =
    '$_xmlHeader<Relationships xmlns="$_packageRelNs">'
    '<Relationship Id="rId1" Type="$_relNs/officeDocument" '
    'Target="xl/workbook.xml"/>'
    '</Relationships>';

String _workbook(List<String> names, List<bool> hidden) {
  final out = StringBuffer(
    '$_xmlHeader<workbook xmlns="$_mainNs" xmlns:r="$_relNs"><sheets>',
  );
  for (final (index, name) in names.indexed) {
    out.write(
      '<sheet name="${xmlText(name)}" sheetId="${index + 1}" '
      '${hidden[index] ? 'state="hidden" ' : ''}r:id="rId${index + 1}"/>',
    );
  }
  out.write('</sheets></workbook>');
  return out.toString();
}

String _workbookRels(int sheetCount) {
  final out = StringBuffer('$_xmlHeader<Relationships xmlns="$_packageRelNs">');
  for (var i = 1; i <= sheetCount; i++) {
    out.write(
      '<Relationship Id="rId$i" Type="$_relNs/worksheet" '
      'Target="worksheets/sheet$i.xml"/>',
    );
  }
  out.write(
    '<Relationship Id="rId${sheetCount + 1}" Type="$_relNs/styles" '
    'Target="styles.xml"/></Relationships>',
  );
  return out.toString();
}

const String _styles =
    '$_xmlHeader<styleSheet xmlns="$_mainNs">'
    '<fonts count="2">'
    '<font><sz val="11"/><name val="Calibri"/></font>'
    '<font><b/><sz val="11"/><name val="Calibri"/></font>'
    '</fonts>'
    '<fills count="2">'
    '<fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill>'
    '</fills>'
    '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/>'
    '</border></borders>'
    '<cellStyleXfs count="1">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>'
    '</cellStyleXfs>'
    '<cellXfs count="5">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" '
    'applyFont="1"/>'
    '<xf numFmtId="3" fontId="0" fillId="0" borderId="0" xfId="0" '
    'applyNumberFormat="1"/>'
    '<xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" '
    'applyNumberFormat="1"/>'
    '<xf numFmtId="14" fontId="0" fillId="0" borderId="0" xfId="0" '
    'applyNumberFormat="1"/>'
    '</cellXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/>'
    '</cellStyles>'
    '</styleSheet>';
