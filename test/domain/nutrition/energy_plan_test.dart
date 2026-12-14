import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import 'nutrition_fixtures.dart';

const double _tolerance = 1e-6;

String _wire(Enum value) => switch (value) {
  PlanAssessment.goalNotBelowCurrent => 'goal_not_below_current',
  PlanAssessment.belowSafeMinimum => 'below_safe_minimum',
  PlanAssessment.deficitTooLarge => 'deficit_too_large',
  PlanAssessment.fasterThanOnePercent => 'faster_than_one_percent',
  PlanAssessment.reasonable => 'reasonable',
  DayStatus.noData => 'no_data',
  DayStatus.overTdee => 'over_tdee',
  DayStatus.overTarget => 'over_target',
  DayStatus.tooLow => 'too_low',
  DayStatus.onTarget => 'on_target',
  _ => value.name,
};

NutritionProfile _profileOf(Map<String, dynamic> input) => profile(
  sex: NutritionSex.fromWire(input['sex'])!,
  age: input['age'] as int,
  heightCm: (input['height_cm'] as num).toDouble(),
  startWeightKg: (input['start_weight_kg'] as num).toDouble(),
  activity: NutritionActivity.fromWire(input['activity'])!,
  planStartOn: CalendarDay.tryParse(input['plan_start_on'] as String),
  goalWeightKg: (input['goal_weight_kg'] as num).toDouble(),
  planWeeks: input['plan_weeks'] as int,
  minKcalOverride: (input['min_kcal_override'] as num?)?.toDouble(),
  tolerancePct: (input['tolerance_pct'] as num).toDouble(),
  proteinGPerKg: (input['protein_g_per_kg'] as num).toDouble(),
  fatPct: (input['fat_pct'] as num).toDouble(),
);

void main() {
  final file = File('test/fixtures/nutrition/energy_plan_vectors.json');
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final vectors = (json['vectors'] as List).cast<Map<String, dynamic>>();

  test('the vector file has at least 12 vectors with a note', () {
    expect(vectors.length, greaterThanOrEqualTo(12));
    for (final vector in vectors) {
      expect((vector['note'] as String).isNotEmpty, isTrue);
    }
    final assessments = {
      for (final vector in vectors) (vector['expected'] as Map)['assessment'],
    };
    expect(assessments, hasLength(PlanAssessment.values.length));
  });

  group('energyPlan vectors', () {
    for (final vector in vectors) {
      test(vector['name'] as String, () {
        final input = vector['input'] as Map<String, dynamic>;
        final expected = vector['expected'] as Map<String, dynamic>;
        final person = _profileOf(input);
        final plan = energyPlan(person);

        void near(String key, double actual) {
          expect(
            actual,
            closeTo((expected[key] as num).toDouble(), _tolerance),
            reason: key,
          );
        }

        near('min_kcal', plan.minKcal);
        near('bmr', plan.bmr);
        near('tdee', plan.tdee);
        near('bmi', plan.bmi);
        near('goal_bmi', plan.goalBmi);
        near('kg_to_lose', plan.kgToLose);
        near('total_deficit', plan.totalDeficit);
        near('days', plan.days.toDouble());
        near('deficit_per_day', plan.deficitPerDay);
        near('deficit_per_week', plan.deficitPerWeek);
        near('kg_per_week', plan.kgPerWeek);
        near('plan_kcal', plan.planKcal);
        near('daily_target', plan.dailyTarget);
        near('weekly_target', plan.weeklyTarget);
        near('applied_deficit', plan.appliedDeficit);
        near('min_weeks', plan.minWeeks.toDouble());
        near('protein_g', plan.proteinG);
        near('fat_g', plan.fatG);
        near('carb_g', plan.carbG);
        expect(_wire(plan.assessment), expected['assessment']);
        expect(plan.bmiLabel.name, expected['bmi_label']);
        expect(plan.expectedOn?.iso, expected['expected_on']);
        if (expected['weeks_if_on_target'] == null) {
          expect(plan.weeksIfOnTarget, isNull);
        } else {
          near('weeks_if_on_target', plan.weeksIfOnTarget!);
        }

        for (final row
            in (expected['plan_weights'] as List)
                .cast<Map<String, dynamic>>()) {
          expect(
            planWeightOn(
              plan,
              person,
              CalendarDay.tryParse(row['day'] as String)!,
            ),
            closeTo((row['weight_kg'] as num).toDouble(), _tolerance),
            reason: 'weight on ${row['day']}',
          );
        }
        for (final row
            in (expected['day_statuses'] as List)
                .cast<Map<String, dynamic>>()) {
          expect(
            _wire(dayStatus((row['actual_kcal'] as num).toDouble(), plan)),
            row['status'],
            reason: 'status at ${row['actual_kcal']} kcal',
          );
        }
      });
    }
  });

  group('energyPlan', () {
    test('BMI labels change at 18.5, 23, 25 and 30', () {
      expect(bmiLabelOf(18.49), BmiLabel.underweight);
      expect(bmiLabelOf(18.5), BmiLabel.normal);
      expect(bmiLabelOf(22.99), BmiLabel.normal);
      expect(bmiLabelOf(23), BmiLabel.overweight);
      expect(bmiLabelOf(24.99), BmiLabel.overweight);
      expect(bmiLabelOf(25), BmiLabel.obese1);
      expect(bmiLabelOf(29.99), BmiLabel.obese1);
      expect(bmiLabelOf(30), BmiLabel.obese2);
    });

    test('a goal at or above the start weight has no deficit or date', () {
      final plan = energyPlan(profile(goalWeightKg: 70, startWeightKg: 65));
      expect(plan.totalDeficit, 0);
      expect(plan.expectedOn, isNull);
      expect(plan.dailyTarget, plan.tdee);
      expect(plan.assessment, PlanAssessment.goalNotBelowCurrent);
    });

    test('zero weeks does not divide by zero', () {
      final plan = energyPlan(profile(planWeeks: 0));
      expect(plan.days, 0);
      expect(plan.deficitPerDay, 0);
      expect(plan.kgPerWeek, 0);
    });
  });

  group('dayStatus', () {
    final plan = energyPlan(profile());

    test('follows the five rules in order', () {
      expect(dayStatus(0, plan), DayStatus.noData);
      expect(dayStatus(plan.tdee + 1, plan), DayStatus.overTdee);
      expect(dayStatus(plan.tdee, plan), isNot(DayStatus.overTdee));
      expect(
        dayStatus(plan.dailyTarget * (1 + plan.tolerancePct / 100) + 1, plan),
        DayStatus.overTarget,
      );
      expect(dayStatus(plan.minKcal - 1, plan), DayStatus.tooLow);
      expect(dayStatus(plan.dailyTarget, plan), DayStatus.onTarget);
    });
  });

  group('planWeekOf', () {
    final person = profile(planStartOn: CalendarDay(2026, 12, 1));

    test('week 1 starts on the plan start day', () {
      final week = planWeekOf(person, CalendarDay(2026, 12, 1))!;
      expect(week.number, 1);
      expect(week.start, CalendarDay(2026, 12, 1));
      expect(week.end, CalendarDay(2026, 12, 7));
    });

    test('week n starts at start + 7 (n - 1)', () {
      expect(planWeekOf(person, CalendarDay(2026, 12, 7))!.number, 1);
      final week = planWeekOf(person, CalendarDay(2026, 12, 25))!;
      expect(week.number, 4);
      expect(week.start, CalendarDay(2026, 12, 22));
    });

    test('a day before the start is in no week', () {
      expect(planWeekOf(person, CalendarDay(2026, 11, 30)), isNull);
    });
  });
}
