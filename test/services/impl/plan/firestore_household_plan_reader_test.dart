import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:our_money/domain/plan/plan_ports.dart';
import 'package:our_money/services/impl/plan/firestore_household_plan_reader.dart';
import 'package:our_money/services/impl/plan/free_household_plan.dart';

Map<String, Object?> _source(
  String source,
  String tier,
  DateTime? expiresAt, {
  String owner = 'u1',
}) => {
  'source': source,
  'tier': tier,
  'owner_uid': owner,
  'expires_at': expiresAt == null ? null : Timestamp.fromDate(expiresAt),
};

void main() {
  final now = DateTime.utc(2027, 1, 10);

  group('planSummaryFromData', () {
    test('no document is Free', () {
      expect(planSummaryFromData(null), HouseholdPlanSummary.none);
      expect(planSummaryFromData(const {}).at(now), EffectivePlan.free);
    });

    test('reads the sources and runs effectivePlan over them', () {
      final summary = planSummaryFromData({
        'tier': 'premium',
        'sources': [
          _source('promo', 'premium', DateTime.utc(2027, 2)),
          _source('store', 'ai_ultra_plus', DateTime.utc(2027, 6)),
        ],
      });

      expect(summary.sources, hasLength(2));
      expect(
        summary.at(now),
        EffectivePlan(
          tier: PlanTier.aiUltraPlus,
          source: PlanSourceKind.store,
          expiresAt: DateTime.utc(2027, 6),
        ),
      );
    });

    test('an expiry that passed since the server wrote it gives Free', () {
      final summary = planSummaryFromData({
        'sources': [_source('grant', 'premium', DateTime.utc(2027, 1, 9))],
      });

      expect(summary.at(now), EffectivePlan.free);
    });

    test('a lifetime source has no expiry', () {
      final summary = planSummaryFromData({
        'sources': [_source('grant', 'premium', null)],
      });

      expect(summary.at(now).source, PlanSourceKind.grant);
      expect(summary.at(now).expiresAt, isNull);
    });

    test('a source that is not well formed never gives a paid plan', () {
      final summary = planSummaryFromData({
        'sources': [
          'x',
          _source('gold', 'premium', null),
          _source('grant', 'free', null),
          _source('grant', 'diamond', null),
          {'source': 'grant', 'tier': 'premium', 'expires_at': 'tomorrow'},
        ],
      });

      expect(summary.sources, isEmpty);
      expect(planSummaryFromData({'sources': 'x'}), HouseholdPlanSummary.none);
    });
  });

  group('planDetails', () {
    test('Free and paid tiers map to the announcement tiers', () {
      expect(householdPlanTierOf(EffectivePlan.free), HouseholdPlanTier.free);
      expect(
        householdPlanTierOf(const EffectivePlan(tier: PlanTier.premium)),
        HouseholdPlanTier.paid,
      );
    });

    test('the Free reader answers Free for every household', () async {
      const reader = FreeHouseholdPlanReader();

      expect(await reader.watch('h1').first, HouseholdPlanTier.free);
      expect(await reader.watchPlan('h1').first, EffectivePlan.free);
    });
  });
}
