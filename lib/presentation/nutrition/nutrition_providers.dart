import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/data/memory/memory_nutrition_seen_store.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionState;
import 'package:our_money/domain/nutrition/nutrition_seen_store.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart'
    show nutritionRestoreWindow;
import 'package:our_money/domain/nutrition/profile_use_cases.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'nutrition_providers.g.dart';

/// The tabs of the Ăn uống frame (UX-DR511), in order.
enum MealsTab {
  /// Hôm nay.
  today,

  /// Đi chợ.
  shopping,

  /// Cá nhân.
  me;

  /// The route of the tab.
  String get path => switch (this) {
    today => AppRoutes.meals,
    shopping => AppRoutes.mealsShopping,
    me => AppRoutes.mealsMe,
  };
}

/// The tab the member last had open in this session; the hub row opens it.
@Riverpod(keepAlive: true)
class MealsTabSelection extends _$MealsTabSelection {
  @override
  MealsTab build() => MealsTab.today;

  /// Remembers [tab].
  // ignore: use_setters_to_change_properties
  void select(MealsTab tab) => state = tab;
}

/// Whether Ăn uống is on for the open household. While the settings load, or
/// when they cannot be read, it counts as off.
@riverpod
bool nutritionEnabled(Ref ref) => ref.watch(
  nutritionSettingsProvider.select(
    (settings) => !settings.isLoading && (settings.value?.enabled ?? false),
  ),
);

/// Whether the signed-in member owns the open household.
@riverpod
bool isHouseholdOwner(Ref ref) => ref.watch(
  currentHouseholdProvider.select(
    (state) => state.value?.role == HouseholdRole.owner,
  ),
);

/// Whether the hub shows "Ăn uống": every member while the module is on, the
/// owner also while it is off (to turn it on). Recorders and viewers see
/// nothing while it is off (FR-72).
@riverpod
bool showMealsEntry(Ref ref) =>
    ref.watch(nutritionEnabledProvider) || ref.watch(isHouseholdOwnerProvider);

/// The household's nutrition data, now and on every change; empty while the
/// module is off or the store is not built.
@riverpod
Stream<NutritionState> nutritionState(Ref ref) {
  final store = ref.watch(nutritionStoreProvider);
  return store?.watch() ?? const Stream.empty();
}

/// The state of [value] once it is read: `null` while the store loads, such
/// as after the module is turned off or another household opens (the old
/// value is not this household's).
NutritionState? readyNutrition(AsyncValue<NutritionState> value) =>
    value.isLoading ? null : value.value;

/// The live profiles, sorted by name then ID. Derived once here, so no row
/// filters the whole state (docs/riverpod-guide.md).
@riverpod
List<NutritionProfile> liveProfiles(Ref ref) {
  final profiles = ref.watch(
    nutritionStateProvider.select((state) => readyNutrition(state)?.profiles),
  );
  if (profiles == null) return const [];
  return [
    for (final profile in profiles.values)
      if (profile.deletedAt == null) profile,
  ]..sort((a, b) {
    final byName = a.displayName.toLowerCase().compareTo(
      b.displayName.toLowerCase(),
    );
    return byName != 0 ? byName : a.id.compareTo(b.id);
  });
}

/// Whether the store has delivered its first state: until then "no profile"
/// does not mean there is none.
@riverpod
bool nutritionLoaded(Ref ref) => ref.watch(
  nutritionStateProvider.select((state) => readyNutrition(state) != null),
);

/// The profile [id], deleted or not, or `null` when there is none.
@riverpod
NutritionProfile? nutritionProfile(Ref ref, String id) => ref.watch(
  nutritionStateProvider.select((state) => readyNutrition(state)?.profiles[id]),
);

/// The plan of the live profile [id] (`energyPlan`, never stored), or `null`.
@riverpod
EnergyPlan? profilePlan(Ref ref, String id) {
  final profile = ref.watch(nutritionProfileProvider(id));
  if (profile == null || profile.deletedAt != null) return null;
  return energyPlan(profile);
}

