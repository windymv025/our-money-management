import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_ports.dart';

/// The plan reader used while Remote Config `plan_source_enabled` is off
/// (the default): every household is on the Free plan, as before Story 18.1.
class FreeHouseholdPlanReader implements PlanReader {
  /// Creates the adapter.
  const new();

  @override
  Stream<HouseholdPlanTier> watch(String householdId) =>
      Stream.value(HouseholdPlanTier.free);

  @override
  Stream<EffectivePlan> watchPlan(String householdId) =>
      Stream.value(EffectivePlan.free);
}
