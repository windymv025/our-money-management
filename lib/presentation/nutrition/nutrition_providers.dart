import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/data/memory/memory_nutrition_seen_store.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/food_rules.dart';
import 'package:our_money/domain/nutrition/food_use_cases.dart';
import 'package:our_money/domain/nutrition/meal_item_use_cases.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meals_today.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_import.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionState;
import 'package:our_money/domain/nutrition/nutrition_seen_store.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart'
    show nutritionRestoreWindow;
import 'package:our_money/domain/nutrition/profile_use_cases.dart';
import 'package:our_money/domain/nutrition/shopping_list.dart';
import 'package:our_money/domain/nutrition/shopping_range.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';
import 'package:our_money/domain/nutrition/shopping_tick_use_cases.dart';
import 'package:our_money/domain/nutrition/shopping_ticks.dart';
import 'package:our_money/domain/nutrition/week_table.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/nutrition/weight_rules.dart';
import 'package:our_money/domain/nutrition/weight_use_cases.dart';
import 'package:our_money/domain/period/calendar_day.dart';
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

/// Whether the owner let the AI tools use the meals (`ai_enabled`, AD-36).
@riverpod
bool nutritionAiEnabled(Ref ref) => ref.watch(
  nutritionSettingsProvider.select(
    (settings) => !settings.isLoading && (settings.value?.aiEnabled ?? false),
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

/// The weigh-ins of the live profile [id], newest first, each against the
/// plan; empty with no profile or no weigh-in.
@riverpod
List<WeightLogRow> weightLogOf(Ref ref, String id) {
  final profile = ref.watch(nutritionProfileProvider(id));
  final plan = ref.watch(profilePlanProvider(id));
  final weights = ref.watch(
    nutritionStateProvider.select((state) => readyNutrition(state)?.weights),
  );
  if (profile == null || plan == null || weights == null) return const [];
  return weightLogRows(weights.values, profile, plan);
}

/// What the weight chart of the live profile [id] draws, or `null` with no
/// weigh-in. Computed here, never in `paint`.
@riverpod
WeightChartData? weightChartOf(Ref ref, String id) {
  final profile = ref.watch(nutritionProfileProvider(id));
  final plan = ref.watch(profilePlanProvider(id));
  final weights = ref.watch(
    nutritionStateProvider.select((state) => readyNutrition(state)?.weights),
  );
  if (profile == null || plan == null || weights == null) return null;
  return weightChartData(weights.values, profile, plan);
}

/// The weekly table of the live profile [id]: [weekTablePageSize] weeks from
/// week [fromWeek], or `null` with no profile. Computed here, never in a
/// `build` of a widget.
@riverpod
WeekTable? weekTableOf(Ref ref, String id, int fromWeek) {
  final profile = ref.watch(nutritionProfileProvider(id));
  if (profile == null || profile.deletedAt != null) return null;
  final weights = ref.watch(
    nutritionStateProvider.select((state) => readyNutrition(state)?.weights),
  );
  return weekTable(
    profile: profile,
    byDay: ref.watch(mealsItemsByDayProvider),
    foods: ref.watch(mealsFoodsByIdProvider),
    weights: weights?.values ?? const [],
    fromWeek: fromWeek,
    today: ref.watch(appTodayProvider),
  );
}

/// The deficit of the live profile [id] up to today, or `null` with no
/// profile or before its start day.
@riverpod
DeficitToDate? deficitOf(Ref ref, String id) {
  final profile = ref.watch(nutritionProfileProvider(id));
  if (profile == null || profile.deletedAt != null) return null;
  return deficitToDate(
    profile: profile,
    byDay: ref.watch(mealsItemsByDayProvider),
    foods: ref.watch(mealsFoodsByIdProvider),
    today: ref.watch(appTodayProvider),
  );
}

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

/// The live foods, sorted by `sort_order`, then name, then ID. Derived once
/// here, so no row filters the whole state.
@riverpod
List<NutritionFood> liveFoods(Ref ref) {
  final foods = ref.watch(
    nutritionStateProvider.select((state) => readyNutrition(state)?.foods),
  );
  if (foods == null) return const [];
  return sortFoods([
    for (final food in foods.values)
      if (food.deletedAt == null) food,
  ], FoodSort.order);
}

/// The food [id], deleted or not, or `null` when there is none.
@riverpod
NutritionFood? nutritionFood(Ref ref, String id) => ref.watch(
  nutritionStateProvider.select((state) => readyNutrition(state)?.foods[id]),
);

/// Whether the write of the document [id] waits for the server ("Đang chờ").
@riverpod
bool nutritionPending(Ref ref, String id) => ref.watch(
  nutritionStateProvider.select(
    (state) => readyNutrition(state)?.isPending(id) ?? false,
  ),
);

/// What the list of foods shows: the search text, one group or all, the
/// favorites only, and the order.
typedef FoodsQuery = ({
  String query,
  String? group,
  bool favoritesOnly,
  FoodSort sort,
  bool ascending,
});

/// The default query: everything, by `sort_order` then name.
const FoodsQuery allFoodsQuery = (
  query: '',
  group: null,
  favoritesOnly: false,
  sort: FoodSort.order,
  ascending: true,
);

/// The foods the list shows for [query] (S64).
@riverpod
List<NutritionFood> foodsView(Ref ref, FoodsQuery query) {
  final found = searchFoods(
    ref.watch(liveFoodsProvider),
    query: query.query,
    group: query.group,
    favoritesOnly: query.favoritesOnly,
  );
  if (query.sort == FoodSort.order && query.ascending) return found;
  return sortFoods(found, query.sort, ascending: query.ascending);
}

/// The foods of one group, for a section of the compact list; the group is
/// empty for the foods that have none.
typedef FoodSection = ({String group, List<NutritionFood> foods});

/// [foodsViewProvider] split by group, the groups by name and the foods
/// without a group last.
@riverpod
List<FoodSection> foodSections(Ref ref, FoodsQuery query) {
  final byGroup = <String, List<NutritionFood>>{};
  for (final food in ref.watch(foodsViewProvider(query))) {
    byGroup.putIfAbsent(food.group.trim(), () => []).add(food);
  }
  final groups = byGroup.keys.toList()
    ..sort((a, b) {
      if (a.isEmpty != b.isEmpty) return a.isEmpty ? 1 : -1;
      return normalizeFoodName(a).compareTo(normalizeFoodName(b));
    });
  return [for (final group in groups) (group: group, foods: byGroup[group]!)];
}

/// The groups of the live foods, the most used first.
@riverpod
List<String> foodGroups(Ref ref) =>
    foodGroupSuggestions(ref.watch(liveFoodsProvider));

/// The units of the live foods, the most used first.
@riverpod
List<String> foodUnits(Ref ref) =>
    foodUnitSuggestions(ref.watch(liveFoodsProvider));

/// A deleted food that can still be restored, with the whole days left.
typedef RestorableFood = ({NutritionFood food, int daysLeft});

/// Deleted foods that can still be restored (within 30 days), newest deleted
/// first.
@riverpod
List<RestorableFood> restorableFoods(Ref ref) {
  final foods = ref.watch(
    nutritionStateProvider.select((state) => readyNutrition(state)?.foods),
  );
  if (foods == null) return const [];
  final now = ref.read(appClockProvider)().toUtc();
  final found = <RestorableFood>[];
  for (final food in foods.values) {
    final deletedAt = food.deletedAt;
    if (deletedAt == null) continue;
    final left = nutritionRestoreWindow - now.difference(deletedAt.toUtc());
    if (left.isNegative) continue;
    found.add((food: food, daysLeft: (left.inHours / 24).ceil()));
  }
  return found..sort((a, b) => b.food.deletedAt!.compareTo(a.food.deletedAt!));
}

/// The food use cases, or `null` while there is no writer.
@riverpod
NutritionFoodUseCases? nutritionFoodUseCases(Ref ref) {
  final writer = ref.watch(nutritionWriterProvider);
  if (writer == null) return null;
  return NutritionFoodUseCases(writer: writer);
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

/// The imports of the family workbook that still have live records, the
/// newest first (Story 21.6): what "Hoàn tác lần nhập" can undo.
@riverpod
List<NutritionImportBatch> nutritionImports(Ref ref) {
  final state = ref.watch(nutritionStateProvider.select(readyNutrition));
  return state == null ? const [] : nutritionImportBatches(state);
}

/// The day the Today tab shows, or `null` for today (Story 21.7). Forgotten
/// once the tab closes, so the next visit starts on today.
@riverpod
class MealsDay extends _$MealsDay {
  @override
  CalendarDay? build() => null;

  /// Shows [day]; `null` is today.
  // ignore: use_setters_to_change_properties
  void select(CalendarDay? day) => state = day;
}

/// The day the Today tab shows: the chosen one, else today.
@riverpod
CalendarDay shownMealsDay(Ref ref) =>
    ref.watch(mealsDayProvider) ?? ref.watch(appTodayProvider);

/// Whom the Today tab shows: a profile ID, or `null` for Cả nhà.
@Riverpod(keepAlive: true)
class MealsView extends _$MealsView {
  @override
  String? build() => null;

  /// Shows the profile [id], or the whole household for `null`.
  // ignore: use_setters_to_change_properties
  void select(String? id) => state = id;
}

/// Whom the Today tab shows: the chosen profile while it is live, else the
/// household (`null`).
@riverpod
String? shownMealsView(Ref ref) {
  final chosen = ref.watch(mealsViewProvider);
  if (chosen == null) return null;
  final live = ref.watch(
    liveProfilesProvider.select(
      (profiles) => profiles.any((profile) => profile.id == chosen),
    ),
  );
  return live ? chosen : null;
}

/// The items that count, grouped by day. Derived once per change of the
/// data, so a day switch reads one list instead of every item (NFR).
@riverpod
Map<CalendarDay, List<MealPlanItem>> mealsItemsByDay(Ref ref) {
  final state = ref.watch(nutritionStateProvider.select(readyNutrition));
  if (state == null) return const {};
  return itemsByDay(state.visibleItems);
}

/// Every food by ID, deleted ones too (an old item keeps its food).
@riverpod
Map<String, NutritionFood> mealsFoodsById(Ref ref) =>
    ref.watch(
      nutritionStateProvider.select((state) => readyNutrition(state)?.foods),
    ) ??
    const {};

/// The intake of the live profile [profileId] on [day] (S61), or `null`.
@riverpod
PersonIntake? personIntakeOf(Ref ref, String profileId, CalendarDay day) {
  final profile = ref.watch(nutritionProfileProvider(profileId));
  final plan = ref.watch(profilePlanProvider(profileId));
  if (profile == null || plan == null) return null;
  return personIntake(
    byDay: ref.watch(mealsItemsByDayProvider),
    foods: ref.watch(mealsFoodsByIdProvider),
    profile: profile,
    plan: plan,
    day: day,
    today: ref.watch(appTodayProvider),
  );
}

/// The four meals of [day] for the live profile [profileId], or for the
/// whole household when it is `null` (S61).
@riverpod
List<MealGroup> mealGroupsFor(Ref ref, String? profileId, CalendarDay day) {
  final ids = profileId != null
      ? [profileId]
      : [for (final profile in ref.watch(liveProfilesProvider)) profile.id];
  return mealGroups(
    byDay: ref.watch(mealsItemsByDayProvider),
    foods: ref.watch(mealsFoodsByIdProvider),
    profileIds: ids,
    day: day,
  );
}

/// What the hub's "Hôm nay ăn gì" card shows (UX-DR530): the next meal, its
/// dishes of the whole household, and each person's day.
typedef HomeMeals = ({
  MealType meal,
  List<String> dishes,
  List<PersonIntake> intakes,
});

/// The card of the hub, or `null` while the module is off or there is no
/// profile.
@riverpod
HomeMeals? homeMeals(Ref ref) {
  if (!ref.watch(nutritionEnabledProvider)) return null;
  final profiles = ref.watch(liveProfilesProvider);
  if (profiles.isEmpty) return null;
  final today = ref.watch(appTodayProvider);
  final now = ref.watch(appClockProvider)().toLocal();
  final meal = nextMealAt(now.hour);
  // Work out again when the next meal changes (10:00, 14:00, 17:00).
  final change = const [10, 14, 17].where((hour) => hour > now.hour);
  if (change.isNotEmpty) {
    final timer = Timer(
      DateTime(now.year, now.month, now.day, change.first).difference(now),
      ref.invalidateSelf,
    );
    ref.onDispose(timer.cancel);
  }
  final groups = ref.watch(mealGroupsForProvider(null, today));
  final intakes = [
    for (final profile in profiles)
      ?ref.watch(personIntakeOfProvider(profile.id, today)),
  ];
  return (
    meal: meal,
    dishes: [
      for (final row in groups.firstWhere((group) => group.meal == meal).rows)
        if (row.status != ItemStatus.skipped) row.name,
    ],
    intakes: intakes,
  );
}

/// The meal plan item [id], deleted or not, or `null` when there is none.
@riverpod
MealPlanItem? mealItem(Ref ref, String id) => ref.watch(
  nutritionStateProvider.select((state) => readyNutrition(state)?.items[id]),
);

/// What the signed-in member may edit on the Today tab: every item
/// (`all`, owner and unlocked recorder), or only the items of the profile
/// linked to them (`ownProfileId`, viewer and locked recorder).
typedef MealsEditRight = ({bool all, String? ownProfileId});

/// The edit right of the signed-in member (Story 21.8).
@riverpod
MealsEditRight mealsEditRight(Ref ref) => (
  all: ref.watch(canEditMealsProvider),
  ownProfileId: ref.watch(ownProfileProvider.select((profile) => profile?.id)),
);

/// The meal use cases, or `null` while there is no writer.
@riverpod
NutritionMealUseCases? nutritionMealUseCases(Ref ref) {
  final writer = ref.watch(nutritionWriterProvider);
  if (writer == null) return null;
  return NutritionMealUseCases(writer: writer);
}

/// The weight log use cases, or `null` while there is no writer.
@riverpod
NutritionWeightUseCases? nutritionWeightUseCases(Ref ref) {
  final writer = ref.watch(nutritionWriterProvider);
  if (writer == null) return null;
  return NutritionWeightUseCases(writer: writer);
}

/// One group of the food picker: the favorites first, then each group.
typedef PickerSection = ({
  String group,
  bool favorites,
  List<NutritionFood> foods,
});

/// The sections of the food picker for [query] (S63): the favorites, then one
/// section per group.
@riverpod
List<PickerSection> foodPickerSections(Ref ref, String query) {
  final FoodsQuery foodsQuery = (
    query: query,
    group: null,
    favoritesOnly: false,
    sort: FoodSort.order,
    ascending: true,
  );
  final favorites = [
    for (final food in ref.watch(foodsViewProvider(foodsQuery)))
      if (food.favorite) food,
  ];
  return [
    if (favorites.isNotEmpty) (group: '', favorites: true, foods: favorites),
    for (final section in ref.watch(foodSectionsProvider(foodsQuery)))
      (group: section.group, favorites: false, foods: section.foods),
  ];
}

/// What the Đi chợ tab asked for: a ready-made range of `preset` from the
/// day `base` (`null` is today), or, for `MealRangePreset.custom`, the meals
/// `from` and `to`.
typedef ShoppingChoice = ({
  MealRangePreset preset,
  CalendarDay? base,
  MealCode? from,
  MealCode? to,
});

/// The range the Đi chợ tab shows; forgotten once the tab closes, so the next
/// visit starts on "Tối nay + Sáng·Trưa·Phụ mai".
@riverpod
class ShoppingRangeChoice extends _$ShoppingRangeChoice {
  @override
  ShoppingChoice build() => (
    preset: MealRangePreset.tonightAndTomorrow,
    base: null,
    from: null,
    to: null,
  );

  /// Shows the ready-made range [preset], keeping the base day.
  void selectPreset(MealRangePreset preset) => state = (
    preset: preset,
    base: state.base,
    from: state.from,
    to: state.to,
  );

  /// Moves the base day of the ready-made ranges; `null` is today.
  void selectBase(CalendarDay? base) => state = (
    preset: state.preset,
    base: base,
    from: state.from,
    to: state.to,
  );

  /// Shows the custom range from [from] to [to].
  void selectCustom(MealCode from, MealCode to) => state = (
    preset: MealRangePreset.custom,
    base: state.base,
    from: from,
    to: to,
  );
}

/// Whether the Đi chợ tab lists by meal instead of by food group.
@riverpod
class ShoppingByMeal extends _$ShoppingByMeal {
  @override
  bool build() => false;

  /// Lists by meal when [value] is `true`, else by group.
  // ignore: use_setters_to_change_properties
  void select({required bool value}) => state = value;
}

/// The range of the Đi chợ tab, or `null` while a custom range is not valid.
@riverpod
ShoppingRange? shoppingRange(Ref ref) {
  final choice = ref.watch(shoppingRangeChoiceProvider);
  final today = ref.watch(appTodayProvider);
  return mealRange(
    choice.preset,
    choice.base ?? today,
    from: choice.from,
    to: choice.to,
  ).fold((range) => range, (_) => null);
}

/// What to buy in the range of the Đi chợ tab (FR-76). Derived once per
/// change of the range or the data; a row reads its own part.
@riverpod
ShoppingList? shoppingListFor(Ref ref) {
  final range = ref.watch(shoppingRangeProvider);
  if (range == null) return null;
  final byDay = ref.watch(mealsItemsByDayProvider);
  return shoppingList(
    range: range,
    items: [
      for (
        var day = range.first.day;
        day.compareTo(range.last.day) <= 0;
        day = day.addDays(1)
      )
        ...?byDay[day],
    ],
    foods: ref.watch(mealsFoodsByIdProvider),
    profiles: ref.watch(liveProfilesProvider),
  );
}

/// The tick use cases, or `null` while there is no writer or household.
@riverpod
NutritionTickUseCases? nutritionTickUseCases(Ref ref) {
  final writer = ref.watch(nutritionWriterProvider);
  final scope = ref.watch(nutritionScopeProvider);
  if (writer == null || scope == null) return null;
  return NutritionTickUseCases(writer: writer, householdId: scope.householdId);
}

/// The live ticks of the range of the Đi chợ tab, by food ID (bought or not).
@riverpod
Map<String, ShoppingTick> shoppingTicksOfRange(Ref ref) {
  final key = ref.watch(shoppingRangeProvider.select((r) => r?.rangeKey));
  final ticks = ref.watch(
    nutritionStateProvider.select((state) => readyNutrition(state)?.ticks),
  );
  if (key == null || ticks == null) return const {};
  return {
    for (final tick in ticks.values)
      if (tick.rangeKey == key && tick.deletedAt == null) tick.foodId: tick,
  };
}

/// The foods ticked as bought in the range of the Đi chợ tab.
@riverpod
Set<String> shoppingBoughtIds(Ref ref) => {
  for (final tick in ref.watch(shoppingTicksOfRangeProvider).values)
    if (tick.bought) tick.foodId,
};

/// "Đã mua n/m" of the range of the Đi chợ tab.
@riverpod
ShoppingProgress shoppingProgressFor(Ref ref) {
  final list = ref.watch(shoppingListForProvider);
  if (list == null) return const ShoppingProgress(bought: 0, total: 0);
  return shoppingProgress(list, ref.watch(shoppingBoughtIdsProvider));
}