/// The newest weigh-in of the live profile [id], or `null` (Epic 22 adds the
/// weight log; the start of a new stretch reads it).
@riverpod
WeightEntry? latestWeighInOf(Ref ref, String id) => ref.watch(
  nutritionStateProvider.select((state) {
    final weights = readyNutrition(state)?.weights;
    return weights == null ? null : latestWeighIn(weights.values, id);
  }),
);

/// The `membership_id` of the signed-in member in the open household.
@riverpod
String? ownMembershipId(Ref ref) =>
    ref.watch(ledgerScopeProvider.select((scope) => scope?.membershipId));

/// The live profile linked to the signed-in member, or `null`.
@riverpod
NutritionProfile? ownProfile(Ref ref) {
  final membershipId = ref.watch(ownMembershipIdProvider);
  if (membershipId == null) return null;
  for (final profile in ref.watch(liveProfilesProvider)) {
    if (profile.membershipId == membershipId) return profile;
  }
  return null;
}

/// The profile the Cá nhân tab shows by default: the chosen one, else the
/// member's own, else the first.
@Riverpod(keepAlive: true)
class SelectedMealsProfile extends _$SelectedMealsProfile {
  @override
  String? build() => null;

  /// Chooses the profile [id].
  // ignore: use_setters_to_change_properties
  void select(String? id) => state = id;
}

/// The profile the Cá nhân tab shows, or `null` when there is no live
/// profile.
@riverpod
NutritionProfile? shownProfile(Ref ref) {
  final profiles = ref.watch(liveProfilesProvider);
  if (profiles.isEmpty) return null;
  final chosen = ref.watch(selectedMealsProfileProvider);
  for (final profile in profiles) {
    if (profile.id == chosen) return profile;
  }
  return ref.watch(ownProfileProvider) ?? profiles.first;
}

/// A deleted profile that can still be restored, with the whole days left.
typedef RestorableProfile = ({NutritionProfile profile, int daysLeft});

/// Deleted profiles that can still be restored (within 30 days), newest
/// deleted first, for S70.
@riverpod
List<RestorableProfile> restorableProfiles(Ref ref) {
  final profiles = ref.watch(
    nutritionStateProvider.select((state) => readyNutrition(state)?.profiles),
  );
  if (profiles == null) return const [];
  final now = ref.read(appClockProvider)().toUtc();
  final found = <RestorableProfile>[];
  for (final profile in profiles.values) {
    final deletedAt = profile.deletedAt;
    if (deletedAt == null) continue;
    final left = nutritionRestoreWindow - now.difference(deletedAt.toUtc());
    if (left.isNegative) continue;
    found.add((profile: profile, daysLeft: (left.inHours / 24).ceil()));
  }
  return found
    ..sort((a, b) => b.profile.deletedAt!.compareTo(a.profile.deletedAt!));
}

/// The profile use cases, or `null` while there is no writer or backend.
@riverpod
NutritionProfileUseCases? nutritionProfileUseCases(Ref ref) {
  final backend = ref.watch(nutritionBackendProvider);
  final writer = ref.watch(nutritionWriterProvider);
  final scope = ref.watch(nutritionScopeProvider);
  if (backend == null || writer == null || scope == null) return null;
  return NutritionProfileUseCases(
    backend: backend,
    writer: writer,
    scope: scope,
  );
}

/// Where this device remembers which profiles it told the member about:
/// in memory by default; `bootstrap` overrides it with `shared_preferences`.
@Riverpod(keepAlive: true)
NutritionSeenStore nutritionSeenStore(Ref ref) => MemoryNutritionSeenStore();

/// Whether the member may start an import or add a person: the owner and a
/// recorder whose writes are not locked. Viewers and locked recorders only
/// read.
@riverpod
bool canEditMeals(Ref ref) => ref.watch(
  currentHouseholdProvider.select(
    (state) =>
        state.value?.can(HouseholdPermission.recordTransactions) ?? false,
  ),
);
