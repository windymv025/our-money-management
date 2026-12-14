// Planning the import of the family workbook (Story 21.6, FR-78, AD-25,
// AD-35): the parsed file, the household's nutrition data and the member's
// choices (who is who, which foods to update) become the ordered list of
// changes for `NutritionWriter`, with the counts the preview shows. Pure Dart,
// create-only: every record has a UUID v5, so planning the same file again
// finds what is already there and plans nothing for it.

import 'package:meta/meta.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/import_export/nutrition_workbook.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart' show WriteOp;
import 'package:our_money/domain/nutrition/food_rules.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/profile_rules.dart';
import 'package:our_money/domain/nutrition/profile_use_cases.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// Who a person of the file is in the household.
@immutable
sealed class PersonChoice {
  const new();
}

/// "Bỏ qua người này": none of the rows of the person is imported.
final class SkipPerson extends PersonChoice {
  /// Creates the choice.
  const new();

  @override
  bool operator ==(Object other) => other is SkipPerson;

  @override
  int get hashCode => 0;
}

/// The person is the live profile [profileId]; the file never changes it.
final class ExistingProfile extends PersonChoice {
  /// Creates the choice.
  const new(this.profileId);

  /// The profile that gets the rows.
  final String profileId;

  @override
  bool operator ==(Object other) =>
      other is ExistingProfile && other.profileId == profileId;

  @override
  int get hashCode => profileId.hashCode;
}

/// The person becomes a new profile, linked to [membershipId] or to no one.
final class NewProfile extends PersonChoice {
  /// Creates the choice.
  const new({this.membershipId});

  /// The household member the profile belongs to, or `null`.
  final String? membershipId;

  @override
  bool operator ==(Object other) =>
      other is NewProfile && other.membershipId == membershipId;

  @override
  int get hashCode => Object.hash('new', membershipId);
}

/// Why the rows of a person cannot be imported.
enum PersonProblem {
  /// The file has no profile sheet for the person, or it lacks a value the
  /// app needs (or has a bad one), so no new profile can be made.
  profileIncomplete,

  /// The chosen profile is not there (deleted), the household holds the
  /// limit of profiles, or the member already has one.
  profileUnavailable,
}

/// What the plan does for one person of the file.
@immutable
final class PersonPlan {
  /// Creates the plan of a person.
  const new({
    required this.key,
    required this.name,
    required this.choice,
    this.profileId,
    this.problem,
    this.items = 0,
    this.weights = 0,
    this.existing = 0,
  });

  /// The normalized name of the person in the file.
  final String key;

  /// The name in the file.
  final String name;

  /// What the member chose.
  final PersonChoice choice;

  /// The profile that gets the rows; `null` when skipped or blocked.
  final String? profileId;

  /// Why the person cannot be imported, or `null`.
  final PersonProblem? problem;

  /// How many new meal plan items.
  final int items;

  /// How many new weight entries.
  final int weights;

  /// How many items and weights are there already.
  final int existing;

  /// Whether the person is imported as a new profile that is not yet there.
  bool get createsProfile => choice is NewProfile && profileId != null;

  @override
  String toString() => 'PersonPlan($items items)';
}

/// A food that is in the app and in the file with other numbers.
@immutable
final class FoodConflict {
  /// Creates the conflict.
  const new({required this.key, required this.app, required this.file});

  /// The normalized name.
  final String key;

  /// The food as the app has it.
  final NutritionFood app;

  /// The food as the file has it.
  final NutritionFood file;

  @override
  String toString() => 'FoodConflict()';
}

/// What the member decided, and the household state to plan against.
@immutable
final class NutritionImportContext {
  /// Creates the context.
  const new({
    required this.householdId,
    required this.batchId,
    required this.state,
    required this.now,
    this.choices = const {},
    this.updateFoods = const {},
  });

  /// The household the records go to.
  final String householdId;

