// Reading the family's meal-planning workbook (Story 21.6, FR-78, AD-35): the
// sheets are found by name pattern, the columns by header text, and nothing
// about a person is hard-coded. Pure Dart over `readXlsx`; the format is
// described in `docs/nutrition-excel-format.md`. Formula cells are never read:
// only the input columns are.

import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';
import 'package:our_money/domain/nutrition/food_rules.dart';
import 'package:our_money/domain/nutrition/meal_item_use_cases.dart'
    show mealCookingMaxLength, mealNoteMaxLength;
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/profile_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart'
    show foldForSearch;

/// Why a file is not read at all.
enum NutritionFileProblem {
  /// It is not a readable `.xlsx` file.
  unreadable,

  /// It is a workbook, but has no food sheet and no meal plan sheet.
  notNutritionFile,
}

/// Why one row (or the profile block of a person) is not imported, or is
/// imported with a warning.
enum NutritionRowReason {
  /// The day is empty, not a date, or does not exist.
  badDate,

  /// The meal is none of Bữa sáng, trưa, phụ, tối.
  unknownMeal,

  /// The dish is in neither the file's food sheet nor the household's foods.
  unknownDish,

  /// The dish is in the food sheet, but that row is not valid.
  invalidDish,

  /// The quantity is not a number above 0.
  badQuantity,

  /// A food row has a missing or out-of-range value.
  badFood,

  /// A food row repeats the name of an earlier one.
  duplicateFood,

  /// A weight row has a bad day or weight.
  badWeight,

  /// The profile block lacks a value the app needs, or has a bad one.
  profileIncomplete,

  /// The status text is none of the known marks: the row is imported as open
  /// (a warning, not an error).
  unknownStatus,
}

/// One row (or block) that is not imported as it stands: the sheet, the row
/// number (1-based, as Excel shows it) and why. Never holds a value.
@immutable
final class NutritionRowIssue {
  /// Creates an issue.
  const new({required this.sheet, required this.row, required this.reason});

  /// The name of the sheet.
  final String sheet;

  /// The row in the sheet, from 1.
  final int row;

  /// Why.
  final NutritionRowReason reason;

  /// Whether the row is still imported (only an unknown status).
  bool get isWarning => reason == NutritionRowReason.unknownStatus;

  @override
  bool operator ==(Object other) =>
      other is NutritionRowIssue &&
      other.sheet == sheet &&
      other.row == row &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(sheet, row, reason);

  @override
  String toString() => 'NutritionRowIssue($row, ${reason.name})';
}

/// One row of the food sheet, valid.
@immutable
final class ParsedFood {
  /// Creates a food row.
  const new({required this.row, required this.food});

  /// The row in the sheet, from 1.
  final int row;

  /// The food; its `id` is empty, the plan gives it one.
  final NutritionFood food;

  @override
  String toString() => 'ParsedFood($row)';
}

/// One row of a meal plan sheet, with a valid day, meal and quantity.
@immutable
final class ParsedPlanRow {
  /// Creates a plan row.
  const new({
    required this.row,
    required this.day,
    required this.meal,
    required this.foodName,
    required this.quantity,
    required this.status,
    required this.unplanned,
    this.cooking,
    this.note,
  });

  /// The row in the sheet, from 1.
  final int row;

  /// The day.
  final CalendarDay day;

  /// The meal.
  final MealType meal;

  /// The dish as the file names it.
  final String foodName;

  /// The quantity in the unit of the food.
  final double quantity;

  /// Open, eaten or skipped.
  final ItemStatus status;

  /// Whether the row is an unplanned item (always eaten).
  final bool unplanned;

  /// How it is cooked.
  final String? cooking;

  /// A note.
  final String? note;

  @override
  String toString() => 'ParsedPlanRow($row)';
}

/// One weighing of the weight log, valid.
@immutable
final class ParsedWeightRow {
  /// Creates a weight row.
  const new({
    required this.row,
    required this.day,
    required this.weightKg,
    this.note,
  });

  /// The row in the sheet, from 1.
  final int row;

  /// The day.
  final CalendarDay day;

  /// The weight in kg.
  final double weightKg;

  /// A note.
  final String? note;

  @override
  String toString() => 'ParsedWeightRow($row)';
}

