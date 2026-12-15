import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/nutrition/weight_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import 'nutrition_fixtures.dart' as fixtures;

WeightEntry _entry(
  String id,
  CalendarDay day,
  double kg, {
  String profileId = 'p1',
  DateTime? deletedAt,
}) => WeightEntry(
  id: id,
  profileId: profileId,
  occurredOn: day,
  weightKg: kg,
  editedAt: DateTime.utc(2026, 12),
  deletedAt: deletedAt,
);

void main() {
  final profile = fixtures.profile();
  final plan = energyPlan(profile);
  final start = profile.planStartOn;

  test('the weight range is 20 to 300 kg', () {
    expect(weightKgValid(19.9), isFalse);
    expect(weightKgValid(20), isTrue);
    expect(weightKgValid(300), isTrue);
    expect(weightKgValid(300.1), isFalse);
    expect(weightKgValid(double.nan), isFalse);
  });

  test('a weight rounds to one decimal', () {
    expect(roundWeightKg(64.26), 64.3);
    expect(roundWeightKg(64.24), 64.2);
  });

  group('weightVsPlan', () {
    test('is on track at the plan weight and up to 0.2 kg above', () {
      final day = start.addDays(14);
      final planKg = planWeightOn(plan, profile, day);
      final at = weightVsPlan(plan, profile, day, planKg)!;
      expect(at.onTrack, isTrue);
      expect(at.planKg, planKg);
      expect(weightVsPlan(plan, profile, day, planKg + 0.2)!.onTrack, isTrue);
    });

    test('is ahead when below the plan', () {
      final day = start.addDays(14);
      final planKg = planWeightOn(plan, profile, day);
      final vs = weightVsPlan(plan, profile, day, planKg - 1)!;
      expect(vs.onTrack, isTrue);
      expect(vs.behindKg, closeTo(-1, 1e-9));
    });

    test('is behind when more than 0.2 kg above the plan', () {
      final day = start.addDays(14);
      final planKg = planWeightOn(plan, profile, day);
      final vs = weightVsPlan(plan, profile, day, planKg + 0.5)!;
      expect(vs.onTrack, isFalse);
      expect(vs.behindKg, closeTo(0.5, 1e-9));
    });

    test('rounds the gap to one decimal for the 0.2 kg limit', () {
      final day = start.addDays(14);
      final planKg = planWeightOn(plan, profile, day);
      expect(weightVsPlan(plan, profile, day, planKg + 0.204)!.onTrack, isTrue);
      final behind = weightVsPlan(plan, profile, day, planKg + 0.25)!;
      expect(behind.onTrack, isFalse);
      expect(roundWeightKg(behind.behindKg), 0.3);
    });

    test('is null before the start of the plan', () {
      expect(weightVsPlan(plan, profile, start.addDays(-1), 66), isNull);
      final rows = weightLogRows(
        [_entry('old', start.addDays(-3), 66), _entry('a', start, 65)],
        profile,
        plan,
      );
      expect(rows.last.entry.id, 'old');
      expect(rows.last.vsPlan, isNull);
      final data = weightChartData(
        [_entry('old', start.addDays(-3), 66)],
        profile,
        plan,
      )!;
      expect(data.actual, hasLength(1));
    });

    test('is null for a profile that does not lose weight', () {
      final keep = fixtures.profile(goalWeightKg: 65);
      expect(weightVsPlan(energyPlan(keep), keep, start, 65), isNull);
    });
  });

  group('weightLogRows', () {
    test('lists the live entries of the profile, newest first', () {
      final rows = weightLogRows(
        [
          _entry('a', start, 65),
          _entry('b', start.addDays(7), 64.5),
          _entry('c', start.addDays(3), 64.8, profileId: 'p2'),
          _entry('d', start.addDays(9), 64, deletedAt: DateTime.utc(2026, 12)),
        ],
        profile,
        plan,
      );
      expect([for (final row in rows) row.entry.id], ['b', 'a']);
      expect(rows.first.vsPlan, isNotNull);
    });

    test('has no comparison without a plan line', () {
      final keep = fixtures.profile(goalWeightKg: 65);
      final rows = weightLogRows(
        [_entry('a', start, 65)],
        keep,
        energyPlan(keep),
      );
      expect(rows.single.vsPlan, isNull);
    });
  });

  group('weightChartData', () {
    test('is null with no weigh-in', () {
      expect(weightChartData(const [], profile, plan), isNull);
    });

    test('holds the points, the plan line and the goal', () {
      final data = weightChartData(
        [_entry('b', start.addDays(7), 64.5), _entry('a', start, 65)],
        profile,
        plan,
      )!;
      expect(data.actual.map((p) => p.kg), [65, 64.5]);
      expect(data.goalKg, 60);
      expect(data.plan.first.day, start);
      expect(data.plan.last.day, plan.expectedOn);
      expect(data.plan.first.kg, 65);
      expect(data.lastDay, plan.expectedOn);
      expect(data.minKg, lessThanOrEqualTo(60));
      expect(data.maxKg, greaterThanOrEqualTo(65));
    });

    test('has no plan line or goal for a profile that does not lose', () {
      final keep = fixtures.profile(goalWeightKg: 65);
      final data = weightChartData(
        [_entry('a', start, 65)],
        keep,
        energyPlan(keep),
      )!;
      expect(data.plan, isEmpty);
      expect(data.goalKg, isNull);
      expect(data.maxKg - data.minKg, greaterThanOrEqualTo(1));
    });

    test('stretches the axis over weigh-ins after the expected day', () {
      final late = plan.expectedOn!.addDays(30);
      final data = weightChartData([_entry('a', late, 60)], profile, plan)!;
      expect(data.lastDay, late);
      expect(data.plan.last.day, late);
    });
  });
}