  /// The `import_batch_id` of this import; kept over retries.
  final String batchId;

  /// The household's nutrition data now.
  final NutritionState state;

  /// The time of the plan, for the restore window.
  final DateTime now;

  /// The choice per person key; a person with none is skipped.
  final Map<String, PersonChoice> choices;

  /// The normalized names of the foods to update from the file.
  final Set<String> updateFoods;

  @override
  String toString() => 'NutritionImportContext()';
}

/// The result of planning: the changes in order, and what the preview shows.
@immutable
final class NutritionImportPlan {
  /// Creates a plan.
  const new({
    required this.changes,
    required this.issues,
    required this.people,
    required this.foodConflicts,
    required this.newFoods,
    required this.updatedFoods,
    required this.newItems,
    required this.newWeights,
    required this.newProfiles,
    required this.existing,
    required this.batchIds,
  });

  /// Profiles, then foods, then items, then weights; creates, the updates the
  /// member asked for and restores.
  final List<NutritionChange> changes;

  /// Every row not imported as it stands (errors and warnings), including the
  /// ones the parser found.
  final List<NutritionRowIssue> issues;

  /// One entry per person of the file.
  final List<PersonPlan> people;

  /// Foods that differ between the file and the app.
  final List<FoodConflict> foodConflicts;

  /// How many new foods.
  final int newFoods;

  /// How many foods updated from the file.
  final int updatedFoods;

  /// How many new meal plan items.
  final int newItems;

  /// How many new weight entries.
  final int newWeights;

  /// The profiles to create; their `consentId` is empty until the run records
  /// the consent.
  final List<NutritionProfile> newProfiles;

  /// How many foods, items and weights are in the app already.
  final int existing;

  /// The `import_batch_id`s the records of this run carry: the batch of the
  /// run, and the batches of deleted records of an earlier import that the
  /// run restores. "Hoàn tác lần nhập" undoes all of them.
  final Set<String> batchIds;

  /// The errors only.
  Iterable<NutritionRowIssue> get errors =>
      issues.where((issue) => !issue.isWarning);

  /// The warnings only.
  Iterable<NutritionRowIssue> get warnings =>
      issues.where((issue) => issue.isWarning);

  /// How many records the run writes: "Nhập N dòng".
  int get rowCount => changes.length;

  /// Whether there is anything to write.
  bool get hasRows => changes.isNotEmpty;

  /// Whether a person cannot be imported (a problem the member solves by
  /// choosing another profile or skipping the person).
  bool get blocked => people.any((person) => person.problem != null);

  @override
  String toString() => 'NutritionImportPlan($rowCount rows)';
}

bool _differs(NutritionFood file, NutritionFood app) =>
    file.unit.trim() != app.unit.trim() ||
    (file.gramsPerUnit - app.gramsPerUnit).abs() > 1e-9 ||
    (file.kcalPer100g - app.kcalPer100g).abs() > 1e-9 ||
    (file.proteinPer100g - app.proteinPer100g).abs() > 1e-9 ||
    (file.carbPer100g - app.carbPer100g).abs() > 1e-9 ||
    (file.fatPer100g - app.fatPer100g).abs() > 1e-9;

/// The choice a person gets before the member changes it: the live profile
/// with the same normalized name, else a new profile with no member.
Map<String, PersonChoice> defaultPersonChoices(
  ParsedNutritionWorkbook parsed,
  NutritionState state,
) {
  final byName = <String, String>{};
  for (final profile in state.liveProfiles) {
    byName.putIfAbsent(
      normalizeFoodName(profile.displayName),
      () => profile.id,
    );
  }
  return {
    for (final person in parsed.people)
      person.key: byName.containsKey(normalizeFoodName(person.name))
          ? ExistingProfile(byName[normalizeFoodName(person.name)]!)
          : const NewProfile(),
  };
}