/// The profile block of a person's profile sheet. A field is `null` when the
/// file has none; [badRow] is the first row with a value that cannot be read.
@immutable
final class ParsedProfileData {
  /// Creates the block.
  const new({
    this.sex,
    this.age,
    this.heightCm,
    this.startWeightKg,
    this.activity,
    this.planStartOn,
    this.goalWeightKg,
    this.planWeeks,
    this.minKcalOverride,
    this.tolerancePct,
    this.proteinGPerKg,
    this.fatPct,
    this.badRow,
  });

  /// Sex.
  final NutritionSex? sex;

  /// Age in years.
  final int? age;

  /// Height in cm.
  final double? heightCm;

  /// Weight at the start in kg.
  final double? startWeightKg;

  /// Activity level.
  final NutritionActivity? activity;

  /// The start day of the plan.
  final CalendarDay? planStartOn;

  /// Goal weight in kg.
  final double? goalWeightKg;

  /// Planned length in weeks.
  final int? planWeeks;

  /// A typed minimum of kcal, or `null` for the default.
  final double? minKcalOverride;

  /// Tolerance in percent.
  final double? tolerancePct;

  /// Protein in grams per kg.
  final double? proteinGPerKg;

  /// Fat share of the energy in percent.
  final double? fatPct;

  /// The first row of the block with a value that cannot be read.
  final int? badRow;

  @override
  String toString() => 'ParsedProfileData()';
}

/// One person of the file: the meal plan sheet, and the profile sheet of the
/// same normalized name.
@immutable
final class ParsedPerson {
  /// Creates a person.
  const new({
    required this.key,
    required this.name,
    required this.planSheet,
    required this.rows,
    this.profileSheet,
    this.profile,
    this.weights = const [],
  });

  /// The normalized name: what pairs the two sheets, and the seed of the ID of
  /// a new profile.
  final String key;

  /// The name as the sheet gives it.
  final String name;

  /// The name of the meal plan sheet.
  final String planSheet;

  /// The name of the profile sheet, or `null` when the file has none.
  final String? profileSheet;

  /// The valid plan rows, in file order.
  final List<ParsedPlanRow> rows;

  /// The profile block, or `null` without a profile sheet.
  final ParsedProfileData? profile;

  /// The valid weighings, in file order.
  final List<ParsedWeightRow> weights;

  @override
  String toString() => 'ParsedPerson(${rows.length} rows)';
}

/// What the workbook holds.
@immutable
final class ParsedNutritionWorkbook {
  /// Creates the result.
  const new({
    required this.foodSheet,
    required this.foods,
    required this.invalidFoodNames,
    required this.people,
    required this.issues,
  });

  /// The name of the food sheet, or `null` when the file has none.
  final String? foodSheet;

  /// The valid foods, in file order.
  final List<ParsedFood> foods;

  /// The normalized names of food rows that cannot be read, so a plan row that
  /// uses one is told apart from one with an unknown dish.
  final Set<String> invalidFoodNames;

  /// The people, in file order.
  final List<ParsedPerson> people;

  /// Every row that is not imported as it stands, errors and warnings.
  final List<NutritionRowIssue> issues;

  @override
  String toString() =>
      'ParsedNutritionWorkbook(${foods.length} foods, ${people.length} people)';
}

/// The first row of the profile block, and the last (0-based).
const int _profileFirst = 2;
const int _profileLast = 48;

/// The weight log, 0-based rows 55 to 254.
const int _weightFirst = 54;
const int _weightLast = 253;

/// The header row (row 3) and the first data row (row 4), 0-based.
const int _headerRow = 2;
const int _dataFirst = 3;

/// Reads the workbook [bytes]. Never throws: a file that cannot be read gives
/// [NutritionFileProblem.unreadable].
Result<ParsedNutritionWorkbook, NutritionFileProblem> parseNutritionWorkbook(
  Uint8List bytes,
) {
  final List<XlsxSheet> sheets;
  try {
    sheets = readXlsx(bytes);
  } on Object {
    return const Err(NutritionFileProblem.unreadable);
  }
  try {
    return _parse(sheets);
  } on Object {
    return const Err(NutritionFileProblem.unreadable);
  }
}

typedef _Sheet = ({XlsxSheet sheet, String name});

