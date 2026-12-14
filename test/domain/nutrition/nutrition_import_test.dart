import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/nutrition_workbook.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart' show WriteOp;
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_import.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';

import 'nutrition_fixtures.dart' as fixtures;

const _hid = 'h1';
final DateTime _now = DateTime.utc(2026, 12, 14, 8);

ParsedNutritionWorkbook _parse(String name) {
  final result = parseNutritionWorkbook(
    File('test/fixtures/nutrition/$name').readAsBytesSync(),
  );
  return (result as Ok<ParsedNutritionWorkbook, NutritionFileProblem>).value;
}

NutritionImportContext _context(
  ParsedNutritionWorkbook parsed, {
  NutritionState state = const NutritionState(),
  String batchId = 'batch-1',
  Map<String, PersonChoice>? choices,
  Set<String> updateFoods = const {},
}) => NutritionImportContext(
  householdId: _hid,
  batchId: batchId,
  state: state,
  now: _now,
  choices: choices ?? defaultPersonChoices(parsed, state),
  updateFoods: updateFoods,
);

NutritionState _applied(NutritionState state, NutritionImportPlan plan) {
  var next = state;
  for (final change in plan.changes) {
    next = next.withChange(change);
  }
  return next;
}

NutritionState _withDeleted(NutritionState state, DateTime deletedAt) =>
    state.copyWith(
      foods: {
        for (final e in state.foods.entries)
          e.key: e.value.copyWith(deletedAt: deletedAt),
      },
      profiles: {
        for (final e in state.profiles.entries)
          e.key: e.value.copyWith(deletedAt: deletedAt),
      },
      items: {
        for (final e in state.items.entries)
          e.key: e.value.copyWith(deletedAt: deletedAt),
      },
      weights: {
        for (final e in state.weights.entries)
          e.key: e.value.copyWith(deletedAt: deletedAt),
      },
    );

ParsedNutritionWorkbook _onePerson(
  ParsedNutritionWorkbook source, {
  required bool withProfile,
  int copies = 1,
}) {
  final person = source.people.first;
  return ParsedNutritionWorkbook(
    foodSheet: source.foodSheet,
    foods: source.foods,
    invalidFoodNames: const {},
    issues: const [],
    people: [
      ParsedPerson(
        key: person.key,
        name: person.name,
        planSheet: person.planSheet,
        rows: [for (var i = 0; i < copies; i++) person.rows.first],
        profile: withProfile ? person.profile : null,
        profileSheet: withProfile ? person.profileSheet : null,
      ),
    ],
  );
}

