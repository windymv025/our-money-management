import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/period/calendar_day.dart';

final DateTime _edited = DateTime.utc(2026, 12);

/// A made-up profile; every field can be changed.
NutritionProfile profile({
  String id = 'p1',
  NutritionSex sex = NutritionSex.female,
  int age = 30,
  double heightCm = 160,
  double startWeightKg = 65,
  NutritionActivity activity = NutritionActivity.moderate,
  CalendarDay? planStartOn,
  double goalWeightKg = 60,
  int planWeeks = 10,
  double? minKcalOverride,
  double tolerancePct = 10,
  double proteinGPerKg = 1.6,
  double fatPct = 25,
  DateTime? deletedAt,
}) => NutritionProfile(
  id: id,
  displayName: 'Người A',
  sex: sex,
  age: age,
  heightCm: heightCm,
  startWeightKg: startWeightKg,
  activity: activity,
  planStartOn: planStartOn ?? CalendarDay(2026, 12, 1),
  goalWeightKg: goalWeightKg,
  planWeeks: planWeeks,
  minKcalOverride: minKcalOverride,
  tolerancePct: tolerancePct,
  proteinGPerKg: proteinGPerKg,
  fatPct: fatPct,
  consentId: 'c1',
  editedAt: _edited,
  deletedAt: deletedAt,
);

/// A made-up food of 200 kcal, 10 g protein, 20 g carb, 8 g fat per 100 g.
NutritionFood food({
  String id = 'f1',
  String unit = 'bát',
  double gramsPerUnit = 150,
  DateTime? deletedAt,
}) => NutritionFood(
  id: id,
  name: 'Món thử',
  unit: unit,
  gramsPerUnit: gramsPerUnit,
  kcalPer100g: 200,
  proteinPer100g: 10,
  carbPer100g: 20,
  fatPer100g: 8,
  group: 'Tinh bột',
  editedAt: _edited,
  deletedAt: deletedAt,
);

/// A made-up meal plan item.
MealPlanItem item({
  String id = 'i1',
  String profileId = 'p1',
  CalendarDay? occurredOn,
  String foodId = 'f1',
  double quantity = 1,
  ItemStatus status = ItemStatus.open,
  bool unplanned = false,
  DateTime? deletedAt,
}) => MealPlanItem(
  id: id,
  profileId: profileId,
  occurredOn: occurredOn ?? CalendarDay(2026, 12, 1),
  meal: MealType.lunch,
  foodId: foodId,
  quantity: quantity,
  editedAt: _edited,
  status: status,
  unplanned: unplanned,
  deletedAt: deletedAt,
);
