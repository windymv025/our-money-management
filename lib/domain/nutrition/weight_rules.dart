import 'package:meta/meta.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The lowest weight a weigh-in accepts, in kg (FR-77).
const double weightKgMin = 20;

/// The highest weight a weigh-in accepts, in kg (FR-77).
const double weightKgMax = 300;

/// The longest note of a weigh-in.
const int weightNoteMaxLength = 200;

/// How far above the plan a weight may be and still count as on track, in kg.
const double weightPlanTolerance = 0.2;

/// Whether [kg] is a weight a weigh-in accepts: from [weightKgMin] to
/// [weightKgMax].
bool weightKgValid(double kg) =>
    kg.isFinite && kg >= weightKgMin && kg <= weightKgMax;

/// [kg] to one decimal, the precision of a scale.
double roundWeightKg(double kg) => kg.isFinite ? (kg * 10).round() / 10 : kg;

/// How a weight stands against the plan line.
@immutable
final class WeightVsPlan {
  /// Creates the comparison. Use [weightVsPlan].
  const new({required this.planKg, required this.behindKg});

  /// The planned weight on the day, in kg.
  final double planKg;

  /// Actual minus planned, in kg; negative when ahead of the plan.
  final double behindKg;

  /// Whether the weight is on the plan or ahead of it (at most
  /// [weightPlanTolerance] above it).
  bool get onTrack =>
      (behindKg * 10).round() / 10 <= weightPlanTolerance + 1e-9;

  @override
  bool operator ==(Object other) =>
      other is WeightVsPlan &&
      other.planKg == planKg &&
      other.behindKg == behindKg;

  @override
  int get hashCode => Object.hash(planKg, behindKg);
}

/// How [actualKg] on [day] compares with the plan of [profile], or `null`
/// when the profile does not lose weight (no plan line, FR-77) or [day] is
/// before the start of the plan (a weigh-in of an older stretch).
WeightVsPlan? weightVsPlan(
  EnergyPlan plan,
  NutritionProfile profile,
  CalendarDay day,
  double actualKg,
) {
  if (plan.expectedOn == null || day.isBefore(profile.planStartOn)) {
    return null;
  }
  final planKg = planWeightOn(plan, profile, day);
  return WeightVsPlan(planKg: planKg, behindKg: actualKg - planKg);
}

/// One line of the weight log.
@immutable
final class WeightLogRow {
  /// Creates a row.
  const new({required this.entry, required this.vsPlan});

  /// The weigh-in.
  final WeightEntry entry;

  /// How it stands against the plan, or `null` with no plan line.
  final WeightVsPlan? vsPlan;

  @override
  bool operator ==(Object other) =>
      other is WeightLogRow && other.entry == entry && other.vsPlan == vsPlan;

  @override
  int get hashCode => Object.hash(entry, vsPlan);
}

int _byDayThenEdit(WeightEntry a, WeightEntry b) {
  final byDay = a.occurredOn.compareTo(b.occurredOn);
  return byDay != 0 ? byDay : a.editedAt.compareTo(b.editedAt);
}

List<WeightEntry> _liveOf(Iterable<WeightEntry> weights, String profileId) => [
  for (final entry in weights)
    if (entry.profileId == profileId && entry.deletedAt == null) entry,
]..sort(_byDayThenEdit);

/// The log of [profile]: live weigh-ins, newest first, each with its
/// comparison with the plan (`null` when [plan] has no plan line).
List<WeightLogRow> weightLogRows(
  Iterable<WeightEntry> weights,
  NutritionProfile profile,
  EnergyPlan plan,
) => [
  for (final entry in _liveOf(weights, profile.id).reversed)
    WeightLogRow(
      entry: entry,
      vsPlan: weightVsPlan(plan, profile, entry.occurredOn, entry.weightKg),
    ),
];

/// A weight on a day, a point of the chart.
typedef WeightPoint = ({CalendarDay day, double kg});

/// What the weight chart draws; computed here, never in `paint`.
@immutable
final class WeightChartData {
  /// Creates the data. Use [weightChartData].
  const new({
    required this.actual,
    required this.plan,
    required this.goalKg,
    required this.firstDay,
    required this.lastDay,
    required this.minKg,
    required this.maxKg,
  });

  /// The weigh-ins, oldest first.
  final List<WeightPoint> actual;

  /// The plan line, oldest first; empty with no plan line.
  final List<WeightPoint> plan;

  /// The goal weight (the dashed line), or `null` with no plan line.
  final double? goalKg;

  /// The first day of the x axis.
  final CalendarDay firstDay;

  /// The last day of the x axis.
  final CalendarDay lastDay;

  /// The lowest weight drawn.
  final double minKg;

  /// The highest weight drawn.
  final double maxKg;

  @override
  bool operator ==(Object other) =>
      other is WeightChartData &&
      other.goalKg == goalKg &&
      other.firstDay == firstDay &&
      other.lastDay == lastDay &&
      other.minKg == minKg &&
      other.maxKg == maxKg &&
      _same(other.actual, actual) &&
      _same(other.plan, plan);

  @override
  int get hashCode => Object.hash(
    goalKg,
    firstDay,
    lastDay,
    minKg,
    maxKg,
    actual.length,
    plan.length,
  );

  static bool _same(List<WeightPoint> a, List<WeightPoint> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The chart data of [profile], or `null` when it has no weigh-in. The plan
/// line runs over the span of the weigh-ins and the plan (start to expected
/// day), given at its bends only.
WeightChartData? weightChartData(
  Iterable<WeightEntry> weights,
  NutritionProfile profile,
  EnergyPlan plan,
) {
  final live = _liveOf(weights, profile.id);
  if (live.isEmpty) return null;
  final actual = [
    for (final entry in live) (day: entry.occurredOn, kg: entry.weightKg),
  ];
  final expectedOn = plan.expectedOn;
  var first = actual.first.day;
  var last = actual.last.day;
  final planPoints = <WeightPoint>[];
  double? goal;
  if (expectedOn != null) {
    goal = profile.goalWeightKg;
    if (profile.planStartOn.isBefore(first)) first = profile.planStartOn;
    if (expectedOn.isAfter(last)) last = expectedOn;
    final days = <CalendarDay>{first, last};
    if (!profile.planStartOn.isBefore(first) &&
        !profile.planStartOn.isAfter(last)) {
      days.add(profile.planStartOn);
    }
    if (!expectedOn.isAfter(last)) days.add(expectedOn);
    final sorted = days.toList()..sort((a, b) => a.compareTo(b));
    for (final day in sorted) {
      planPoints.add((day: day, kg: planWeightOn(plan, profile, day)));
    }
  }
  final all = [
    for (final point in actual) point.kg,
    for (final point in planPoints) point.kg,
    ?goal,
  ];
  var low = all.reduce((a, b) => a < b ? a : b);
  var high = all.reduce((a, b) => a > b ? a : b);
  if (high - low < 1) {
    low -= 0.5;
    high += 0.5;
  }
  return WeightChartData(
    actual: actual,
    plan: planPoints,
    goalKg: goal,
    firstDay: first,
    lastDay: last,
    minKg: low,
    maxKg: high,
  );
}