void main() {
  final sample = _parse('nutrition_family_sample.xlsx');
  final errors = _parse('nutrition_family_errors.xlsx');
  final rowsOfSample = [for (final p in sample.people) p.rows.length];
  final weightsOfSample = [for (final p in sample.people) p.weights.length];
  final totalRows = rowsOfSample.reduce((a, b) => a + b);

  group('planNutritionImport', () {
    test('plans profiles, foods, items and weights of the sample', () {
      final plan = planNutritionImport(sample, _context(sample));
      expect(plan.newProfiles, hasLength(2));
      expect(plan.newFoods, 30);
      expect(plan.newItems, totalRows);
      expect(plan.newWeights, 12);
      expect(plan.existing, 0);
      expect(plan.issues, isEmpty);
      expect(plan.blocked, isFalse);
      expect(plan.rowCount, 2 + 30 + totalRows + 12);
      expect(plan.batchIds, {'batch-1'});
      expect(plan.changes.first, isA<ProfileChange>());
      expect(plan.changes.last, isA<WeightChange>());
      expect(plan.changes.map((c) => c.id).toSet(), hasLength(plan.rowCount));
    });

    test('every record carries the batch and every item origin import', () {
      final plan = planNutritionImport(sample, _context(sample));
      for (final change in plan.changes) {
        switch (change) {
          case FoodChange(:final food):
            expect(food.importBatchId, 'batch-1');
          case ProfileChange(:final profile):
            expect(profile.importBatchId, 'batch-1');
            expect(profile.consentId, '');
          case PlanItemChange(:final item):
            expect(item.importBatchId, 'batch-1');
            expect(item.origin, ItemOrigin.import);
            expect(item.unplanned && item.status != ItemStatus.eaten, isFalse);
          case WeightChange(:final entry):
            expect(entry.importBatchId, 'batch-1');
          case TickChange():
            fail('no tick is imported');
        }
      }
    });

    test('uses UUID v5 IDs that depend on the household', () {
      final plan = planNutritionImport(sample, _context(sample));
      final profile = plan.newProfiles.first;
      expect(profile.id, nutritionProfileImportId(_hid, 'nguoi a'));
      final other = planNutritionImport(
        sample,
        NutritionImportContext(
          householdId: 'h2',
          batchId: 'b',
          state: const NutritionState(),
          now: _now,
          choices: defaultPersonChoices(sample, const NutritionState()),
        ),
      );
      expect(other.newProfiles.first.id, isNot(profile.id));
    });

    test('importing the same file again plans nothing', () {
      final first = planNutritionImport(sample, _context(sample));
      final state = _applied(const NutritionState(), first);
      final again = planNutritionImport(
        sample,
        _context(sample, state: state, batchId: 'batch-2'),
      );
      expect(again.hasRows, isFalse);
      expect(again.rowCount, 0);
      expect(again.newProfiles, isEmpty);
      expect(again.existing, 30 + first.newItems + first.newWeights);
      expect(again.foodConflicts, isEmpty);
      expect(again.batchIds, isEmpty);
    });

    test('a food that differs keeps the app version by default', () {
      final app = fixtures
          .food(id: 'f-app')
          .copyWith(
            name: 'cơm TRẮNG',
            unit: 'bát',
            gramsPerUnit: 160,
            kcalPer100g: 500,
            proteinPer100g: 2.7,
            carbPer100g: 28,
            fatPer100g: 0.3,
            importBatchId: 'old',
          );
      final state = const NutritionState().copyWith(foods: {'f-app': app});
      final plan = planNutritionImport(sample, _context(sample, state: state));
      expect(plan.foodConflicts, hasLength(1));
      expect(plan.foodConflicts.single.app.id, 'f-app');
      expect(plan.updatedFoods, 0);
      expect(plan.newFoods, 29);
      expect(plan.existing, 1);
      expect(
        plan.changes.whereType<FoodChange>().every(
          (c) => c.op == WriteOp.create,
        ),
        isTrue,
      );
      // Items of the food point at the app's food.
      expect(
        plan.changes.whereType<PlanItemChange>().any(
          (c) => c.item.foodId == 'f-app',
        ),
        isTrue,
      );
    });

    test('"update from the file" is a normal update that keeps the batch', () {
      final app = fixtures
          .food(id: 'f-app')
          .copyWith(
            name: 'Cơm trắng',
            unit: 'bát',
            gramsPerUnit: 100,
            kcalPer100g: 500,
            importBatchId: 'old',
            sortOrder: 7,
          );
      final state = const NutritionState().copyWith(foods: {'f-app': app});
      final plan = planNutritionImport(
        sample,
        _context(sample, state: state, updateFoods: {'com trang'}),
      );
      expect(plan.updatedFoods, 1);
      final update = plan.changes.whereType<FoodChange>().singleWhere(
        (c) => c.op == WriteOp.update,
      );
      expect(update.food.id, 'f-app');
      expect(update.food.kcalPer100g, 130);
      expect(update.food.gramsPerUnit, 160);
      expect(update.food.importBatchId, 'old');
      expect(update.food.sortOrder, 7);
      // The updated food is not undone with the new batch.
      final undone = nutritionImportUndoChanges(
        _applied(state, plan),
        plan.batchIds,
      );
      expect(
        undone.whereType<FoodChange>().any((c) => c.id == 'f-app'),
        isFalse,
      );
    });

    test('"Bỏ qua người này" plans none of the rows of that person', () {
      final plan = planNutritionImport(
        sample,
        _context(
          sample,
          choices: {
            sample.people.first.key: const SkipPerson(),
            sample.people.last.key: const NewProfile(),
          },
        ),
      );
      expect(plan.newProfiles, hasLength(1));
      expect(plan.newItems, rowsOfSample.last);
      expect(plan.newWeights, weightsOfSample.last);
      expect(plan.people.first.profileId, isNull);
      expect(plan.people.first.items, 0);
    });

    test('a person mapped to a profile adds rows and no profile', () {
      final own = fixtures.profile(id: 'own');
      final state = const NutritionState().copyWith(profiles: {'own': own});
      final plan = planNutritionImport(
        sample,
        _context(
          sample,
          state: state,
          choices: {
            sample.people.first.key: const ExistingProfile('own'),
            sample.people.last.key: const NewProfile(membershipId: 'm2'),
          },
        ),
      );
      expect(plan.newProfiles, hasLength(1));
      expect(plan.newProfiles.single.membershipId, 'm2');
      final toOwn = plan.changes.whereType<PlanItemChange>().where(
        (c) => c.item.profileId == 'own',
      );
      expect(toOwn.length, rowsOfSample.first);
      expect(
        plan.changes.whereType<WeightChange>().where(
          (c) => c.entry.profileId == 'own',
        ),
        hasLength(weightsOfSample.first),
      );
      expect(
        plan.changes.whereType<ProfileChange>().any((c) => c.id == 'own'),
        isFalse,
      );
    });

    test('the same plan row twice gets two IDs in file order', () {
      final doubled = _onePerson(sample, withProfile: true, copies: 2);
      final plan = planNutritionImport(doubled, _context(doubled));
      final items = plan.changes.whereType<PlanItemChange>().toList();
      expect(items, hasLength(2));
      expect(items.first.id, isNot(items.last.id));
    });

    test('reports the unknown dish and keeps the good rows', () {
      final plan = planNutritionImport(errors, _context(errors));
      final unknown = plan.issues.where(
        (i) => i.reason == NutritionRowReason.unknownDish,
      );
      expect(unknown, hasLength(2));
      expect(unknown.every((i) => i.row > 3 && i.sheet.isNotEmpty), isTrue);
      expect(plan.errors.length, plan.issues.length);
      final good = errors.people
          .map((p) => p.rows.length)
          .reduce((a, b) => a + b);
      expect(plan.newItems, good - 2);
    });

    test('a dish that is in the household foods is known', () {
      final extra = fixtures
          .food(id: 'f-x')
          .copyWith(name: 'Món không có trong danh sách');
      final state = const NutritionState().copyWith(foods: {'f-x': extra});
      final plan = planNutritionImport(errors, _context(errors, state: state));
      expect(
        plan.issues.where((i) => i.reason == NutritionRowReason.unknownDish),
        isEmpty,
      );
    });

    test('a person without a usable profile block is blocked', () {
      final broken = _onePerson(sample, withProfile: false);
      final plan = planNutritionImport(broken, _context(broken));
      expect(plan.blocked, isTrue);
      expect(plan.people.single.problem, PersonProblem.profileIncomplete);
      expect(plan.newItems, 0);
      expect(plan.issues.single.reason, NutritionRowReason.profileIncomplete);
    });

    test('a member that has a profile cannot get a second one', () {
      final taken = fixtures.profile(id: 'taken').copyWith(membershipId: 'm1');
      final state = const NutritionState().copyWith(profiles: {'taken': taken});
      final plan = planNutritionImport(
        sample,
        _context(
          sample,
          state: state,
          choices: {
            sample.people.first.key: const NewProfile(membershipId: 'm1'),
            sample.people.last.key: const SkipPerson(),
          },
        ),
      );
      expect(plan.people.first.problem, PersonProblem.profileUnavailable);
      expect(plan.blocked, isTrue);
    });

    test('the limit of ten profiles blocks a new one', () {
      final profiles = {
        for (var i = 0; i < 10; i++) 'p$i': fixtures.profile(id: 'p$i'),
      };
      final state = const NutritionState().copyWith(profiles: profiles);
      final plan = planNutritionImport(
        sample,
        _context(
          sample,
          state: state,
          choices: {
            sample.people.first.key: const NewProfile(),
            sample.people.last.key: const SkipPerson(),
          },
        ),
      );
      expect(plan.people.first.problem, PersonProblem.profileUnavailable);
    });

    test('a deleted profile as the target is unavailable', () {
      final gone = fixtures.profile(id: 'gone', deletedAt: _now);
      final state = const NutritionState().copyWith(profiles: {'gone': gone});
      final plan = planNutritionImport(
        sample,
        _context(
          sample,
          state: state,
          choices: {
            sample.people.first.key: const ExistingProfile('gone'),
            sample.people.last.key: const SkipPerson(),
          },
        ),
      );
      expect(plan.people.first.problem, PersonProblem.profileUnavailable);
    });

    test('two people on the same profile: the later one is blocked', () {
      final own = fixtures.profile(id: 'own');
      final state = const NutritionState().copyWith(profiles: {'own': own});
      final plan = planNutritionImport(
        sample,
        _context(
          sample,
          state: state,
          choices: {
            sample.people.first.key: const ExistingProfile('own'),
            sample.people.last.key: const ExistingProfile('own'),
          },
        ),
      );
      expect(plan.people.first.problem, isNull);
      expect(plan.people.last.problem, PersonProblem.profileUnavailable);
      expect(plan.blocked, isTrue);
      expect(plan.newItems, rowsOfSample.first);
      expect(plan.newWeights, weightsOfSample.first);
      final ids = plan.changes.map((c) => c.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('a deleted food that cannot be restored is not used by rows', () {
      final foodId = nutritionFoodImportId(_hid, 'com trang');
      final gone = fixtures
          .food(id: foodId)
          .copyWith(
            name: 'Cơm trắng',
            importBatchId: 'old',
            deletedAt: DateTime.utc(2026, 10),
          );
      final state = const NutritionState().copyWith(foods: {foodId: gone});
      final plan = planNutritionImport(sample, _context(sample, state: state));
      expect(plan.newFoods, 29);
      expect(
        plan.changes.whereType<PlanItemChange>().any(
          (c) => c.item.foodId == foodId,
        ),
        isFalse,
      );
      final unknown = plan.issues.where(
        (i) => i.reason == NutritionRowReason.unknownDish,
      );
      expect(unknown, isNotEmpty);
      expect(plan.newItems + unknown.length, totalRows);
    });

    test('the default choice maps a person to the profile of that name', () {
      final named = fixtures.profile(id: 'a').copyWith(displayName: 'NGƯỜI a');
      final state = const NutritionState().copyWith(profiles: {'a': named});
      final choices = defaultPersonChoices(sample, state);
      expect(choices[sample.people.first.key], const ExistingProfile('a'));
      expect(choices[sample.people.last.key], const NewProfile());
    });
  });

  group('after an undo', () {
    test('importing again restores the deleted records', () {
      final first = planNutritionImport(sample, _context(sample));
      final imported = _applied(const NutritionState(), first);
      final undone = _withDeleted(imported, _now);
      final again = planNutritionImport(
        sample,
        _context(sample, state: undone, batchId: 'batch-2'),
      );
      expect(again.rowCount, first.rowCount);
      expect(again.changes.every((c) => c.op == WriteOp.restore), isTrue);
      expect(again.batchIds, {'batch-1'});
    });

    test('a record deleted over 30 days ago stays where it is', () {
      final first = planNutritionImport(sample, _context(sample));
      final imported = _applied(const NutritionState(), first);
      final state = _withDeleted(imported, DateTime.utc(2026, 10));
      final again = planNutritionImport(sample, _context(sample, state: state));
      expect(again.newItems, 0);
    });
  });

  group('nutritionImportBatches and undo', () {
    test('lists the live records of each import', () {
      final first = planNutritionImport(sample, _context(sample));
      final state = _applied(const NutritionState(), first);
      final batches = nutritionImportBatches(state);
      expect(batches, hasLength(1));
      final batch = batches.single;
      expect(batch.batchId, 'batch-1');
      expect(batch.foods, 30);
      expect(batch.profiles, 2);
      expect(batch.items, first.newItems);
      expect(batch.weights, 12);
      expect(batch.firstDay, isNotNull);
      expect(batch.liveCount, first.rowCount);
    });

    test('lists the newest import first and leaves out an undone one', () {
      final first = planNutritionImport(sample, _context(sample));
      final state = _applied(const NutritionState(), first);
      final later = state.copyWith(
        items: {
          'late': fixtures
              .item(id: 'late')
              .copyWith(importBatchId: 'batch-9', editedAt: DateTime.utc(2027)),
        },
      );
      final merged = state.copyWith(items: {...state.items, ...later.items});
      expect(nutritionImportBatches(merged).first.batchId, 'batch-9');
      expect(nutritionImportBatches(_withDeleted(state, _now)), isEmpty);
    });

    test('undo deletes the items, weights, foods and profiles of a batch', () {
      final first = planNutritionImport(sample, _context(sample));
      final state = _applied(const NutritionState(), first);
      final changes = nutritionImportUndoChanges(state, {'batch-1'});
      expect(changes, hasLength(first.rowCount));
      expect(changes.every((c) => c.op == WriteOp.delete), isTrue);
      expect(changes.first, isA<PlanItemChange>());
      expect(changes.last, isA<ProfileChange>());
      expect(nutritionImportUndoChanges(state, {'other'}), isEmpty);
    });
  });
}