Result<ParsedNutritionWorkbook, NutritionFileProblem> _parse(
  List<XlsxSheet> sheets,
) {
  XlsxSheet? foodSheet;
  final plans = <String, _Sheet>{};
  final profiles = <String, _Sheet>{};
  final order = <String>[];
  for (final sheet in sheets) {
    final tokens = _tokens(sheet.name);
    final folded = [for (final token in tokens) _fold(token)];
    if (folded.length >= 2 && folded[0] == 'thuc' && folded[1] == 'don') {
      final name = tokens.skip(2).join(' ');
      final key = _fold(name);
      if (key.isEmpty) continue;
      if (!plans.containsKey(key)) {
        plans[key] = (sheet: sheet, name: name);
        order.add(key);
      }
    } else if (folded.length >= 2 && folded[0] == 'ho' && folded[1] == 'so') {
      final name = tokens.skip(2).join(' ');
      final key = _fold(name);
      if (key.isEmpty) continue;
      profiles.putIfAbsent(key, () => (sheet: sheet, name: name));
    } else if (foodSheet == null && folded.join(' ').contains('thuc pham')) {
      foodSheet = sheet;
    }
  }
  if (foodSheet == null && plans.isEmpty) {
    return const Err(NutritionFileProblem.notNutritionFile);
  }
  final issues = <NutritionRowIssue>[];
  final foods = <ParsedFood>[];
  final badFoodNames = <String>{};
  if (foodSheet != null) {
    foods.addAll(_readFoods(foodSheet, issues, badFoodNames));
  }
  final people = <ParsedPerson>[];
  for (final key in order) {
    final plan = plans[key]!;
    final profile = profiles[key];
    final rows = _readPlan(plan.sheet, issues);
    ParsedProfileData? data;
    var weights = const <ParsedWeightRow>[];
    if (profile != null) {
      data = _readProfile(profile.sheet);
      weights = _readWeights(profile.sheet, issues);
    }
    people.add(
      ParsedPerson(
        key: key,
        name: plan.name,
        planSheet: plan.sheet.name,
        profileSheet: profile?.sheet.name,
        rows: rows,
        profile: data,
        weights: weights,
      ),
    );
  }
  return Ok(
    ParsedNutritionWorkbook(
      foodSheet: foodSheet?.name,
      foods: foods,
      invalidFoodNames: badFoodNames,
      people: people,
      issues: issues,
    ),
  );
}

/// [name] without the leading marks (the pencil), split on spaces.
List<String> _tokens(String name) => name
    .replaceFirst(RegExp(r'^[^\p{L}\p{N}]+', unicode: true), '')
    .split(RegExp(r'\s+'))
    .where((token) => token.isNotEmpty)
    .toList();

String _fold(String text) =>
    foldForSearch(text).text.trim().replaceAll(RegExp(r'\s+'), ' ');

/// A header folded and without leading marks (emoji, stars).
String _header(XlsxCell cell) => _fold(
  cell.value.replaceFirst(RegExp(r'^[^\p{L}\p{N}]+', unicode: true), ''),
);

XlsxCell _at(List<XlsxCell> row, int column) =>
    column >= 0 && column < row.length ? row[column] : XlsxCell.empty;

/// The column whose header satisfies [test], else [fallback].
int _column(
  List<XlsxCell> headers,
  bool Function(String header) test,
  int fallback,
) {
  for (var c = 0; c < headers.length; c++) {
    if (!headers[c].isBlank && test(_header(headers[c]))) return c;
  }
  return fallback;
}

String? _text(XlsxCell cell, [int? maxLength]) {
  final text = cell.value.trim();
  if (text.isEmpty) return null;
  // Over the Rules' length caps the whole batch would be refused, so cut.
  return maxLength != null && text.length > maxLength
      ? text.substring(0, maxLength)
      : text;
}

/// The longest weight note the Rules accept.
const int _weightNoteMaxLength = 200;

/// A number in [cell]: a number cell, or text with `.` or `,` as the decimal
/// mark. `null` when it is neither or not finite.
double? _number(XlsxCell cell) {
  if (cell.isBlank) return null;
  var text = cell.value.trim().replaceAll(RegExp(r'[\s ]'), '');
  if (cell.kind == XlsxCellKind.text && !text.contains('.')) {
    text = text.replaceAll(',', '.');
  }
  final value = double.tryParse(text);
  if (value == null || value.isNaN || value.isInfinite) return null;
  return value;
}