bool _restorable(DateTime? deletedAt, DateTime now) =>
    deletedAt != null &&
    now.toUtc().difference(deletedAt.toUtc()) <= nutritionRestoreWindow;

/// Plans the import of [parsed] into the household of [context].
NutritionImportPlan planNutritionImport(
  ParsedNutritionWorkbook parsed,
  NutritionImportContext context,
) {
  final hid = context.householdId;
  final state = context.state;
  final batchId = context.batchId;
  final issues = [...parsed.issues];
  final batchIds = <String>{};
  var existing = 0;

  // Profiles.
  final profileChanges = <NutritionChange>[];
  final newProfiles = <NutritionProfile>[];
  final live = [...state.liveProfiles];
  final resolved = <String, ({PersonPlan base, String? id})>{};
  // A profile gets the rows of one person only: two people on the same one
  // would plan the same IDs.
  final usedProfiles = <String>{};
  for (final person in parsed.people) {
    final choice = context.choices[person.key] ?? const SkipPerson();
    switch (choice) {
      case SkipPerson():
        resolved[person.key] = (
          base: PersonPlan(key: person.key, name: person.name, choice: choice),
          id: null,
        );
      case ExistingProfile(:final profileId):
        final stored = state.profiles[profileId];
        final ok =
            stored != null &&
            stored.deletedAt == null &&
            usedProfiles.add(profileId);
        resolved[person.key] = (
          base: PersonPlan(
            key: person.key,
            name: person.name,
            choice: choice,
            profileId: ok ? profileId : null,
            problem: ok ? null : PersonProblem.profileUnavailable,
          ),
          id: ok ? profileId : null,
        );
      case NewProfile(:final membershipId):
        final id = nutritionProfileImportId(hid, person.key);
        final stored = state.profiles[id];
        PersonProblem? problem;
        if (stored != null) {
          if (stored.deletedAt == null) {
            // Imported before: the rows go to it, nothing to create.
          } else if (_restorable(stored.deletedAt, context.now) &&
              !profileLimitReached(live) &&
              (stored.membershipId == null ||
                  !memberHasProfile(live, stored.membershipId!))) {
            profileChanges.add(ProfileChange.restore(stored));
            if (stored.importBatchId != null) {
              batchIds.add(stored.importBatchId!);
            }
            live.add(stored.copyWith(deletedAt: null));
          } else {
            problem = PersonProblem.profileUnavailable;
          }
        } else {
          final draft = _profileDraft(person, id, membershipId, batchId);
          if (draft == null) {
            problem = PersonProblem.profileIncomplete;
            issues.add(
              NutritionRowIssue(
                sheet: person.profileSheet ?? person.planSheet,
                row: person.profile?.badRow ?? _profileFirstRow,
                reason: NutritionRowReason.profileIncomplete,
              ),
            );
          } else if (profileLimitReached(live) ||
              (membershipId != null && memberHasProfile(live, membershipId))) {
            problem = PersonProblem.profileUnavailable;
          } else {
            profileChanges.add(ProfileChange.create(draft));
            newProfiles.add(draft);
            live.add(draft);
          }
        }
        resolved[person.key] = (
          base: PersonPlan(
            key: person.key,
            name: person.name,
            choice: choice,
            profileId: problem == null ? id : null,
            problem: problem,
          ),
          id: problem == null ? id : null,
        );
    }
  }

  // Foods.
  final foodChanges = <NutritionChange>[];
  final conflicts = <FoodConflict>[];
  final foodIds = <String, String>{};
  final liveByName = <String, NutritionFood>{};
  for (final food in state.liveFoods) {
    liveByName.putIfAbsent(normalizeFoodName(food.name), () => food);
  }
  var newFoods = 0;
  var updatedFoods = 0;
  for (final parsedFood in parsed.foods) {
    final file = parsedFood.food;
    final key = normalizeFoodName(file.name);
    final app = liveByName[key];
    if (app != null) {
      foodIds[key] = app.id;
      existing++;
      if (_differs(file, app)) {
        conflicts.add(FoodConflict(key: key, app: app, file: file));
        if (context.updateFoods.contains(key)) {
          foodChanges.add(
            FoodChange.update(
              app.copyWith(
                unit: file.unit,
                gramsPerUnit: file.gramsPerUnit,
                kcalPer100g: file.kcalPer100g,
                proteinPer100g: file.proteinPer100g,
                carbPer100g: file.carbPer100g,
                fatPer100g: file.fatPer100g,
                group: file.group,
                portionG: file.portionG,
                shortName: file.shortName,
                note: file.note,
              ),
            ),
          );
          updatedFoods++;
        }
      }
      continue;
    }
    final id = nutritionFoodImportId(hid, key);
    final stored = state.foods[id];
    if (stored == null) {
      foodIds[key] = id;
      foodChanges.add(
        FoodChange.create(file.copyWith(id: id, importBatchId: batchId)),
      );
      newFoods++;
    } else if (stored.deletedAt != null &&
        _restorable(stored.deletedAt, context.now) &&
        stored.importBatchId != null &&
        !liveByName.containsKey(key)) {
      foodIds[key] = id;
      foodChanges.add(FoodChange.restore(stored));
      batchIds.add(stored.importBatchId!);
      newFoods++;
    }
    // Otherwise the food is deleted and cannot be restored: no row may point
    // at it, so its rows become "unknown dish".
  }
  // The foods of the household that the file does not list.
  for (final MapEntry(:key, :value) in liveByName.entries) {
    foodIds.putIfAbsent(key, () => value.id);
  }

  // Items and weights.
  final itemChanges = <NutritionChange>[];
  final weightChanges = <NutritionChange>[];
  var newItems = 0;
  var newWeights = 0;
  final finalPeople = <PersonPlan>[];
  for (final person in parsed.people) {
    final entry = resolved[person.key]!;
    final profileId = entry.id;
    if (profileId == null) {
      finalPeople.add(entry.base);
      continue;
    }
    var items = 0;
    var weights = 0;
    var already = 0;
    final seen = <String, int>{};
    final perMeal = <String, int>{};
    for (final row in person.rows) {
      final key = normalizeFoodName(row.foodName);
      final foodId = foodIds[key];
      if (foodId == null) {
        issues.add(
          NutritionRowIssue(
            sheet: person.planSheet,
            row: row.row,
            reason: parsed.invalidFoodNames.contains(key)
                ? NutritionRowReason.invalidDish
                : NutritionRowReason.unknownDish,
          ),
        );
        continue;
      }
      final day = row.day.iso;
      final itemKey = '$profileId|$day|${row.meal.wireName}|$foodId';
      final order = seen[itemKey] = (seen[itemKey] ?? 0) + 1;
      final mealKey = '$profileId|$day|${row.meal.wireName}';
      final position = perMeal[mealKey] = (perMeal[mealKey] ?? 0) + 1;
      final id = nutritionItemImportId(
        hid,
        profileId,
        day,
        row.meal.wireName,
        foodId,
        order,
      );
      final stored = state.items[id];
      if (stored != null) {
        if (stored.deletedAt != null &&
            _restorable(stored.deletedAt, context.now) &&
            stored.importBatchId != null) {
          itemChanges.add(PlanItemChange.restore(stored));
          batchIds.add(stored.importBatchId!);
          items++;
          newItems++;
        } else {
          already++;
          existing++;
        }
        continue;
      }
      itemChanges.add(
        PlanItemChange.create(
          MealPlanItem(
            id: id,
            profileId: profileId,
            occurredOn: row.day,
            meal: row.meal,
            foodId: foodId,
            quantity: row.quantity,
            editedAt: context.now,
            status: row.status,
            unplanned: row.unplanned,
            cooking: row.cooking,
            note: row.note,
            sortOrder: position,
            origin: ItemOrigin.import,
            importBatchId: batchId,
          ),
        ),
      );
      items++;
      newItems++;
    }
    final weightSeen = <String, int>{};
    for (final row in person.weights) {
      final day = row.day.iso;
      final key = '$profileId|$day';
      final order = weightSeen[key] = (weightSeen[key] ?? 0) + 1;
      final id = nutritionWeightImportId(hid, profileId, day, order);
      final stored = state.weights[id];
      if (stored != null) {
        if (stored.deletedAt != null &&
            _restorable(stored.deletedAt, context.now) &&
            stored.importBatchId != null) {
          weightChanges.add(WeightChange.restore(stored));
          batchIds.add(stored.importBatchId!);
          weights++;
          newWeights++;
        } else {
          already++;
          existing++;
        }
        continue;
      }
      weightChanges.add(
        WeightChange.create(
          WeightEntry(
            id: id,
            profileId: profileId,
            occurredOn: row.day,
            weightKg: row.weightKg,
            editedAt: context.now,
            note: row.note,
            importBatchId: batchId,
          ),
        ),
      );
      weights++;
      newWeights++;
    }
    final base = entry.base;
    finalPeople.add(
      PersonPlan(
        key: base.key,
        name: base.name,
        choice: base.choice,
        profileId: base.profileId,
        items: items,
        weights: weights,
        existing: already,
      ),
    );
  }
  final changes = [
    ...profileChanges,
    ...foodChanges,
    ...itemChanges,
    ...weightChanges,
  ];
  if (changes.any((change) => change.op == WriteOp.create)) {
    batchIds.add(batchId);
  }
  return NutritionImportPlan(
    changes: changes,
    issues: issues,
    people: finalPeople,
    foodConflicts: conflicts,
    newFoods: newFoods,
    updatedFoods: updatedFoods,
    newItems: newItems,
    newWeights: newWeights,
    newProfiles: newProfiles,
    existing: existing,
    batchIds: batchIds,
  );
}

