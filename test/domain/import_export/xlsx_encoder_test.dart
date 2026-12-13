import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:xml/xml.dart';

const String _main =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';

/// The parts of the workbook [bytes], parsed, by path.
Map<String, XmlDocument> _parts(List<int> bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  return {
    for (final file in archive.files)
      if (file.isFile) file.name: XmlDocument.parse(utf8.decode(file.content)),
  };
}

/// The cells of [sheet] by reference: `(type, style, text)`, where text is
/// the inline string or the value.
Map<String, (String?, String?, String)> _cells(XmlDocument sheet) => {
  for (final cell in sheet.findAllElements('c', namespaceUri: _main))
    cell.getAttribute('r')!: (
      cell.getAttribute('t'),
      cell.getAttribute('s'),
      cell.getAttribute('t') == 'inlineStr'
          ? cell.findAllElements('t', namespaceUri: _main).single.innerText
          : cell.findElements('v', namespaceUri: _main).single.innerText,
    ),
};

List<String> _sheetNames(Map<String, XmlDocument> parts) => [
  for (final sheet in parts['xl/workbook.xml']!.findAllElements(
    'sheet',
    namespaceUri: _main,
  ))
    sheet.getAttribute('name')!,
];

ExportTable _table(String title, List<List<ExportCell>> rows) => ExportTable(
  key: 'k',
  title: title,
  headers: const ['Ngày', 'Số tiền', 'Ghi chú'],
  rows: rows,
);