/// A protein, carb or fat number: an empty cell counts as 0, text that is not
/// a number as not valid.
double _macro(XlsxCell cell) =>
    cell.isBlank ? 0 : (_number(cell) ?? double.nan);

final DateTime _serialEpoch = DateTime.utc(1899, 12, 30);

CalendarDay? _day(XlsxCell cell) {
  if (cell.isBlank) return null;
  if (cell.kind == XlsxCellKind.number) {
    final serial = double.tryParse(cell.value.trim());
    if (serial == null || serial.isNaN || serial.isInfinite) return null;
    final days = serial.floor();
    // A date-styled cell is any day; a plain number must fall in the years
    // 2000 to 2100.
    final (lowest, highest) = cell.isDate ? (1, 2958465) : (36526, 73415);
    if (days < lowest || days > highest) return null;
    final moment = _serialEpoch.add(Duration(days: days));
    return CalendarDay(moment.year, moment.month, moment.day);
  }
  final match = RegExp(r'^(\d{1,4})[/\-.](\d{1,2})[/\-.](\d{1,4})$')
      .firstMatch(cell.value.trim());
  if (match == null) return null;
  final yearFirst = match.group(1)!.length == 4;
  if (!yearFirst && match.group(3)!.length != 4) return null;
  final year = int.parse(yearFirst ? match.group(1)! : match.group(3)!);
  final day = int.parse(yearFirst ? match.group(3)! : match.group(1)!);
  final month = int.parse(match.group(2)!);
  return CalendarDay.tryParse(
    '${year.toString().padLeft(4, '0')}-'
    '${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}',
  );
}

MealType? _meal(String text) => switch (_fold(text)) {
  'bua sang' => MealType.breakfast,
  'bua trua' => MealType.lunch,
  'bua phu' => MealType.snack,
  'bua toi' => MealType.dinner,
  _ => null,
};

List<ParsedFood> _readFoods(
  XlsxSheet sheet,
  List<NutritionRowIssue> issues,
  Set<String> badNames,
) {
  if (sheet.rows.length <= _dataFirst) return const [];
  final h = sheet.rows[_headerRow];
  final name = _column(h, (t) => t == 'ten', 0);
  final unit = _column(h, (t) => t == 'don vi', 1);
  final grams = _column(h, (t) => t.startsWith('gram'), 2);
  final kcal = _column(h, (t) => t.startsWith('kcal/100'), 3);
  final protein = _column(h, (t) => t.startsWith('protein'), 4);
  final carb = _column(h, (t) => t.startsWith('carb'), 5);
  final fat = _column(h, (t) => t.startsWith('fat'), 6);
  final group = _column(h, (t) => t == 'nhom', 7);
  final portion = _column(h, (t) => t.startsWith('khau phan'), 8);
  final note = _column(h, (t) => t == 'ghi chu', 10);
  final shortName = _column(h, (t) => t.contains('hien thi'), 11);
  final favorite = _column(h, (t) => t.contains('hay an'), 12);
  final sortOrder = _column(h, (t) => t.startsWith('thu tu'), 13);
  final shopping = _column(h, (t) => t.contains('di cho'), 14);
  final found = <ParsedFood>[];
  final seen = <String>{};
  for (var r = _dataFirst; r < sheet.rows.length; r++) {
    final row = sheet.rows[r];
    final foodName = _text(_at(row, name));
    if (foodName == null) continue;
    final unitText = _text(_at(row, unit));
    final unitIsGram = unitText != null && isGramUnit(unitText);
    final gramsValue = _number(_at(row, grams));
    final order = _number(_at(row, sortOrder));
    final shoppingText = _fold(_at(row, shopping).value);
    final food = NutritionFood(
      id: '',
      name: foodName,
      unit: unitText ?? '',
      gramsPerUnit: unitIsGram || gramsValue == null || gramsValue == 0
          ? 1
          : gramsValue,
      kcalPer100g: _number(_at(row, kcal)) ?? double.nan,
      proteinPer100g: _macro(_at(row, protein)),
      carbPer100g: _macro(_at(row, carb)),
      fatPer100g: _macro(_at(row, fat)),
      group: _text(_at(row, group)) ?? '',
      editedAt: DateTime.utc(1970),
      shortName: _text(_at(row, shortName)),
      portionG: _number(_at(row, portion)),
      favorite: _fold(_at(row, favorite).value) == 'x',
      sortOrder: order?.round(),
      shopping: shoppingText == 'khong'
          ? FoodShopping.readyMade
          : FoodShopping.cook,
      note: _text(_at(row, note)),
    );
    final key = normalizeFoodName(foodName);
    if (unitText == null || foodIssues(food).isNotEmpty) {
      issues.add(
        NutritionRowIssue(
          sheet: sheet.name,
          row: r + 1,
          reason: NutritionRowReason.badFood,
        ),
      );
      badNames.add(key);
      continue;
    }
    if (!seen.add(key)) {
      issues.add(
        NutritionRowIssue(
          sheet: sheet.name,
          row: r + 1,
          reason: NutritionRowReason.duplicateFood,
        ),
      );
      continue;
    }
    found.add(ParsedFood(row: r + 1, food: food));
  }
  return found;
}

