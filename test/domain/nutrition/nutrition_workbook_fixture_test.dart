import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';

List<XlsxSheet> _read(String name) =>
    readXlsx(File('test/fixtures/nutrition/$name').readAsBytesSync());

void main() {
  group('nutrition_family_sample.xlsx', () {
    final sheets = _read('nutrition_family_sample.xlsx');
    final names = [for (final sheet in sheets) sheet.name];

    test('has the food sheet and a plan and profile sheet per person', () {
      expect(names, [
        '✏️ Thực phẩm',
        '✏️ Thực đơn Người A',
        '✏️ Hồ sơ Người A',
        '✏️ Thực đơn Người B',
        '✏️ Hồ sơ Người B',
        'Tổng quan',
      ]);
    });

    test('lists about 30 foods from row 4', () {
      final food = sheets.first.rows;
      final filled = food.skip(3).where((row) => !row.first.isBlank).length;
      expect(filled, inInclusiveRange(28, 32));
      expect(food[2].first.value, 'Tên');
    });

    test('has all four statuses in the plan of Người A', () {
      final texts = {
        for (final row in sheets[1].rows.skip(3))
          if (row.length > 5) row[5].value,
      };
      expect(texts, containsAll(['✔ Đã ăn', '✖ Không ăn', '➕ Phát sinh', '']));
    });

    test('has six weights in the log of Người A', () {
      final rows = sheets[2].rows;
      final weights = rows
          .skip(54)
          .where((row) => row.length > 2 && !row[2].isBlank);
      expect(weights.length, 6);
    });
  });

  group('nutrition_family_errors.xlsx', () {
    final sheets = _read('nutrition_family_errors.xlsx');

    test('renames the sheets of the second person', () {
      expect([
        for (final sheet in sheets) sheet.name,
      ], containsAll(['✏️ Thực đơn Người C', '✏️ Hồ sơ Người C']));
    });

    test('has the four rows that must be reported', () {
      final plan = sheets[1].rows;
      final dishes = [
        for (final row in plan)
          if (row.length > 3) row[3].value,
      ];
      final meals = [
        for (final row in plan)
          if (row.length > 2) row[2].value,
      ];
      final quantities = [
        for (final row in plan)
          if (row.length > 4) row[4].value,
      ];
      expect(dishes, contains('Món không có trong danh sách'));
      expect(quantities, contains('hai'));
      expect(meals, contains('Bữa khuya'));
      expect([for (final row in plan) row.first.value], contains('31/02/2026'));
    });
  });
}