/// The first row of the profile block of a profile sheet.
const int _profileFirstRow = 3;

NutritionProfile? _profileDraft(
  ParsedPerson person,
  String id,
  String? membershipId,
  String batchId,
) {
  final data = person.profile;
  if (data == null || data.badRow != null) return null;
  final sex = data.sex;
  final age = data.age;
  final height = data.heightCm;
  final startWeight = data.startWeightKg;
  final activity = data.activity;
  final startOn = data.planStartOn;
  final goalWeight = data.goalWeightKg;
  final weeks = data.planWeeks;
  if (sex == null ||
      age == null ||
      height == null ||
      startWeight == null ||
      activity == null ||
      startOn == null ||
      goalWeight == null ||
      weeks == null) {
    return null;
  }
  final name = person.name.trim();
  final profile = NutritionProfile(
    id: id,
    displayName: name.length > profileNameMaxLength
        ? name.substring(0, profileNameMaxLength)
        : name,
    sex: sex,
    age: age,
    heightCm: height,
    startWeightKg: startWeight,
    activity: activity,
    planStartOn: startOn,
    goalWeightKg: goalWeight,
    planWeeks: weeks,
    tolerancePct: data.tolerancePct ?? 10,
    proteinGPerKg: data.proteinGPerKg ?? 1.6,
    fatPct: data.fatPct ?? 25,
    consentId: '',
    editedAt: DateTime.utc(1970),
    membershipId: membershipId,
    minKcalOverride: data.minKcalOverride,
    importBatchId: batchId,
  );
  return profileIssues(profile).isEmpty ? profile : null;
}

