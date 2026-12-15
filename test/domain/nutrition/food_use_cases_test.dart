import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/food_use_cases.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';

import 'nutrition_fixtures.dart';

const _scope = NutritionScope(householdId: 'h1', uid: 'u1');

Failure _failure(Result<NutritionFood, Failure> result) =>
    (result as Err<NutritionFood, Failure>).error;

NutritionFood _ok(Result<NutritionFood, Failure> result) =>
    (result as Ok<NutritionFood, Failure>).value;

void main() {
  late MemoryNutritionServer server;
  late MemoryNutritionBackend backend;
  late NutritionFoodUseCases useCases;
  var clock = DateTime.utc(2026, 12, 14, 8);
  var counter = 0;

  setUp(() {
    clock = DateTime.utc(2026, 12, 14, 8);
    counter = 0;
    server = MemoryNutritionServer();
    backend = MemoryNutritionBackend(server, clock: () => clock);
    useCases = NutritionFoodUseCases(
      writer: backend.writer(_scope),
      newFoodId: () => 'f${++counter}',
    );
  });

  Map<String, Map<String, Object?>> stored() =>
      server.documents(nutritionFoodsCollection);

  NutritionFood draft({String name = 'Cơm trắng', String unit = 'bát'}) =>
      food(unit: unit).copyWith(id: 'draft', name: name);

  group('create', () {
    test('writes a valid food with a new ID', () async {
      final result = await useCases.create(draft(), existing: const []);
      expect(_ok(result).id, 'f1');
      expect(stored()['f1']!['name'], 'Cơm trắng');
      expect(stored()['f1']!['unit'], 'bát');
    });

    test('the unit g is stored as 1 gram per unit', () async {
      final result = await useCases.create(
        draft(unit: 'g').copyWith(gramsPerUnit: 77),
        existing: const [],
      );
      expect(_ok(result).gramsPerUnit, 1);
      expect(stored()['f1']!['grams_per_unit'], 1);
    });

    test('trims the text and drops empty optional text', () async {
      await useCases.create(
        draft(name: '  Cơm  ').copyWith(shortName: '  ', note: ' '),
        existing: const [],
      );
      expect(stored()['f1']!['name'], 'Cơm');
      expect(stored()['f1']!['short_name'], isNull);
    });

    test('out of range or empty writes nothing', () async {
      expect(
        _failure(
          await useCases.create(
            draft().copyWith(kcalPer100g: 1000),
            existing: const [],
          ),
        ),
        isA<InvalidDataFailure>(),
      );
      expect(
        _failure(await useCases.create(draft(name: ' '), existing: const [])),
        isA<InvalidDataFailure>(),
      );
      expect(stored(), isEmpty);
    });

    test('a duplicate name, however typed, writes nothing', () async {
      final first = _ok(await useCases.create(draft(), existing: const []));
      final result = await useCases.create(
        draft(name: ' cơm  TRẮNG '),
        existing: [first],
      );
      expect(_failure(result), isA<ConflictFailure>());
      expect(stored(), hasLength(1));
    });
  });

  group('update', () {
    test('saves the edit and keeps the ID', () async {
      final first = _ok(await useCases.create(draft(), existing: const []));
      clock = clock.add(const Duration(minutes: 1));
      final result = await useCases.update(
        first,
        first.copyWith(id: 'other', kcalPer100g: 130),
        existing: [first],
      );
      expect(_ok(result).id, first.id);
      expect(stored()['f1']!['kcal_per_100g'], 130.0);
      expect(stored(), hasLength(1));
    });

    test('keeping its own name is not a clash, taking another is', () async {
      final a = _ok(await useCases.create(draft(), existing: const []));
      final b = _ok(await useCases.create(draft(name: 'Phở'), existing: [a]));
      expect(
        await useCases.update(a, a, existing: [a, b]),
        isA<Ok<NutritionFood, Failure>>(),
      );
      expect(
        _failure(
          await useCases.update(
            b,
            b.copyWith(name: 'com trang'),
            existing: [a, b],
          ),
        ),
        isA<ConflictFailure>(),
      );
    });

    test('a deleted food cannot be edited', () async {
      final a = _ok(await useCases.create(draft(), existing: const []));
      final deleted = _ok(await useCases.delete(a));
      expect(
        _failure(await useCases.update(deleted, deleted, existing: const [])),
        isA<NotFoundFailure>(),
      );
    });
  });

  group('delete and restore', () {
    test('delete is soft and restore brings it back', () async {
      final a = _ok(await useCases.create(draft(), existing: const []));
      final deleted = _ok(await useCases.delete(a));
      expect(deleted.deletedAt, isNotNull);
      expect(stored()['f1']!['deleted_at'], isNotNull);

      final restored = await useCases.restore(deleted);
      expect(_ok(restored).deletedAt, isNull);
      expect(stored()['f1']!['deleted_at'], isNull);
    });

    test('restore after 30 days is a conflict', () async {
      final a = _ok(await useCases.create(draft(), existing: const []));
      final deleted = _ok(await useCases.delete(a));
      clock = clock.add(const Duration(days: 31));
      expect(_failure(await useCases.restore(deleted)), isA<ConflictFailure>());
      expect(stored()['f1']!['deleted_at'], isNotNull);
    });

    test('restore is a conflict when a live food took the name', () async {
      final a = _ok(await useCases.create(draft(), existing: const []));
      final deleted = _ok(await useCases.delete(a));
      final other = _ok(await useCases.create(draft(), existing: const []));
      expect(
        _failure(await useCases.restore(deleted, existing: [other])),
        isA<ConflictFailure>(),
      );
    });

    test('restoring a live food is invalid', () async {
      final a = _ok(await useCases.create(draft(), existing: const []));
      expect(_failure(await useCases.restore(a)), isA<InvalidDataFailure>());
    });
  });
}
