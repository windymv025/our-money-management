import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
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
