// A minimal `.xlsx` reader (Story 9.1): the sheets of a workbook as rows of
// cells, read with `archive` and `xml`, pure Dart. It reads what Excel,
// LibreOffice, Google Sheets and our own writer ([encodeXlsx]) produce:
// shared and inline strings, numbers, and the styles that tell a day from a
// number. Formulas are not evaluated: a cell holds its last stored value.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:meta/meta.dart';
import 'package:xml/xml.dart';

/// The largest file [readXlsx] reads, in bytes.
const int maxXlsxBytes = 30 * 1024 * 1024;

/// The most one unzipped part of a file may hold, against a zip bomb.
const int maxXlsxPartBytes = 100 * 1024 * 1024;

/// The most all parts of a workbook may hold once unpacked, in bytes.
const int maxXlsxTotalBytes = 150 * 1024 * 1024;

/// The most rows of a sheet [readXlsx] reads.
const int maxXlsxRows = 200000;

/// The most columns of a sheet [readXlsx] reads.
const int maxXlsxColumns = 200;

/// What a cell holds.
enum XlsxCellKind {
  /// Nothing.
  empty,

  /// Text.
  text,

  /// A number, kept as the text the file stores (never a `double`):
  /// `14000`, `12.5`, `2.55E7`.
  number,
}

/// One cell of a sheet.
@immutable
final class XlsxCell {
  /// Creates a cell.
  const new(this.kind, this.value, {this.isDate = false});

  /// An empty cell.
  static const XlsxCell empty = XlsxCell(XlsxCellKind.empty, '');

  /// What the cell holds.
  final XlsxCellKind kind;

  /// The text, or the number as stored; empty for an empty cell.
  final String value;

  /// Whether the cell is a number with a date or time format: [value] is
  /// then the serial (days since 1899-12-30, the time as a fraction).
  final bool isDate;

  /// Whether the cell is empty or holds only spaces.
  bool get isBlank => value.trim().isEmpty;

  @override
  bool operator ==(Object other) =>
      other is XlsxCell &&
      other.kind == kind &&
      other.value == value &&
      other.isDate == isDate;

  @override
  int get hashCode => Object.hash(kind, value, isDate);

  // The value may be an amount or a note: kept out of logs.
  @override
  String toString() => 'XlsxCell(${kind.name})';
}

/// One sheet: its name and its rows, row 1 first. Every row has the same
/// number of cells.
@immutable
final class XlsxSheet {
  /// Creates a sheet.
  new({required this.name, required List<List<XlsxCell>> rows})
    : rows = List.unmodifiable(rows);

  /// The name of the sheet.
  final String name;

  /// The rows, in order, with empty rows kept.
  final List<List<XlsxCell>> rows;

  // The rows hold the household's data: kept out of logs.
  @override
  String toString() => 'XlsxSheet(${rows.length} rows)';
}

/// The sheets of the `.xlsx` file [bytes], in order.
///
/// Throws [FormatException] when [bytes] is not a readable workbook.
List<XlsxSheet> readXlsx(Uint8List bytes) {
  if (bytes.length > maxXlsxBytes) {
    throw const FormatException('The file is too large');
  }
  try {
    return _read(bytes);
  } on FormatException {
    rethrow;
  } on Object {
    // The zip or an XML part is damaged: one answer for every cause.
    throw const FormatException('Not a readable .xlsx file');
  }
}

List<XlsxSheet> _read(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  var unpacked = 0;
  XmlDocument? part(String name) {
    final file = archive.findFile(name);
    if (file == null) return null;
    if (file.size > maxXlsxPartBytes) {
      throw const FormatException('The file is too large');
    }
    final content = file.readBytes()!;
    // The size in the zip header can understate the real one, and a part
    // may be named by many sheets: count what was really unpacked.
    unpacked += content.length;
    if (content.length > maxXlsxPartBytes || unpacked > maxXlsxTotalBytes) {
      throw const FormatException('The file is too large');
    }
    return XmlDocument.parse(utf8.decode(content));
  }

  final workbook = part('xl/workbook.xml');
  final rels = part('xl/_rels/workbook.xml.rels');
  if (workbook == null || rels == null) {
    throw const FormatException('No workbook');
  }
  final targets = {
    for (final rel in _elements(rels, 'Relationship'))
      rel.getAttribute('Id') ?? '': rel.getAttribute('Target') ?? '',
  };
  final strings = _sharedStrings(part('xl/sharedStrings.xml'));
  final dateStyles = _dateStyles(part('xl/styles.xml'));
  final sheets = <XlsxSheet>[];
  for (final sheet in _elements(workbook, 'sheet')) {
    final relId = _attribute(sheet, 'id');
    final target = targets[relId];
    if (target == null) continue;
    final path = target.startsWith('/') ? target.substring(1) : 'xl/$target';
    final document = part(path);
    if (document == null) continue;
    sheets.add(
      XlsxSheet(
        name: sheet.getAttribute('name') ?? '',
        rows: _rows(document, strings, dateStyles),
      ),
    );
  }
  if (sheets.isEmpty) throw const FormatException('No sheet');
  return sheets;
}

Iterable<XmlElement> _elements(XmlNode node, String local) =>
    node.descendantElements.where((e) => e.name.local == local);

/// The attribute [local] of [element], whatever its prefix (`r:id`).
String? _attribute(XmlElement element, String local) {
  for (final attribute in element.attributes) {
    if (attribute.name.local == local) return attribute.value;
  }
  return null;
}