void main() {
  test('writes every part of a workbook, one sheet per table then the info '
      'sheet', () {
    final parts = _parts(
      encodeXlsx(
        [_table('Giao dịch', const []), _table('Tài khoản tiền', const [])],
        info: ExportInfo(
          title: 'Thông tin',
          rows: const [
            ('Phiên bản định dạng', ExportNumber(exportFormatVersion, 0)),
            ('Khoảng', ExportText('05/11/2026 – 04/12/2026')),
          ],
        ),
      ),
    );

    expect(parts.keys.toSet(), {
      '[Content_Types].xml',
      '_rels/.rels',
      'xl/workbook.xml',
      'xl/_rels/workbook.xml.rels',
      'xl/styles.xml',
      'xl/worksheets/sheet1.xml',
      'xl/worksheets/sheet2.xml',
      'xl/worksheets/sheet3.xml',
    });
    expect(_sheetNames(parts), ['Giao dịch', 'Tài khoản tiền', 'Thông tin']);
    final overrides = parts['[Content_Types].xml']!.findAllElements('Override');
    expect(
      [for (final part in overrides) part.getAttribute('PartName')],
      containsAll([
        '/xl/workbook.xml',
        '/xl/styles.xml',
        '/xl/worksheets/sheet3.xml',
      ]),
    );
    final targets = [
      for (final rel in parts['xl/_rels/workbook.xml.rels']!.findAllElements(
        'Relationship',
      ))
        rel.getAttribute('Target'),
    ];
    expect(targets, [
      'worksheets/sheet1.xml',
      'worksheets/sheet2.xml',
      'worksheets/sheet3.xml',
      'styles.xml',
    ]);
    final info = _cells(parts['xl/worksheets/sheet3.xml']!);
    expect(info['A1'], (
      'inlineStr',
      '$xlsxHeaderStyle',
      'Phiên bản định dạng',
    ));
    expect(info['B1'], (null, '$xlsxWholeNumberStyle', '1'));
    expect(info['B2'], ('inlineStr', null, '05/11/2026 – 04/12/2026'));
  });

  test('writes bold headers, text as inline strings, numbers and real '
      'dates', () {
    final parts = _parts(
      encodeXlsx([
        _table('Giao dịch', [
          [
            ExportDate(CalendarDay(2026, 11, 25)),
            const ExportNumber(-392000, 0),
            const ExportText('Chợ'),
          ],
          [
            ExportDate(CalendarDay(1900, 3, 1)),
            const ExportNumber(1250, 2),
            const ExportEmpty(),
          ],
        ]),
      ]),
    );

    final sheet = parts['xl/worksheets/sheet1.xml']!;
    final cells = _cells(sheet);
    expect(cells['A1'], ('inlineStr', '$xlsxHeaderStyle', 'Ngày'));
    expect(cells['C1'], ('inlineStr', '$xlsxHeaderStyle', 'Ghi chú'));
    expect(cells['A2'], (null, '$xlsxDateStyle', '46351'));
    expect(cells['B2'], (null, '$xlsxWholeNumberStyle', '-392000'));
    expect(cells['C2'], ('inlineStr', null, 'Chợ'));
    expect(cells['A3'], (null, '$xlsxDateStyle', '61'));
    expect(cells['B3'], (null, '$xlsxDecimalNumberStyle', '12.50'));
    expect(cells.containsKey('C3'), isFalse);
    // Never a formula.
    expect(sheet.findAllElements('f', namespaceUri: _main), isEmpty);
  });

  test('declares the bold font and the number and date formats', () {
    final styles = _parts(
      encodeXlsx([_table('A', const [])]),
    )['xl/styles.xml']!;
    final xfs = styles
        .findAllElements('cellXfs', namespaceUri: _main)
        .single
        .findElements('xf', namespaceUri: _main)
        .toList();
    final fonts = styles.findAllElements('font', namespaceUri: _main).toList();
    final headerFont =
        fonts[int.parse(xfs[xlsxHeaderStyle].getAttribute('fontId')!)];

    expect(headerFont.findElements('b', namespaceUri: _main), isNotEmpty);
    expect(xfs[xlsxWholeNumberStyle].getAttribute('numFmtId'), '3');
    expect(xfs[xlsxDecimalNumberStyle].getAttribute('numFmtId'), '4');
    expect(xfs[xlsxDateStyle].getAttribute('numFmtId'), '14');
  });

  test('keeps special characters as text and leaves out what XML cannot '
      'hold', () {
    const note = '=SUM(A1) a,"b" <&> \'q\'\nline';
    final parts = _parts(
      encodeXlsx([
        _table('Giao dịch', [
          [
            const ExportEmpty(),
            const ExportEmpty(),
            const ExportText('$note\u0001\u0008'),
          ],
        ]),
      ]),
    );

    expect(_cells(parts['xl/worksheets/sheet1.xml']!)['C2'], (
      'inlineStr',
      null,
      note,
    ));
  });

  test('cuts sheet names to 31 characters without the characters they '
      'cannot hold, and keeps them unique', () {
    final parts = _parts(
      encodeXlsx([
        _table('Một tên sheet rất dài hơn ba mươi mốt ký tự', const []),
        _table('a/b:c', const []),
        _table('a b c', const []),
      ]),
    );

    final names = _sheetNames(parts);
    expect(names[0], 'Một tên sheet rất dài hơn ba mư');
    expect(names[0].length, maxSheetNameLength);
    expect(names[1], 'a b c');
    expect(names[2], 'a b c (2)');
  });

  test('names columns past Z', () {
    expect(xlsxColumnName(0), 'A');
    expect(xlsxColumnName(25), 'Z');
    expect(xlsxColumnName(26), 'AA');
    expect(xlsxColumnName(27), 'AB');
    expect(xlsxColumnName(701), 'ZZ');
    expect(xlsxColumnName(702), 'AAA');
  });

  test('escapes XML text', () {
    expect(
      xmlText('a & <b> "c" \'d\''),
      'a &amp; &lt;b&gt; &quot;c&quot; &apos;d&apos;',
    );
    expect(xmlText('ok\u0000￾😀'), 'ok😀');
  });

  group('hidden sheets and drop-down lists (Story 15.6)', () {
    ExportTable lists({bool hidden = true}) => ExportTable(
      key: 'lists',
      title: 'Danh sách',
      headers: const ['Quan hệ', 'Có đến'],
      rows: const [
        [ExportText('Họ hàng'), ExportText('Có')],
        [ExportText('Bạn bè'), ExportText('Không')],
        [ExportText('Hàng xóm'), ExportEmpty()],
      ],
      hidden: hidden,
    );

    ExportTable guests(List<ExportListValidation> validations) => ExportTable(
      key: 'guests',
      title: 'Khách mời',
      headers: const ['Họ tên', 'Quan hệ', 'Có đến'],
      rows: const [],
      validations: validations,
    );

    test('marks a hidden table as a hidden sheet, the others visible', () {
      final parts = _parts(encodeXlsx([guests(const []), lists()]));
      final sheets = parts['xl/workbook.xml']!
          .findAllElements('sheet', namespaceUri: _main)
          .toList();
      expect(sheets.map((s) => s.getAttribute('state')), [null, 'hidden']);
    });

    test('writes a list validation that points at the list sheet', () {
      final parts = _parts(
        encodeXlsx([
          guests(const [
            ExportListValidation(
              column: 1,
              listKey: 'lists',
              listColumn: 0,
              count: 3,
            ),
            ExportListValidation(
              column: 2,
              listKey: 'lists',
              listColumn: 1,
              count: 2,
            ),
          ]),
          lists(),
        ]),
      );
      final validations = parts['xl/worksheets/sheet1.xml']!
          .findAllElements('dataValidation', namespaceUri: _main)
          .toList();
      expect(validations, hasLength(2));
      expect(validations[0].getAttribute('type'), 'list');
      expect(validations[0].getAttribute('errorStyle'), 'warning');
      expect(validations[0].getAttribute('sqref'), 'B2:B2000');
      expect(
        validations[0]
            .findElements('formula1', namespaceUri: _main)
            .single
            .innerText,
        r"'Danh sách'!$A$2:$A$4",
      );
      expect(validations[1].getAttribute('sqref'), 'C2:C2000');
      expect(
        validations[1]
            .findElements('formula1', namespaceUri: _main)
            .single
            .innerText,
        r"'Danh sách'!$B$2:$B$3",
      );
      // The element comes after the cell data.
      final root = parts['xl/worksheets/sheet1.xml']!.rootElement;
      expect(root.childElements.map((e) => e.name.local), [
        'sheetData',
        'dataValidations',
      ]);
    });

    test('writes no validation for an empty list or a missing list table', () {
      final parts = _parts(
        encodeXlsx([
          guests(const [
            ExportListValidation(
              column: 1,
              listKey: 'lists',
              listColumn: 0,
              count: 0,
            ),
            ExportListValidation(
              column: 2,
              listKey: 'nothing',
              listColumn: 0,
              count: 2,
            ),
          ]),
          lists(),
        ]),
      );
      expect(
        parts['xl/worksheets/sheet1.xml']!.findAllElements(
          'dataValidations',
          namespaceUri: _main,
        ),
        isEmpty,
      );
    });
  });
}
