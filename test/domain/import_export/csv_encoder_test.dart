import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/import_export/csv_encoder.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/period/calendar_day.dart';

ExportTable _table(List<List<ExportCell>> rows) => ExportTable(
  key: 'transactions',
  title: 'Giao dịch',
  headers: const ['Ngày', 'Số tiền', 'Ghi chú'],
  rows: rows,
);

/// The text of [bytes] after the byte order mark.
String _body(List<int> bytes) => utf8.decode(bytes.sublist(3));

void main() {
  test('starts with the UTF-8 byte order mark and ends lines with CRLF', () {
    final bytes = encodeCsv(
      _table([
        [
          ExportDate(CalendarDay(2026, 11, 25)),
          const ExportNumber(-392000, 0),
          const ExportText('Chợ'),
        ],
      ]),
    );

    expect(bytes.sublist(0, 3), utf8Bom);
    expect(_body(bytes), 'Ngày,Số tiền,Ghi chú\r\n2026-11-25,-392000,Chợ\r\n');
  });

  test('writes numbers as plain decimals and empty cells as nothing', () {
    final bytes = encodeCsv(
      _table([
        [const ExportEmpty(), const ExportNumber(1250, 2), const ExportEmpty()],
        [
          const ExportEmpty(),
          const ExportNumber(-123456789, 0),
          const ExportText('x'),
        ],
      ]),
    );

    expect(_body(bytes).split('\r\n'), [
      'Ngày,Số tiền,Ghi chú',
      ',12.50,',
      ',-123456789,x',
      '',
    ]);
  });

  test('quotes cells with a comma, a quote or a line break, doubling the '
      'quotes', () {
    final bytes = encodeCsv(
      _table([
        [
          const ExportText('a,"b"'),
          const ExportText('dòng 1\ndòng 2'),
          const ExportText('x\r\ny'),
        ],
      ]),
    );

    expect(
      _body(bytes),
      'Ngày,Số tiền,Ghi chú\r\n"a,""b""","dòng 1\ndòng 2","x\r\ny"\r\n',
    );
  });

  test('puts a quote mark before text that a spreadsheet would run as a '
      'formula, never before a number', () {
    final bytes = encodeCsv(
      _table([
        [
          const ExportText('=SUM(A1)'),
          const ExportText('+84 912'),
          const ExportText('-5'),
        ],
        [
          const ExportText('@cmd'),
          const ExportText('\tx'),
          const ExportNumber(-5, 0),
        ],
        [
          const ExportText('\rx'),
          const ExportText('a=b'),
          const ExportText('<&>'),
        ],
      ]),
    );

    expect(_body(bytes).split('\r\n'), [
      'Ngày,Số tiền,Ghi chú',
      "'=SUM(A1),'+84 912,'-5",
      "'@cmd,'\tx,-5",
      '"\'\rx",a=b,<&>',
      '',
    ]);
  });

  test('an empty table is its headers only', () {
    expect(_body(encodeCsv(_table(const []))), 'Ngày,Số tiền,Ghi chú\r\n');
  });
}
