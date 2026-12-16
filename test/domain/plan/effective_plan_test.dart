import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/plan/effective_plan.dart';

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

PlanSource _sourceOf(Map<String, Object?> json) => PlanSource(
  kind: PlanSourceKind.fromKey(json['source'])!,
  tier: PlanTier.fromKey(json['tier'])!,
  startsAt: _date(json['starts_at']),
  expiresAt: _date(json['expires_at']),
  revokedAt: _date(json['revoked_at']),
  ownerActive: json['owner_active']! as bool,
);

void main() {
  final fixture = jsonDecode(
    File('test/fixtures/effective_plan_cases.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final cases = (fixture['cases']! as List<Object?>)
      .cast<Map<String, Object?>>();

  test('the fixture has cases', () {
    expect(cases.length, greaterThanOrEqualTo(10));
  });

  group('effectivePlan over the shared cases', () {
    for (final testCase in cases) {
      test(testCase['name']! as String, () {
        final sources = (testCase['sources']! as List<Object?>)
            .cast<Map<String, Object?>>()
            .map(_sourceOf);
        final expected = testCase['expected']! as Map<String, Object?>;

        final plan = effectivePlan(sources, _date(testCase['now'])!);

        expect(plan.tier, PlanTier.fromKey(expected['tier']));
        expect(plan.source, PlanSourceKind.fromKey(expected['source']));
        expect(plan.expiresAt, _date(expected['expires_at']));
      });
    }
  });

  test('keys round-trip and unknown keys give null', () {
    for (final tier in PlanTier.values) {
      expect(PlanTier.fromKey(tier.key), tier);
    }
    for (final kind in PlanSourceKind.values) {
      expect(PlanSourceKind.fromKey(kind.key), kind);
    }
    expect(PlanTier.fromKey('gold'), isNull);
    expect(PlanSourceKind.fromKey(null), isNull);
  });

  test('Free is not paid and any tier above it is', () {
    expect(EffectivePlan.free.isPaid, isFalse);
    expect(const EffectivePlan(tier: PlanTier.premium).isPaid, isTrue);
  });
}
