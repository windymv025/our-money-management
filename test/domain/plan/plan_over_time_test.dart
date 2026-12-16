import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:our_money/domain/plan/plan_ports.dart';

HouseholdPlanSummary _summary(List<PlanSource> sources) =>
    HouseholdPlanSummary(sources: sources);

void main() {
  test('emits the plan at once and again when its source expires', () {
    fakeAsync((async) {
      final start = DateTime.utc(2027, 1, 10);
      final plans = <EffectivePlan>[];
      final controller = StreamController<HouseholdPlanSummary>();
      planOverTime(
        controller.stream,
        clock: () => start.add(async.elapsed),
      ).listen(plans.add);

      controller.add(
        _summary([
          PlanSource(
            kind: PlanSourceKind.grant,
            tier: PlanTier.premium,
            expiresAt: start.add(const Duration(hours: 2)),
          ),
        ]),
      );
      async.flushMicrotasks();
      expect(plans.map((p) => p.tier), [PlanTier.premium]);

      async.elapse(const Duration(hours: 1, minutes: 59));
      expect(plans, hasLength(1));

      // The expiry takes effect when it comes, with no new summary.
      async.elapse(const Duration(minutes: 1));
      expect(plans.map((p) => p.tier), [PlanTier.premium, PlanTier.free]);
    });
  });

  test('the next expiry is the nearest, and equal plans are not repeated', () {
    fakeAsync((async) {
      final start = DateTime.utc(2027, 1, 10);
      final plans = <EffectivePlan>[];
      final controller = StreamController<HouseholdPlanSummary>();
      planOverTime(
        controller.stream,
        clock: () => start.add(async.elapsed),
      ).listen(plans.add);

      controller.add(
        _summary([
          PlanSource(
            kind: PlanSourceKind.promo,
            tier: PlanTier.premium,
            expiresAt: start.add(const Duration(days: 1)),
          ),
          PlanSource(
            kind: PlanSourceKind.store,
            tier: PlanTier.premium,
            expiresAt: start.add(const Duration(days: 30)),
          ),
        ]),
      );
      // The nearer source ends, but the other gives the same tier later:
      // the plan stays what it was, so nothing new is emitted.
      async
        ..flushMicrotasks()
        ..elapse(const Duration(days: 1, minutes: 1));
      expect(plans.map((p) => p.source), [PlanSourceKind.store]);

      async.elapse(const Duration(days: 30));
      expect(plans.last, EffectivePlan.free);
    });
  });

  test('a new summary replaces the old timer', () {
    fakeAsync((async) {
      final start = DateTime.utc(2027, 1, 10);
      final plans = <EffectivePlan>[];
      final controller = StreamController<HouseholdPlanSummary>();
      planOverTime(
        controller.stream,
        clock: () => start.add(async.elapsed),
      ).listen(plans.add);

      controller.add(
        _summary([
          PlanSource(
            kind: PlanSourceKind.grant,
            tier: PlanTier.premium,
            expiresAt: start.add(const Duration(hours: 1)),
          ),
        ]),
      );
      async.flushMicrotasks();
      controller.add(
        _summary([
          const PlanSource(kind: PlanSourceKind.grant, tier: PlanTier.premium),
        ]),
      );
      async
        ..flushMicrotasks()
        ..elapse(const Duration(hours: 3));

      expect(plans.map((p) => p.tier), [PlanTier.premium, PlanTier.premium]);
      expect(plans.last.expiresAt, isNull);
    });
  });

  test('cancelling stops the timer and the source', () {
    fakeAsync((async) {
      final start = DateTime.utc(2027, 1, 10);
      final controller = StreamController<HouseholdPlanSummary>();
      final subscription = planOverTime(
        controller.stream,
        clock: () => start.add(async.elapsed),
      ).listen((_) {});
      controller.add(
        _summary([
          PlanSource(
            kind: PlanSourceKind.grant,
            tier: PlanTier.premium,
            expiresAt: start.add(const Duration(hours: 1)),
          ),
        ]),
      );
      async.flushMicrotasks();

      unawaited(subscription.cancel());
      async.flushMicrotasks();

      expect(async.pendingTimers, isEmpty);
      expect(controller.hasListener, isFalse);
    });
  });
}