/// One import of the household, as the list of imports shows it.
@immutable
final class NutritionImportBatch {
  /// Creates the summary.
  const new({
    required this.batchId,
    required this.foods,
    required this.profiles,
    required this.items,
    required this.weights,
    required this.importedAt,
    this.firstDay,
    this.lastDay,
  });

  /// The `import_batch_id` of its records.
  final String batchId;

  /// How many of its foods are live.
  final int foods;

  /// How many of its profiles are live.
  final int profiles;

  /// How many of its meal plan items are live.
  final int items;

  /// How many of its weight entries are live.
  final int weights;

  /// The earliest write of its live records.
  final DateTime importedAt;

  /// The earliest day of its items, or `null` without items.
  final CalendarDay? firstDay;

  /// The latest day of its items, or `null` without items.
  final CalendarDay? lastDay;

  /// How many live records undoing it deletes.
  int get liveCount => foods + profiles + items + weights;

  @override
  String toString() => 'NutritionImportBatch($batchId, $liveCount)';
}

/// The imports that still have live records, the newest first.
List<NutritionImportBatch> nutritionImportBatches(NutritionState state) {
  final foods = <String, int>{};
  final profiles = <String, int>{};
  final items = <String, int>{};
  final weights = <String, int>{};
  final first = <String, CalendarDay>{};
  final last = <String, CalendarDay>{};
  final at = <String, DateTime>{};
  void seen(String id, DateTime editedAt) {
    final earlier = at[id];
    if (earlier == null || editedAt.isBefore(earlier)) at[id] = editedAt;
  }

  for (final food in state.foods.values) {
    final id = food.importBatchId;
    if (id == null || food.deletedAt != null) continue;
    foods[id] = (foods[id] ?? 0) + 1;
    seen(id, food.editedAt);
  }
  for (final profile in state.profiles.values) {
    final id = profile.importBatchId;
    if (id == null || profile.deletedAt != null) continue;
    profiles[id] = (profiles[id] ?? 0) + 1;
    seen(id, profile.editedAt);
  }
  for (final item in state.items.values) {
    final id = item.importBatchId;
    if (id == null || item.deletedAt != null) continue;
    items[id] = (items[id] ?? 0) + 1;
    seen(id, item.editedAt);
    final low = first[id];
    if (low == null || item.occurredOn.compareTo(low) < 0) {
      first[id] = item.occurredOn;
    }
    final high = last[id];
    if (high == null || item.occurredOn.compareTo(high) > 0) {
      last[id] = item.occurredOn;
    }
  }
  for (final entry in state.weights.values) {
    final id = entry.importBatchId;
    if (id == null || entry.deletedAt != null) continue;
    weights[id] = (weights[id] ?? 0) + 1;
    seen(id, entry.editedAt);
  }
  return [
    for (final id in at.keys)
      NutritionImportBatch(
        batchId: id,
        foods: foods[id] ?? 0,
        profiles: profiles[id] ?? 0,
        items: items[id] ?? 0,
        weights: weights[id] ?? 0,
        importedAt: at[id]!,
        firstDay: first[id],
        lastDay: last[id],
      ),
  ]..sort((a, b) {
    final byTime = b.importedAt.compareTo(a.importedAt);
    return byTime != 0 ? byTime : a.batchId.compareTo(b.batchId);
  });
}

/// The deletes that undo the imports [batchIds]: every live record that
/// carries one, items and weights first, then foods, then profiles. Foods
/// that an import only updated keep their own batch and stay changed.
List<NutritionChange> nutritionImportUndoChanges(
  NutritionState state,
  Set<String> batchIds,
) => [
  for (final item in state.items.values)
    if (item.deletedAt == null && batchIds.contains(item.importBatchId))
      PlanItemChange.delete(item),
  for (final entry in state.weights.values)
    if (entry.deletedAt == null && batchIds.contains(entry.importBatchId))
      WeightChange.delete(entry),
  for (final food in state.foods.values)
    if (food.deletedAt == null && batchIds.contains(food.importBatchId))
      FoodChange.delete(food),
  for (final profile in state.profiles.values)
    if (profile.deletedAt == null && batchIds.contains(profile.importBatchId))
      ProfileChange.delete(profile),
];
