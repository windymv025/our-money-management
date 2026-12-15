import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_item_use_cases.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import 'nutrition_fixtures.dart' as fixtures;

const _scope = NutritionScope(householdId: 'h1', uid: 'u1');

T _ok<T extends Object>(Result<T, Failure> result) =>
    (result as Ok<T, Failure>).value;

Failure _failure<T extends Object>(Result<T, Failure> result) =>
    (result as Err<T, Failure>).error;

void main() {
  late MemoryNutritionServer server;
  late MemoryNutritionBackend backend;
  late NutritionMealUseCases useCases;
  late NutritionWriter writer;
  var clock = DateTime.utc(2026, 12, 14, 8);
  var counter = 0;

  /// Every write happens a minute after the one before, so an update is
  /// always later than the document it changes.
  DateTime tick() => clock = clock.add(const Duration(minutes: 1));

  setUp(() {
    clock = DateTime.utc(2026, 12, 14, 8);
    counter = 0;
    server = MemoryNutritionServer();
    backend = MemoryNutritionBackend(server, clock: tick);
    writer = backend.writer(_scope);
    useCases = NutritionMealUseCases(
      writer: writer,
      newItemId: () => 'n${++counter}',
    );
  });

  Map<String, Map<String, Object?>> stored() =>
      server.documents(nutritionPlanItemsCollection);

  final day = CalendarDay(2026, 12, 14);
  final food = fixtures.food();
  final gramFood = fixtures.food(id: 'g1', unit: 'g', gramsPerUnit: 1);

  Future<MealPlanItem> seed(MealPlanItem item) async {
    final result = await writer.write([PlanItemChange.create(item)]);
    expect(result, isA<Ok<List<NutritionBatch>, Failure>>());
    return item;
  }

  MealPlanItem planned({
    String id = 'i1',
    String profileId = 'p1',
    CalendarDay? on,
    MealType meal = MealType.lunch,
    double quantity = 1,
    ItemStatus status = ItemStatus.open,
    bool unplanned = false,
    DateTime? deletedAt,
  }) => fixtures
      .item(
        id: id,
        profileId: profileId,
        occurredOn: on ?? day,
        quantity: quantity,
        status: status,
        unplanned: unplanned,
        deletedAt: deletedAt,
      )
      .copyWith(meal: meal);

  group('rules', () {
    test('the status cycles open, eaten, skipped, open', () {
      expect(nextItemStatus(ItemStatus.open), ItemStatus.eaten);
      expect(nextItemStatus(ItemStatus.eaten), ItemStatus.skipped);
      expect(nextItemStatus(ItemStatus.skipped), ItemStatus.open);
    });

    test('the step is 0.5, and 10 for grams', () {
      expect(mealQuantityStep('bát'), 0.5);
      expect(mealQuantityStep('g'), 10);
      expect(mealQuantityStep(' G '), 10);
    });

    test('the quantity buttons stay inside the range', () {
      expect(steppedQuantity(10000, 'bát', up: true), 10000);
      expect(steppedQuantity(9999.8, 'bát', up: true), 10000);
      expect(steppedQuantity(0.5, 'bát', up: false), 0.5);
      expect(steppedQuantity(5, 'g', up: false), 5);
      expect(steppedQuantity(1, 'bát', up: true), 1.5);
      expect(steppedQuantity(200, 'g', up: false), 190);
    });

    test('a valid quantity is above 0 and at most 10000', () {
      expect(mealQuantityValid(0), isFalse);
      expect(mealQuantityValid(-1), isFalse);
      expect(mealQuantityValid(0.01), isTrue);
      expect(mealQuantityValid(10000), isTrue);
      expect(mealQuantityValid(10000.5), isFalse);
      expect(mealQuantityValid(double.nan), isFalse);
    });

    test('the default quantity is the suggested portion in the unit', () {
      // 150 g per bát, no portion: one bát.
      expect(defaultMealQuantity(food), 1);
      expect(defaultMealQuantity(food.copyWith(portionG: 225)), 1.5);
      expect(defaultMealQuantity(gramFood.copyWith(portionG: 120)), 120);
      expect(defaultMealQuantity(gramFood), 1);
    });

    test('who may edit which item', () {
      ItemEditRight right({required bool all, String? own, String of = 'p1'}) =>
          itemEditRight(canEditAll: all, ownProfileId: own, profileId: of);
      expect(right(all: true), ItemEditRight.full);
      expect(right(all: true, own: 'p2'), ItemEditRight.full);
      expect(right(all: false, own: 'p1'), ItemEditRight.own);
      expect(right(all: false, own: 'p2'), ItemEditRight.none);
      expect(right(all: false), ItemEditRight.none);
      expect(
        canEditItem(canEditAll: false, ownProfileId: 'p1', profileId: 'p1'),
        isTrue,
      );
      expect(
        canEditItem(canEditAll: false, ownProfileId: 'p1', profileId: 'p2'),
        isFalse,
      );
    });
  });

  group('status', () {
    test('cycles through the three statuses and back', () async {
      var item = await seed(planned());
      for (final expected in [
        ItemStatus.eaten,
        ItemStatus.skipped,
        ItemStatus.open,
      ]) {
        item = _ok(await useCases.cycleStatus(item));
        expect(item.status, expected);
        expect(stored()['i1']!['status'], expected.wireName);
      }
    });

    test('an unplanned item has no status to change', () async {
      final item = await seed(
        planned(unplanned: true, status: ItemStatus.eaten),
      );
      final result = await useCases.cycleStatus(item);
      expect(_failure(result), isA<InvalidDataFailure>());
      expect(stored()['i1']!['status'], 'eaten');
    });

    test('a deleted item is not found', () async {
      final item = await seed(planned());
      final deleted = _ok(await useCases.delete(item));
      final result = await useCases.cycleStatus(deleted);
      expect(_failure(result), isA<NotFoundFailure>());
    });
  });

  group('quantity and edit', () {
    test('writes a valid quantity', () async {
      final item = await seed(planned());
      final result = await useCases.setQuantity(item, 2.5);
      expect(_ok(result).quantity, 2.5);
      expect(stored()['i1']!['quantity'], 2.5);
    });

    test('out of range is invalid and writes nothing', () async {
      final item = await seed(planned(quantity: 2));
      for (final bad in [0.0, -1.0, 10000.5, double.nan]) {
        final result = await useCases.setQuantity(item, bad);
        expect(_failure(result), isA<InvalidDataFailure>());
      }
      expect(stored()['i1']!['quantity'], 2);
    });

    test('edit takes the status, food, cooking and note', () async {
      final item = await seed(planned());
      final result = await useCases.edit(
        item,
        item.copyWith(
          status: ItemStatus.skipped,
          foodId: 'f2',
          cooking: '  hấp ',
          note: ' ',
          profileId: 'ignored',
        ),
      );
      final saved = _ok(result);
      expect(saved.status, ItemStatus.skipped);
      expect(saved.foodId, 'f2');
      expect(saved.cooking, 'hấp');
      expect(saved.note, isNull);
      expect(saved.profileId, 'p1');
      expect(stored()['i1']!['food_id'], 'f2');
      expect(stored()['i1']!['cooking'], 'hấp');
    });

    test('empty cooking and note clear the stored ones', () async {
      final item = await seed(planned().copyWith(cooking: 'nấu', note: 'ít'));
      expect(stored()['i1']!['cooking'], 'nấu');
      final saved = _ok(
        await useCases.edit(item, item.copyWith(cooking: '', note: '  ')),
      );
      expect(saved.cooking, isNull);
      expect(saved.note, isNull);
      expect(stored()['i1']!['cooking'], isNull);
      expect(stored()['i1']!['note'], isNull);
    });

    test('an unplanned item stays eaten', () async {
      final item = await seed(
        planned(unplanned: true, status: ItemStatus.eaten),
      );
      final result = await useCases.edit(
        item,
        item.copyWith(status: ItemStatus.skipped, quantity: 3),
      );
      expect(_ok(result).status, ItemStatus.eaten);
      expect(stored()['i1']!['quantity'], 3);
    });

    test('too long cooking or note is invalid', () async {
      final item = await seed(planned());
      final cooking = await useCases.edit(
        item,
        item.copyWith(cooking: 'x' * (mealCookingMaxLength + 1)),
      );
      expect(_failure(cooking), isA<InvalidDataFailure>());
      final note = await useCases.edit(
        item,
        item.copyWith(note: 'x' * (mealNoteMaxLength + 1)),
      );
      expect(_failure(note), isA<InvalidDataFailure>());
    });
  });

  group('delete and undo', () {
    test('soft-deletes, and restore brings it back', () async {
      final item = await seed(planned());
      final deleted = _ok(await useCases.delete(item));
      expect(deleted.deletedAt, isNotNull);
      expect(stored()['i1']!['deleted_at'], isNotNull);

      final restored = _ok(await useCases.restore(deleted));
      expect(restored.deletedAt, isNull);
      expect(stored()['i1']!['deleted_at'], isNull);
    });

    test('restore of a live item is invalid', () async {
      final item = await seed(planned());
      expect(_failure(await useCases.restore(item)), isA<InvalidDataFailure>());
    });
  });

  group('unplanned', () {
    test('adds an eaten, unplanned, manual item', () async {
      final result = await useCases.addUnplanned(
        profileId: 'p1',
        day: day,
        meal: MealType.snack,
        food: food,
        quantity: 2,
      );
      final item = _ok(result);
      expect(item.id, 'n1');
      expect(item.unplanned, isTrue);
      expect(item.status, ItemStatus.eaten);
      expect(item.origin, ItemOrigin.manual);
      final doc = stored()['n1']!;
      expect(doc['unplanned'], true);
      expect(doc['status'], 'eaten');
      expect(doc['origin'], 'manual');
      expect(doc['meal'], 'snack');
      expect(doc['occurred_on'], '2026-12-14');
      expect(doc['quantity'], 2);
    });

    test('a bad quantity or a deleted food writes nothing', () async {
      final bad = await useCases.addUnplanned(
        profileId: 'p1',
        day: day,
        meal: MealType.snack,
        food: food,
        quantity: 0,
      );
      expect(_failure(bad), isA<InvalidDataFailure>());
      final gone = await useCases.addUnplanned(
        profileId: 'p1',
        day: day,
        meal: MealType.snack,
        food: food.copyWith(deletedAt: DateTime.utc(2026, 12)),
        quantity: 1,
      );
      expect(_failure(gone), isA<NotFoundFailure>());
      expect(stored(), isEmpty);
    });
  });

  group('plan', () {
    test('2 people and 2 foods write 4 open items in one batch', () async {
      final batches = <NutritionBatch>[];
      final recording = NutritionMealUseCases(
        writer: _Recording(writer, batches),
        newItemId: () => 'n${++counter}',
      );
      final other = fixtures.food(id: 'f2', unit: 'quả', gramsPerUnit: 60);
      final result = await recording.addToPlan(
        day: day.addDays(1),
        meal: MealType.dinner,
        profileIds: ['p1', 'p2'],
        lines: [(food: food, quantity: 1), (food: other, quantity: 2)],
      );
      expect(_ok(result), hasLength(4));
      expect(batches, hasLength(1));
      expect(batches.single.changes, hasLength(4));
      expect(stored(), hasLength(4));
      for (final doc in stored().values) {
        expect(doc['status'], 'open');
        expect(doc['unplanned'], false);
        expect(doc['occurred_on'], '2026-12-15');
        expect(doc['meal'], 'dinner');
        expect(doc['origin'], 'manual');
      }
      expect(
        {for (final doc in stored().values) doc['profile_id']},
        {'p1', 'p2'},
      );
    });

    test('nobody, no line, or a bad quantity writes nothing', () async {
      Future<Result<List<MealPlanItem>, Failure>> add({
        List<String> people = const ['p1'],
        List<MealLine>? lines,
      }) => useCases.addToPlan(
        day: day,
        meal: MealType.lunch,
        profileIds: people,
        lines: lines ?? [(food: food, quantity: 1)],
      );
      expect(_failure(await add(people: [])), isA<InvalidDataFailure>());
      expect(_failure(await add(lines: [])), isA<InvalidDataFailure>());
      expect(
        _failure(await add(lines: [(food: food, quantity: 20000)])),
        isA<InvalidDataFailure>(),
      );
      expect(stored(), isEmpty);
    });
  });

  group('copy a day', () {
    final next = day.addDays(1);
    final foods = {food.id: food};

    Future<List<MealPlanItem>> source() async => [
      await seed(
        planned(
          id: 'a',
          status: ItemStatus.eaten,
          quantity: 1.5,
        ).copyWith(cooking: 'nấu', note: 'ít muối', sortOrder: 3),
      ),
      await seed(planned(id: 'b', profileId: 'p2', meal: MealType.dinner)),
      await seed(planned(id: 'c', unplanned: true, status: ItemStatus.eaten)),
      await seed(planned(id: 'd', deletedAt: DateTime.utc(2026, 12, 2))),
    ];

    test('copies planned live items as open to the shown day', () async {
      final items = await source();
      final result = await useCases.copyDay(
        source: items,
        foods: foods,
        to: next,
      );
      final copies = _ok(result);
      expect(copies, hasLength(2));
      final byFood = {for (final c in copies) c.profileId: c};
      final first = byFood['p1']!;
      expect(first.status, ItemStatus.open);
      expect(first.unplanned, isFalse);
      expect(first.occurredOn, next);
      expect(first.quantity, 1.5);
      expect(first.cooking, 'nấu');
      expect(first.note, 'ít muối');
      expect(first.sortOrder, 3);
      expect(first.origin, ItemOrigin.manual);
      expect(first.importBatchId, isNull);
      // 4 seeded plus 2 copies; the unplanned and the deleted are not copied.
      expect(stored(), hasLength(6));
      final newDocs = [
        for (final entry in stored().entries)
          if (entry.key.startsWith('n')) entry.value,
      ];
      expect(
        newDocs.every((doc) => doc['occurred_on'] == '2026-12-15'),
        isTrue,
      );
      expect(newDocs.every((doc) => doc['status'] == 'open'), isTrue);
    });

    test('narrows to one person and one meal', () async {
      final items = await source();
      final person = await useCases.copyDay(
        source: items,
        foods: foods,
        to: next,
        profileIds: {'p2'},
      );
      expect(_ok(person).map((c) => c.profileId), ['p2']);
      final meal = await useCases.copyDay(
        source: items,
        foods: foods,
        to: next,
        meal: MealType.lunch,
      );
      expect(_ok(meal).map((c) => c.profileId), ['p1']);
    });

    test('copying a day onto itself is invalid and writes nothing', () async {
      final items = await source();
      final before = stored().length;
      final result = await useCases.copyDay(
        source: items,
        foods: foods,
        to: day,
      );
      expect(_failure(result), isA<InvalidDataFailure>());
      expect(stored(), hasLength(before));
    });

    test('items of a deleted or unknown food are not copied', () async {
      final items = await source();
      final deletedFood = await useCases.copyDay(
        source: items,
        foods: {food.id: food.copyWith(deletedAt: DateTime.utc(2026, 12))},
        to: next,
      );
      expect(_ok(deletedFood), isEmpty);
      final unknown = await useCases.copyDay(
        source: items,
        foods: const {},
        to: next,
      );
      expect(_ok(unknown), isEmpty);
    });

    test('nothing to copy writes nothing', () async {
      final items = await source();
      final before = stored().length;
      final result = await useCases.copyDay(
        source: items.where((item) => item.unplanned),
        foods: foods,
        to: next,
      );
      expect(_ok(result), isEmpty);
      expect(stored(), hasLength(before));
    });
  });

  group('offline', () {
    test('a status written offline shows as pending then syncs', () async {
      final item = await seed(planned());
      backend.setOnline(online: false);
      final result = await useCases.cycleStatus(item);
      expect(result, isA<Ok<MealPlanItem, Failure>>());
      // The server still holds the old status until the device is online.
      expect(stored()['i1']!['status'], 'open');
      backend.setOnline(online: true);
      await Future<void>.delayed(Duration.zero);
      expect(stored()['i1']!['status'], 'eaten');
    });
  });
}

/// Keeps the batches a writer returns.
final class _Recording implements NutritionWriter {
  new(this.inner, this.batches);

  final NutritionWriter inner;
  final List<NutritionBatch> batches;

  @override
  Future<Result<List<NutritionBatch>, Failure>> write(
    List<NutritionChange> changes,
  ) async {
    final result = await inner.write(changes);
    if (result case Ok(:final value)) batches.addAll(value);
    return result;
  }
}