List<ParsedPlanRow> _readPlan(XlsxSheet sheet, List<NutritionRowIssue> issues) {
  if (sheet.rows.length <= _dataFirst) return const [];
  final h = sheet.rows[_headerRow];
  final day = _column(h, (t) => t == 'ngay', 0);
  final meal = _column(h, (t) => t == 'bua', 2);
  final dish = _column(h, (t) => t == 'mon an', 3);
  final quantity = _column(h, (t) => t == 'so luong', 4);
  final status = _column(h, (t) => t == 'thuc te', 5);
  final cooking = _column(h, (t) => t == 'cach nau', 8);
  final note = _column(h, (t) => t == 'ghi chu', 9);
  final rows = <ParsedPlanRow>[];
  void problem(int r, NutritionRowReason reason) => issues.add(
    NutritionRowIssue(sheet: sheet.name, row: r + 1, reason: reason),
  );
  for (var r = _dataFirst; r < sheet.rows.length; r++) {
    final row = sheet.rows[r];
    final dayCell = _at(row, day);
    final dishText = _text(_at(row, dish));
    // A row with no day and no dish is empty for the importer.
    if (dayCell.isBlank && dishText == null) continue;
    final planDay = _day(dayCell);
    if (planDay == null) {
      problem(r, NutritionRowReason.badDate);
      continue;
    }
    final planMeal = _meal(_at(row, meal).value);
    if (planMeal == null) {
      problem(r, NutritionRowReason.unknownMeal);
      continue;
    }
    if (dishText == null) {
      problem(r, NutritionRowReason.unknownDish);
      continue;
    }
    final amount = _number(_at(row, quantity));
    if (amount == null || amount <= 0 || amount > 10000) {
      problem(r, NutritionRowReason.badQuantity);
      continue;
    }
    final mark = _at(row, status).value.trim();
    var itemStatus = ItemStatus.open;
    var unplanned = false;
    if (mark.startsWith('✔')) {
      itemStatus = ItemStatus.eaten;
    } else if (mark.startsWith('✖')) {
      itemStatus = ItemStatus.skipped;
    } else if (mark.startsWith('➕')) {
      itemStatus = ItemStatus.eaten;
      unplanned = true;
    } else if (mark.isNotEmpty) {
      problem(r, NutritionRowReason.unknownStatus);
    }
    rows.add(
      ParsedPlanRow(
        row: r + 1,
        day: planDay,
        meal: planMeal,
        foodName: dishText,
        quantity: amount,
        status: itemStatus,
        unplanned: unplanned,
        cooking: _text(_at(row, cooking), mealCookingMaxLength),
        note: _text(_at(row, note), mealNoteMaxLength),
      ),
    );
  }
  return rows;
}

/// The label of a profile row folded, without a unit in parentheses.
String _label(XlsxCell cell) => _fold(
  cell.value.replaceAll(RegExp(r'\([^)]*\)'), ' ').replaceAll(':', ' '),
);

