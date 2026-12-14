import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/nutrition_workbook.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import '../../../integration_test/support/nutrition_workbook.dart';

Uint8List _bytes(String name) =>
    File('test/fixtures/nutrition/$name').readAsBytesSync();

ParsedNutritionWorkbook _parse(String name) {
  final result = parseNutritionWorkbook(_bytes(name));
  return (result as Ok<ParsedNutritionWorkbook, NutritionFileProblem>).value;
}

List<ExportCell> _row(List<String> values) => [
  for (final value in values)
    if (value.isEmpty) const ExportEmpty() else ExportText(value),
];

const List<String> _foodHeader = [
  'Tên',
  'Đơn vị',
  'Gram/đơn vị',
  'Kcal/100 g',
  'Protein (g/100 g)',
  'Carb (g/100 g)',
  'Fat (g/100 g)',
  'Nhóm',
];

const List<String> _planHeader = [
  'Ngày',
  'Thứ',
  'Bữa',
  'Món ăn',
  'Số lượng',
  'Thực tế',
];

/// A workbook with one person "Người X": [foods] from row 4, [plan] from row
/// 4, and [weights] from row 55 (each `[day, weight]`).
ParsedNutritionWorkbook _book({
  List<List<String>> foods = const [],
  List<List<String>> plan = const [],
  List<List<String>> weights = const [],
}) {
  final profileRows = List<List<ExportCell>>.generate(53, (_) => const []);
  profileRows[1] = _row(['', 'Giới tính', 'Nữ']);
  final bytes = encodeXlsx([
    ExportTable(
      key: 'foods',
      title: '✏️ Thực phẩm',
      headers: const ['Thực phẩm'],
      rows: [_row([]), _row(_foodHeader), for (final food in foods) _row(food)],
    ),
    ExportTable(
      key: 'plan',
      title: '✏️ Thực đơn Người X',
      headers: const ['Thực đơn'],
      rows: [_row([]), _row(_planHeader), for (final line in plan) _row(line)],
    ),
    ExportTable(
      key: 'profile',
      title: '✏️ Hồ sơ Người X',
      headers: const ['Hồ sơ'],
      rows: [
        ...profileRows,
        for (final weight in weights) _row(['', ...weight]),
      ],
    ),
  ]);
  return (parseNutritionWorkbook(
    bytes,
  ) as Ok<ParsedNutritionWorkbook, NutritionFileProblem>).value;
}

const List<String> _rice = [
  'Cơm trắng',
  'bát',
  '160',
  '130',
  '2.7',
  '28',
  '0.3',
  'Tinh bột',
];

