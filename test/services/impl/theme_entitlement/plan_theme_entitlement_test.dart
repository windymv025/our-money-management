import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_ports.dart';
import 'package:our_money/services/impl/theme_entitlement/plan_theme_entitlement.dart';

class _Reader implements PlanReader {
  final Map<String, StreamController<EffectivePlan>> controllers = {};

  StreamController<EffectivePlan> of(String id) =>
      controllers.putIfAbsent(id, StreamController<EffectivePlan>.broadcast);

  @override
  Stream<EffectivePlan> watchPlan(String householdId) => of(householdId).stream;

  @override
  Stream<HouseholdPlanTier> watch(String householdId) =>
      watchPlan(householdId).map(householdPlanTierOf);
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  const premium = EffectivePlan(
    tier: PlanTier.premium,
    source: PlanSourceKind.grant,
  );

  test('the paid themes follow the plan of the open household', () async {
    final reader = _Reader();
    final ids = StreamController<String?>.broadcast();
    final entitlement = PlanThemeEntitlement(reader, () async* {
      yield 'h1';
      yield* ids.stream;
    });
    final values = <bool>[];
    final subscription = entitlement.watchPaidThemes().listen(values.add);
    await _settle();

    reader.of('h1').add(EffectivePlan.free);
    await _settle();
    reader.of('h1').add(premium);
    await _settle();
    // The plan expires on the device: locked again at once.
    reader.of('h1').add(EffectivePlan.free);
    await _settle();

    expect(values, [false, true, false]);
    await subscription.cancel();
  });

  test('another household has its own plan, and none is Free', () async {
    final reader = _Reader();
    final ids = StreamController<String?>.broadcast();
    final entitlement = PlanThemeEntitlement(reader, () async* {
      yield 'h1';
      yield* ids.stream;
    });
    final values = <bool>[];
    final subscription = entitlement.watchPaidThemes().listen(values.add);
    await _settle();
    reader.of('h1').add(premium);
    await _settle();

    ids.add('h2');
    await _settle();
    reader.of('h2').add(EffectivePlan.free);
    await _settle();
    ids.add(null);
    await _settle();

    expect(values, [true, false]);
    await subscription.cancel();
    // Nothing of the old household reaches a new listener.
    expect(reader.of('h1').hasListener, isFalse);
  });
}
