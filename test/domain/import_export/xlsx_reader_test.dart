// The XML parts are built from adjacent strings with no space between tags.
// ignore_for_file: missing_whitespace_between_adjacent_strings

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// A workbook with shared strings and a custom date format, as Excel
/// writes them, with the sheet XML [sheet].
Uint8List _workbook(String sheet, {String styles = _styles}) {
  const header = '<?xml version="1.0" encoding="UTF-8"?>';
  const ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  final archive = Archive()
    ..add(
      ArchiveFile.string(
        'xl/workbook.xml',
        '$header<workbook xmlns="$ns" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
            '<sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets>'
            '</workbook>',
      ),
    )
    ..add(
      ArchiveFile.string(
        'xl/_rels/workbook.xml.rels',
        '$header<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Target="worksheets/sheet1.xml"/>'
            '</Relationships>',
      ),
    )
    ..add(ArchiveFile.string('xl/styles.xml', styles))
    ..add(
      ArchiveFile.string(
        'xl/sharedStrings.xml',
        '$header<sst xmlns="$ns"><si><t>Cà phê</t></si>'
            '<si><r><t>Ăn </t></r><r><t>sáng</t></r></si></sst>',
      ),
    )
    ..add(ArchiveFile.string('xl/worksheets/sheet1.xml', sheet));
  return ZipEncoder().encodeBytes(archive);
}

const String _styles =
    '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<numFmts count="1"><numFmt numFmtId="164" formatCode="dd/mm/yyyy"/></numFmts>'
    '<cellXfs count="3"><xf numFmtId="0"/><xf numFmtId="164"/><xf numFmtId="14"/></cellXfs>'
    '</styleSheet>';

void main() {
  test('reads shared strings, rich text, numbers and styled dates', () {
    final sheet = readXlsx(
      _workbook(
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>'
        '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c>'
        '<c r="D1" s="1"><v>46000</v></c></row>'
        '<row r="3"><c r="A3"><v>2.55E7</v></c><c r="B3" s="2"><v>46001.5</v></c>'
        '<c r="C3" t="inlineStr"><is><t>ghi chú</t></is></c></row>'
        '</sheetData></worksheet>',
      ),
    ).single;

    expect(sheet.name, 'Sheet1');
    expect(sheet.rows, hasLength(3));
    expect(sheet.rows.every((row) => row.length == 4), isTrue);
    expect(sheet.rows[0][0], const XlsxCell(XlsxCellKind.text, 'Cà phê'));
    expect(sheet.rows[0][1].value, 'Ăn sáng');
    expect(sheet.rows[0][2], XlsxCell.empty);
    expect(
      sheet.rows[0][3],
      const XlsxCell(XlsxCellKind.number, '46000', isDate: true),
    );
    expect(sheet.rows[1].every((cell) => cell.isBlank), isTrue);
    // A number is kept as the text the file stores, never a double.
    expect(sheet.rows[2][0], const XlsxCell(XlsxCellKind.number, '2.55E7'));
    expect(sheet.rows[2][1].isDate, isTrue);
    expect(sheet.rows[2][2].value, 'ghi chú');
  });

  test('reads what our own writer makes, days as dates', () {
    final bytes = encodeXlsx([
      ExportTable(
        key: 'k',
        title: 'Giao dịch',
        headers: const ['Ngày', 'Số tiền', 'Ghi chú'],
        rows: [
          [
            ExportDate(CalendarDay(2026, 12, 8)),
            const ExportNumber(1250, 2),
            const ExportText('=SUM(A1)'),
          ],
        ],
      ),
    ]);

    final sheets = readXlsx(bytes);

    expect(sheets.single.name, 'Giao dịch');
    expect(sheets.single.rows[0].map((cell) => cell.value), [
      'Ngày',
      'Số tiền',
      'Ghi chú',
    ]);
    final row = sheets.single.rows[1];
    expect(row[0].isDate, isTrue);
    expect(row[1], const XlsxCell(XlsxCellKind.number, '12.50'));
    expect(row[2], const XlsxCell(XlsxCellKind.text, '=SUM(A1)'));
  });

  test('refuses a sheet with a cell far beyond any real file', () {
    expect(
      () => readXlsx(
        _workbook(
          '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>'
          '<row r="1048576"><c r="A1048576"><v>1</v></c></row>'
          '</sheetData></worksheet>',
        ),
      ),
      throwsFormatException,
    );
  });

  test('refuses a file that is not a workbook', () {
    expect(
      () => readXlsx(Uint8List.fromList(utf8.encode('not a zip'))),
      throwsFormatException,
    );
    expect(
      () => readXlsx(
        Uint8List.fromList(
          ZipEncoder().encodeBytes(
            Archive()..add(ArchiveFile.string('a', 'b')),
          ),
        ),
      ),
      throwsFormatException,
    );
  });
}