void main() {
  group('the sample file', () {
    final parsed = _parse('nutrition_family_sample.xlsx');

    test('reads every food with its numbers', () {
      expect(parsed.foods, hasLength(30));
      final rice = parsed.foods.first.food;
      expect(rice.name, 'Cơm trắng');
      expect(rice.unit, 'bát');
      expect(rice.gramsPerUnit, 160);
      expect(rice.kcalPer100g, 130);
      expect(rice.group, 'Tinh bột');
      expect(rice.favorite, isTrue);
      expect(rice.shortName, 'Cơm');
      expect(rice.sortOrder, 1);
      expect(rice.shopping, FoodShopping.cook);
      expect(parsed.foods.first.row, 4);
    });

    test('gives 1 gram per unit for the unit g and reads the shopping', () {
      final oats = parsed.foods.firstWhere((f) => f.food.name == 'Yến mạch');
      expect(oats.food.gramsPerUnit, 1);
      expect(oats.food.portionG, 40);
      final bread = parsed.foods.firstWhere((f) => f.food.name == 'Bánh mì');
      expect(bread.food.shopping, FoodShopping.readyMade);
      final soup = parsed.foods.firstWhere(
        (f) => f.food.name == 'Canh chua cá',
      );
      expect(soup.food.shopping, FoodShopping.cook);
    });

    test('finds two people by their sheet names', () {
      expect([for (final p in parsed.people) p.name], ['Người A', 'Người B']);
      expect(parsed.people.first.key, 'nguoi a');
      expect(parsed.people.first.profileSheet, '✏️ Hồ sơ Người A');
    });

    test('reads the plan rows with their statuses', () {
      final rows = parsed.people.first.rows;
      expect(rows, isNotEmpty);
      expect(rows.map((r) => r.status).toSet(), containsAll(ItemStatus.values));
      final unplanned = rows.where((r) => r.unplanned);
      expect(unplanned, isNotEmpty);
      expect(unplanned.every((r) => r.status == ItemStatus.eaten), isTrue);
      expect(rows.first.day, CalendarDay(2026, 12, 1));
      expect(rows.first.row, 4);
    });

    test('reads no error from the sample', () {
      expect(parsed.issues, isEmpty);
    });

    test('reads the profile block', () {
      final profile = parsed.people.first.profile!;
      expect(profile.sex, NutritionSex.female);
      expect(profile.age, 34);
      expect(profile.heightCm, 160);
      expect(profile.startWeightKg, 64.5);
      expect(profile.activity, NutritionActivity.light);
      expect(profile.planStartOn, CalendarDay(2026, 12, 1));
      expect(profile.goalWeightKg, 58);
      expect(profile.planWeeks, 16);
      expect(profile.minKcalOverride, isNull);
      expect(profile.tolerancePct, 10);
      expect(profile.proteinGPerKg, 1.6);
      expect(profile.fatPct, 25);
      expect(profile.badRow, isNull);
      final second = parsed.people.last.profile!;
      expect(second.sex, NutritionSex.male);
      expect(second.minKcalOverride, 1600);
      expect(second.activity, NutritionActivity.moderate);
    });

    test('reads the six weights of each person', () {
      final weights = parsed.people.first.weights;
      expect(weights, hasLength(6));
      expect(weights.first.day, CalendarDay(2026, 12, 1));
      expect(weights.first.weightKg, 64.5);
      expect(weights[2].note, 'buổi sáng');
      expect(weights.first.row, 55);
    });
  });

  group('the errors file', () {
    final parsed = _parse('nutrition_family_errors.xlsx');

    test('reads the renamed sheets as a person named Người C', () {
      expect([for (final p in parsed.people) p.name], ['Người A', 'Người C']);
      expect(parsed.people.last.profile, isNotNull);
    });

    test('reports each bad row with sheet, row and reason', () {
      final c = parsed.issues.where((i) => i.sheet.contains('Người C'));
      final reasons = {for (final i in c) i.reason};
      expect(
        reasons,
        containsAll([
          NutritionRowReason.badQuantity,
          NutritionRowReason.unknownMeal,
          NutritionRowReason.badDate,
        ]),
      );
      final a = parsed.issues.where((i) => i.sheet.contains('Người A'));
      expect(
        a.map((i) => i.reason),
        containsAll([
          NutritionRowReason.badQuantity,
          NutritionRowReason.unknownMeal,
          NutritionRowReason.badDate,
        ]),
      );
      expect(parsed.issues.every((i) => i.row >= 4), isTrue);
    });

    test('keeps the good rows', () {
      final sample = _parse('nutrition_family_sample.xlsx');
      // The four bad rows are added to the sample's rows; only the unknown
      // dish passes the parser (the plan checks it against the foods).
      expect(
        parsed.people.first.rows.length,
        sample.people.first.rows.length + 1,
      );
    });

    test('leaves the unknown dish to the plan', () {
      final dishes = parsed.people.last.rows.map((r) => r.foodName);
      expect(dishes, contains('Món không có trong danh sách'));
    });
  });

  group('files that are not read', () {
    test('bytes that are no workbook are unreadable', () {
      final result = parseNutritionWorkbook(Uint8List.fromList([1, 2, 3]));
      expect(result, isA<Err<ParsedNutritionWorkbook, NutritionFileProblem>>());
      expect(
        (result as Err<ParsedNutritionWorkbook, NutritionFileProblem>).error,
        NutritionFileProblem.unreadable,
      );
    });
  });

  group('the small workbook of the integration test', () {
    test('reads two people with their plan, profile and weights', () {
      final parsed = (parseNutritionWorkbook(
        nutritionWorkbookBytes(),
      ) as Ok<ParsedNutritionWorkbook, NutritionFileProblem>).value;
      expect(parsed.foods, hasLength(3));
      expect([for (final p in parsed.people) p.name], ['Người A', 'Người B']);
      expect(parsed.people.first.rows, hasLength(5));
      expect(parsed.people.first.profile!.sex, NutritionSex.female);
      expect(parsed.people.last.profile!.sex, NutritionSex.male);
      expect(parsed.people.first.weights, hasLength(2));
      expect(parsed.issues, isEmpty);
    });

    test('with errors each person has a row with an unknown meal', () {
      final parsed = (parseNutritionWorkbook(
        nutritionWorkbookBytes(withErrors: true),
      ) as Ok<ParsedNutritionWorkbook, NutritionFileProblem>).value;
      expect(parsed.issues, hasLength(2));
      expect(
        parsed.issues.map((i) => i.reason),
        everyElement(NutritionRowReason.unknownMeal),
      );
    });
  });

  group('built workbooks', () {
    test('an unknown status gives an open item and a warning', () {
      final parsed = _book(
        foods: [_rice],
        plan: [
          ['01/12/2026', '', 'Bữa sáng', 'Cơm trắng', '1', 'có thể'],
        ],
      );
      expect(parsed.people.single.rows.single.status, ItemStatus.open);
      expect(parsed.people.single.rows.single.unplanned, isFalse);
      final issue = parsed.issues.single;
      expect(issue.reason, NutritionRowReason.unknownStatus);
      expect(issue.isWarning, isTrue);
      expect(issue.row, 4);
      expect(issue.sheet, '✏️ Thực đơn Người X');
    });

    test('a bad food row and a duplicate are reported, not imported', () {
      final parsed = _book(
        foods: [
          _rice,
          ['Món hỏng', 'bát', '100', 'abc', '1', '1', '1', 'Khác'],
          ['cơm TRẮNG', 'bát', '100', '100', '1', '1', '1', 'Khác'],
        ],
      );
      expect(parsed.foods, hasLength(1));
      expect(parsed.foods.single.food.kcalPer100g, 130);
      expect(
        [for (final i in parsed.issues) (i.row, i.reason)],
        [
          (5, NutritionRowReason.badFood),
          (6, NutritionRowReason.duplicateFood),
        ],
      );
      expect(parsed.invalidFoodNames, {'mon hong'});
    });

    test('a bad weight row is dropped with its reason', () {
      final parsed = _book(
        weights: [
          ['01/12/2026', '64.5'],
          ['08/12/2026', 'nặng'],
          ['32/12/2026', '63'],
          ['15/12/2026', '10'],
        ],
      );
      expect(parsed.people.single.weights, hasLength(1));
      expect(parsed.people.single.weights.single.row, 55);
      expect(
        [for (final i in parsed.issues) (i.row, i.reason)],
        [
          (56, NutritionRowReason.badWeight),
          (57, NutritionRowReason.badWeight),
          (58, NutritionRowReason.badWeight),
        ],
      );
    });

    test('a value in a formula column does not change the rows', () {
      List<List<String>> plan({required bool junk}) => [
        [
          '01/12/2026',
          '',
          'Bữa trưa',
          'Cơm trắng',
          '2',
          '✔ Đã ăn',
          if (junk) 'bát' else '',
          if (junk) '999' else '',
          '',
          '',
          if (junk) 'x' else '',
          if (junk) 'y' else '',
        ],
      ];
      final plain = _book(foods: [_rice], plan: plan(junk: false));
      final noisy = _book(foods: [_rice], plan: plan(junk: true));
      final a = plain.people.single.rows.single;
      final b = noisy.people.single.rows.single;
      expect(
        (b.day, b.meal, b.foodName, b.quantity, b.status, b.cooking, b.note),
        (a.day, a.meal, a.foodName, a.quantity, a.status, a.cooking, a.note),
      );
      expect(noisy.issues, isEmpty);
    });
  });
}