NutritionActivity? _activity(String text) {
  final folded = _fold(text);
  if (folded.startsWith('it van dong')) return NutritionActivity.sedentary;
  if (folded.startsWith('van dong nhe')) return NutritionActivity.light;
  if (folded.startsWith('van dong vua')) return NutritionActivity.moderate;
  if (folded.startsWith('van dong nhieu')) return NutritionActivity.active;
  if (folded.startsWith('rat nhieu')) return NutritionActivity.veryActive;
  return null;
}

ParsedProfileData _readProfile(XlsxSheet sheet) {
  NutritionSex? sex;
  int? age;
  double? height;
  double? startWeight;
  NutritionActivity? activity;
  CalendarDay? startOn;
  double? goalWeight;
  int? weeks;
  double? minKcal;
  double? tolerance;
  double? protein;
  double? fat;
  int? badRow;
  final last = sheet.rows.length - 1 < _profileLast
      ? sheet.rows.length - 1
      : _profileLast;
  for (var r = _profileFirst; r <= last; r++) {
    final row = sheet.rows[r];
    final label = _label(_at(row, 1));
    final cell = _at(row, 2);
    if (label.isEmpty || cell.isBlank) continue;
    T? bad<T>() {
      badRow ??= r + 1;
      return null;
    }

    if (label.startsWith('gioi tinh')) {
      final value = _fold(cell.value);
      sex = value == 'nam'
          ? NutritionSex.male
          : value == 'nu'
          ? NutritionSex.female
          : bad();
    } else if (label.startsWith('tuoi')) {
      final value = _number(cell);
      age = value == null || value != value.roundToDouble()
          ? bad()
          : value.round();
    } else if (label.startsWith('chieu cao')) {
      height = _number(cell) ?? bad();
    } else if (label.startsWith('can nang hien tai')) {
      startWeight = _number(cell) ?? bad();
    } else if (label.startsWith('muc do van dong')) {
      activity = _activity(cell.value) ?? bad();
    } else if (label.startsWith('ngay bat dau')) {
      startOn = _day(cell) ?? bad();
    } else if (label.startsWith('can nang mo uoc')) {
      goalWeight = _number(cell) ?? bad();
    } else if (label.startsWith('thoi gian du kien')) {
      final value = _number(cell);
      weeks = value == null || value != value.roundToDouble()
          ? bad()
          : value.round();
    } else if (label.startsWith('muc calo toi thieu')) {
      minKcal = _number(cell) ?? bad();
    } else if (label.startsWith('dung sai')) {
      tolerance = _number(cell) ?? bad();
    } else if (label.startsWith('protein')) {
      protein = _number(cell) ?? bad();
    } else if (label.startsWith('chat beo')) {
      fat = _number(cell) ?? bad();
    }
  }
  return ParsedProfileData(
    sex: sex,
    age: age,
    heightCm: height,
    startWeightKg: startWeight,
    activity: activity,
    planStartOn: startOn,
    goalWeightKg: goalWeight,
    planWeeks: weeks,
    minKcalOverride: minKcal,
    tolerancePct: tolerance,
    proteinGPerKg: protein,
    fatPct: fat,
    badRow: badRow,
  );
}

List<ParsedWeightRow> _readWeights(
  XlsxSheet sheet,
  List<NutritionRowIssue> issues,
) {
  final found = <ParsedWeightRow>[];
  final last = sheet.rows.length - 1 < _weightLast
      ? sheet.rows.length - 1
      : _weightLast;
  for (var r = _weightFirst; r <= last; r++) {
    final row = sheet.rows[r];
    final dayCell = _at(row, 1);
    final weightCell = _at(row, 2);
    if (dayCell.isBlank && weightCell.isBlank) continue;
    final day = _day(dayCell);
    final weight = _number(weightCell);
    if (day == null ||
        weight == null ||
        !profileValueInRange(ProfileField.startWeight, weight)) {
      issues.add(
        NutritionRowIssue(
          sheet: sheet.name,
          row: r + 1,
          reason: NutritionRowReason.badWeight,
        ),
      );
      continue;
    }
    found.add(
      ParsedWeightRow(
        row: r + 1,
        day: day,
        weightKg: weight,
        note: _text(_at(row, 5), _weightNoteMaxLength),
      ),
    );
  }
  return found;
}