String _textOf(XmlElement element) => [
  for (final t in _elements(element, 't'))
    if (!_insidePhonetic(t)) t.innerText,
].join();

bool _insidePhonetic(XmlElement element) {
  for (final ancestor in element.ancestorElements) {
    if (ancestor.name.local == 'rPh') return true;
  }
  return false;
}

List<String> _sharedStrings(XmlDocument? document) {
  if (document == null) return const [];
  return [
    for (final si in document.rootElement.childElements)
      if (si.name.local == 'si') _textOf(si),
  ];
}

/// The indexes of the cell formats that show a date or a time.
Set<int> _dateStyles(XmlDocument? document) {
  if (document == null) return const {};
  final customDate = <int>{};
  for (final format in _elements(document, 'numFmt')) {
    final id = int.tryParse(format.getAttribute('numFmtId') ?? '');
    if (id != null && _isDateFormat(format.getAttribute('formatCode') ?? '')) {
      customDate.add(id);
    }
  }
  final styles = <int>{};
  final cellXfs = _elements(document, 'cellXfs').firstOrNull;
  if (cellXfs == null) return styles;
  var index = 0;
  for (final xf in cellXfs.childElements) {
    final id = int.tryParse(xf.getAttribute('numFmtId') ?? '');
    if (id != null && (_isBuiltInDate(id) || customDate.contains(id))) {
      styles.add(index);
    }
    index++;
  }
  return styles;
}

bool _isBuiltInDate(int id) =>
    (id >= 14 && id <= 22) ||
    (id >= 27 && id <= 36) ||
    (id >= 45 && id <= 47) ||
    (id >= 50 && id <= 58);

/// Whether the custom format [code] shows a date or a time: it has a `d`,
/// `m`, `y`, `h` or `s` outside quotes, brackets and escapes.
bool _isDateFormat(String code) {
  final plain = code
      .replaceAll(RegExp('"[^"]*"'), '')
      .replaceAll(RegExp(r'\[[^\]]*\]'), '')
      .replaceAll(RegExp(r'\\.'), '');
  return RegExp('[dmyhs]', caseSensitive: false).hasMatch(plain);
}

List<List<XlsxCell>> _rows(
  XmlDocument document,
  List<String> strings,
  Set<int> dateStyles,
) {
  final byRow = <int, Map<int, XlsxCell>>{};
  var width = 0;
  var nextRow = 0;
  for (final row in _elements(document, 'row')) {
    final number = int.tryParse(row.getAttribute('r') ?? '');
    final rowIndex = number == null ? nextRow : number - 1;
    nextRow = rowIndex + 1;
    var nextColumn = 0;
    for (final cell in row.childElements) {
      if (cell.name.local != 'c') continue;
      final column = _columnOf(cell.getAttribute('r')) ?? nextColumn;
      nextColumn = column + 1;
      final value = _cell(cell, strings, dateStyles);
      if (value.kind == XlsxCellKind.empty) continue;
      if (rowIndex >= maxXlsxRows || column >= maxXlsxColumns) {
        throw const FormatException('The sheet is too large');
      }
      byRow.putIfAbsent(rowIndex, () => {})[column] = value;
      if (column + 1 > width) width = column + 1;
    }
    if (rowIndex < maxXlsxRows) byRow.putIfAbsent(rowIndex, () => {});
  }
  if (byRow.isEmpty) return const [];
  final last = byRow.keys.reduce((a, b) => a > b ? a : b);
  return [
    for (var r = 0; r <= last; r++)
      [for (var c = 0; c < width; c++) byRow[r]?[c] ?? XlsxCell.empty],
  ];
}

/// The 0-based column of a reference such as `AB12`, or `null`.
int? _columnOf(String? reference) {
  if (reference == null) return null;
  var column = 0;
  var letters = 0;
  for (final unit in reference.codeUnits) {
    if (unit >= 0x41 && unit <= 0x5A) {
      column = column * 26 + (unit - 0x40);
      letters++;
    } else {
      break;
    }
  }
  return letters == 0 ? null : column - 1;
}

XlsxCell _cell(XmlElement cell, List<String> strings, Set<int> dateStyles) {
  final type = cell.getAttribute('t');
  final style = int.tryParse(cell.getAttribute('s') ?? '');
  final raw = _elements(cell, 'v').firstOrNull?.innerText;
  switch (type) {
    case 'inlineStr':
      final inline = _elements(cell, 'is').firstOrNull;
      final text = inline == null ? '' : _textOf(inline);
      return text.isEmpty ? XlsxCell.empty : XlsxCell(XlsxCellKind.text, text);
    case 's':
      final index = int.tryParse(raw ?? '');
      final text = index == null || index < 0 || index >= strings.length
          ? ''
          : strings[index];
      return text.isEmpty ? XlsxCell.empty : XlsxCell(XlsxCellKind.text, text);
    case 'str' || 'e' || 'b':
      return raw == null || raw.isEmpty
          ? XlsxCell.empty
          : XlsxCell(XlsxCellKind.text, raw);
    default:
      if (raw == null || raw.trim().isEmpty) return XlsxCell.empty;
      return XlsxCell(
        XlsxCellKind.number,
        raw.trim(),
        isDate: style != null && dateStyles.contains(style),
      );
  }
}
