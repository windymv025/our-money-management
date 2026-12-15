import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/nutrition/profile_rules.dart';

import 'nutrition_fixtures.dart';

void main() {
  group('profileValueInRange', () {
    test('the edges are inside, one step beyond is outside', () {
      const edges = <ProfileField, (double, double)>{
        ProfileField.age: (10, 100),
        ProfileField.height: (100, 250),
        ProfileField.startWeight: (20, 300),
        ProfileField.goalWeight: (20, 300),
        ProfileField.planWeeks: (1, 104),
        ProfileField.minKcal: (800, 3000),
        ProfileField.tolerance: (0, 50),
        ProfileField.protein: (0.5, 3),
        ProfileField.fat: (10, 50),
      };
      for (final MapEntry(key: field, value: (min, max)) in edges.entries) {
        expect(profileValueInRange(field, min), isTrue, reason: '$field min');
        expect(profileValueInRange(field, max), isTrue, reason: '$field max');
        expect(
          profileValueInRange(field, min - 0.5),
          isFalse,
          reason: '$field below',
        );
        expect(
          profileValueInRange(field, max + 0.5),
          isFalse,
          reason: '$field above',
        );
      }
    });

    test('age and plan weeks must be whole numbers', () {
      expect(profileValueInRange(ProfileField.age, 30.5), isFalse);
      expect(profileValueInRange(ProfileField.planWeeks, 12.5), isFalse);
      expect(profileValueInRange(ProfileField.height, 160.5), isTrue);
    });

    test('NaN, infinity and the name are never numbers', () {
      expect(profileValueInRange(ProfileField.age, double.nan), isFalse);
      expect(
        profileValueInRange(ProfileField.height, double.infinity),
        isFalse,
      );
      expect(profileValueInRange(ProfileField.name, 5), isFalse);
      expect(profileRangeOf(ProfileField.name), isNull);
    });
  });

  group('profileNameValid', () {
    test('needs 1 to 40 characters once trimmed', () {
      expect(profileNameValid(''), isFalse);
      expect(profileNameValid('   '), isFalse);
      expect(profileNameValid('A'), isTrue);
      expect(profileNameValid('  A  '), isTrue);
      expect(profileNameValid('a' * 40), isTrue);
      expect(profileNameValid('a' * 41), isFalse);
    });
  });

  group('profileIssues', () {
    test('a valid profile has none', () {
      expect(profileIssues(profile()), isEmpty);
      expect(profileIssues(profile(minKcalOverride: 1400)), isEmpty);
    });

    test('names every field out of range', () {
      final issues = profileIssues(
        profile(
          age: 5,
          heightCm: 90,
          startWeightKg: 10,
          goalWeightKg: 400,
          planWeeks: 0,
          minKcalOverride: 100,
          tolerancePct: 60,
          proteinGPerKg: 0.1,
          fatPct: 5,
        ),
      );
      expect(issues, {
        ProfileField.age,
        ProfileField.height,
        ProfileField.startWeight,
        ProfileField.goalWeight,
        ProfileField.planWeeks,
        ProfileField.minKcal,
        ProfileField.tolerance,
        ProfileField.protein,
        ProfileField.fat,
      });
    });

    test('a missing minimum is fine, the name is checked', () {
      expect(profileIssues(profile().copyWith(displayName: ' ')), {
        ProfileField.name,
      });
    });
  });
}
