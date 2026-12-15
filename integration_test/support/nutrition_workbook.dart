import 'dart:typed_data';

import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';

/// A small meal-planning workbook with made-up data, in the shape of
/// `docs/nutrition-excel-format.md`: a food sheet, and for "Người A" and
/// "Người B" a plan sheet and a profile sheet. With [withErrors] each plan
/// sheet also has a row with an unknown meal and a row with a dish that is
/// not in the food sheet. Built in memory, so the integration test needs no
/// asset and never reads the family's real workbook.
Uint8List nutritionWorkbookBytes({bool withErrors = false}) {
  const none = ExportEmpty();
  ExportCell t(String text) => ExportText(text);
  List<ExportCell> row(List<String> values) => [
    for (final value in values)
      if (value.isEmpty) none else t(value),
  ];

  final foods = ExportTable(
    key: 'foods',
    title: '✏️ Thực phẩm',
    headers: const ['Thực phẩm (dữ liệu bịa)'],
    rows: [
      row([]),
      row([
        'Tên',
        'Đơn vị',
        'Gram/đơn vị',
        'Kcal/100 g',
        'Protein (g/100 g)',
        'Carb (g/100 g)',
        'Fat (g/100 g)',
        'Nhóm',
      ]),
      row(['Cơm trắng', 'bát', '160', '130', '2.7', '28', '0.3', 'Tinh bột']),
      row(['Trứng gà', 'quả', '50', '143', '12.6', '0.7', '9.5', 'Đạm']),
      row(['Chuối', 'quả', '100', '89', '1.1', '23', '0.3', 'Trái cây']),
    ],
  );

  ExportTable plan(String person) => ExportTable(
    key: 'plan-$person',
    title: '✏️ Thực đơn $person',
    headers: ['Thực đơn $person (dữ liệu bịa)'],
    rows: [
      row([]),
      row(['Ngày', 'Thứ', 'Bữa', 'Món ăn', 'Số lượng', 'Thực tế']),
      row(['01/12/2026', '', 'Bữa sáng', 'Trứng gà', '2', '✔ Đã ăn']),
      row(['01/12/2026', '', 'Bữa trưa', 'Cơm trắng', '1', '✔ Đã ăn']),
      row(['01/12/2026', '', 'Bữa phụ', 'Chuối', '1', '✖ Không ăn']),
      row(['02/12/2026', '', 'Bữa tối', 'Cơm trắng', '1.5', '']),
      row(['02/12/2026', '', 'Bữa phụ', 'Chuối', '1', '➕ Phát sinh']),
      if (withErrors) ...[
        row(['03/12/2026', '', 'Bữa khuya', 'Chuối', '1', '']),
        row(['03/12/2026', '', 'Bữa tối', 'Món không có trong danh sách', '1']),
      ],
    ],
  );

  ExportTable profile(String person, {required bool female}) {
    final sex = female ? 'Nữ' : 'Nam';
    final height = female ? '160' : '174';
    final weight = female ? '64.5' : '82';
    final second = female ? '64' : '81.2';
    final goal = female ? '58' : '76';
    final rows = List<List<ExportCell>>.generate(53, (_) => const []);
    void put(int sheetRow, List<String> values) =>
        rows[sheetRow - 2] = row(values);
    put(3, ['', 'Giới tính', sex]);
    put(4, ['', 'Tuổi', '34']);
    put(5, ['', 'Chiều cao (cm)', height]);
    put(6, ['', 'Cân nặng hiện tại (kg)', weight]);
    put(7, ['', 'Mức độ vận động', 'Vận động nhẹ 1.375']);
    put(8, ['', 'Ngày bắt đầu', '01/12/2026']);
    put(9, ['', 'Cân nặng mơ ước (kg)', goal]);
    put(10, ['', 'Thời gian dự kiến (tuần)', '16']);
    put(12, ['', 'Dung sai (%)', '10']);
    put(13, ['', 'Protein (g/kg)', '1.6']);
    put(14, ['', 'Chất béo (%)', '25']);
    put(54, ['', 'Ngày cân', 'Cân nặng (kg)']);
    rows
      ..add(row(['', '01/12/2026', weight]))
      ..add(row(['', '08/12/2026', second]));
    return ExportTable(
      key: 'profile-$person',
      title: '✏️ Hồ sơ $person',
      headers: ['Hồ sơ $person (dữ liệu bịa)'],
      rows: rows,
    );
  }

  return encodeXlsx([
    foods,
    plan('Người A'),
    profile('Người A', female: true),
    plan('Người B'),
    profile('Người B', female: false),
  ]);
}
