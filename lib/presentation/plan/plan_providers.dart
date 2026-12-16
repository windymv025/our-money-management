import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'plan_providers.g.dart';

/// The Plan of the open household with its source and expiry (S23, S55):
/// Free while no household is open or the plan loads. Follows an expiry on
/// the device, without waiting for the server (Story 18.1, AD-33).
@riverpod
Stream<EffectivePlan> householdEffectivePlan(Ref ref) async* {
  final householdId = ref.watch(
    currentHouseholdIdProvider.select((id) => id.value),
  );
  if (householdId == null) {
    yield EffectivePlan.free;
    return;
  }
  yield* ref.watch(planReaderProvider).watchPlan(householdId);
}

/// The signed-in user's own Plan sources (gifts, codes, purchases): empty
/// while nobody is signed in or `plan_source_enabled` is off.
@riverpod
Stream<List<PlanEntitlement>> ownEntitlements(Ref ref) {
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null || !ref.watch(planSourceEnabledProvider)) {
    return Stream.value(const []);
  }
  return ref.watch(planEntitlementsRepositoryProvider).watchOwn(uid);
}
