import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_store.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';

import '../../domain/nutrition/nutrition_fixtures.dart';

const NutritionScope _scope = NutritionScope(householdId: 'h1', uid: 'u1');

DateTime _clockTime = DateTime.utc(2026, 12, 14, 9);

/// Lets queued stream events run.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

final class _Device {
  new(MemoryNutritionServer server)
    : backend = MemoryNutritionBackend(server, clock: () => _clockTime) {
    store = NutritionStore(backend.repository(_scope));
    writer = OptimisticNutritionWriter(backend.writer(_scope), store);
  }

  final MemoryNutritionBackend backend;
  late final NutritionStore store;
  late final NutritionWriter writer;

  NutritionState get state => store.current;

  Future<List<NutritionBatch>> write(List<NutritionChange> changes) async {
    final result = await writer.write(changes);
    await _settle();
    return switch (result) {
      Ok(:final value) => value,
      Err(:final error) => throw StateError('$error'),
    };
  }
}

void main() {
  late MemoryNutritionServer server;

  setUp(() {
    _clockTime = DateTime.utc(2026, 12, 14, 9);
    server = MemoryNutritionServer();
  });

  test('a write shows in the store and on the server', () async {
    final device = _Device(server);
    final batches = await device.write([FoodChange.create(food())]);
    expect(device.state.foods['f1']?.name, 'Món thử');
    expect(device.state.foods['f1']?.createdBy, 'u1');
    expect((await batches.single.confirmed).isOk, isTrue);
    expect(server.documents('nutrition_foods')['f1']?['write_op'], 'create');
    expect(device.state.isPending('f1'), isFalse);
    await device.store.dispose();
  });

  test('an offline write shows at once, pending, then settles', () async {
    final device = _Device(server);
    device.backend.setOnline(online: false);
    final batches = await device.write([
      FoodChange.create(food()),
      PlanItemChange.create(item()),
    ]);
    expect(device.state.foods, contains('f1'));
    expect(device.state.items, contains('i1'));
    expect(device.state.isPending('f1'), isTrue);
    expect(server.documents('nutrition_foods'), isEmpty);

    device.backend.setOnline(online: true);
    expect((await batches.single.confirmed).isOk, isTrue);
    await _settle();
    expect(server.documents('nutrition_foods'), contains('f1'));
    expect(device.state.isPending('f1'), isFalse);
    expect(device.state.fromServer, isTrue);
    await device.store.dispose();
  });

  test('device B sees the tick device A set, on the same document', () async {
    final a = _Device(server);
    final b = _Device(server);
    final tick = ShoppingTick(
      id: 'tick-1',
      rangeKey: '202612141-202612204',
      foodId: 'f1',
      bought: true,
      editedAt: _clockTime,
    );
    await a.write([TickChange.create(tick)]);
    await _settle();
    expect(b.state.ticks['tick-1']?.bought, isTrue);

    _clockTime = _clockTime.add(const Duration(minutes: 1));
    await b.write([TickChange.update(tick.copyWith(bought: false))]);
    await _settle();
    expect(server.documents('nutrition_shopping_ticks'), hasLength(1));
    expect(a.state.ticks['tick-1']?.bought, isFalse);
    await a.store.dispose();
    await b.store.dispose();
  });

  test('creating the same tick twice is taken, not rejected', () async {
    final a = _Device(server);
    final b = _Device(server);
    final tick = ShoppingTick(
      id: 'tick-1',
      rangeKey: '202612141-202612204',
      foodId: 'f1',
      bought: true,
      editedAt: _clockTime,
    );
    await a.write([TickChange.create(tick)]);
    final second = await b.write([TickChange.create(tick)]);
    expect((await second.single.confirmed).isOk, isTrue);
    await a.store.dispose();
    await b.store.dispose();
  });

  test('an update with an older edited_at is refused and not shown', () async {
    final device = _Device(server);
    await device.write([FoodChange.create(food())]);
    _clockTime = _clockTime.add(const Duration(hours: 1));
    await device.write([FoodChange.update(food().copyWith(name: 'Mới'))]);
    expect(device.state.foods['f1']?.name, 'Mới');

    _clockTime = _clockTime.subtract(const Duration(minutes: 30));
    final batches = await device.write([
      FoodChange.update(food().copyWith(name: 'Cũ')),
    ]);
    final outcome = await batches.single.confirmed;
    expect(outcome, isA<Err<void, Failure>>());
    expect((outcome as Err).error, isA<SyncRejectedFailure>());
    await _settle();
    expect(device.state.foods['f1']?.name, 'Mới');
    expect(server.documents('nutrition_foods')['f1']?['name'], 'Mới');
    await device.store.dispose();
  });

  test('a deleted profile hides its items but not its foods', () async {
    final device = _Device(server);
    await device.write([
      ProfileChange.create(profile()),
      FoodChange.create(food()),
      PlanItemChange.create(item()),
    ]);
    expect(device.state.visibleItems.map((i) => i.id), ['i1']);

    _clockTime = _clockTime.add(const Duration(minutes: 5));
    await device.write([ProfileChange.delete(profile())]);
    expect(device.state.visibleItems, isEmpty);
    expect(device.state.items, contains('i1'));

    _clockTime = _clockTime.add(const Duration(minutes: 5));
    await device.write([FoodChange.delete(food())]);
    expect(device.state.foods['f1']?.deletedAt, isNotNull);
    expect(device.state.liveFoods, isEmpty);
    await device.store.dispose();
  });

  test('a delete then a restore within 30 days brings the item back', () async {
    final device = _Device(server);
    await device.write([
      ProfileChange.create(profile()),
      PlanItemChange.create(item()),
    ]);
    _clockTime = _clockTime.add(const Duration(days: 1));
    await device.write([PlanItemChange.delete(item())]);
    expect(device.state.visibleItems, isEmpty);

    _clockTime = _clockTime.add(const Duration(days: 20));
    final deleted = device.state.items['i1']!;
    expect(deleted.deletedAt, isNotNull);
    await device.write([PlanItemChange.restore(deleted)]);
    expect(device.state.visibleItems.map((i) => i.id), ['i1']);
    expect(
      server.documents('nutrition_plan_items')['i1']?['deleted_at'],
      isNull,
    );
    await device.store.dispose();
  });

  test('a restore after 30 days is refused by the writer', () async {
    final device = _Device(server);
    await device.write([PlanItemChange.create(item())]);
    await device.write([PlanItemChange.delete(item())]);
    final deleted = device.state.items['i1']!;
    _clockTime = _clockTime.add(const Duration(days: 31));
    final result = await device.writer.write([PlanItemChange.restore(deleted)]);
    expect(result, isA<Err<List<NutritionBatch>, Failure>>());
    expect((result as Err).error, isA<ConflictFailure>());
    await device.store.dispose();
  });

  test(
    'the server refuses a restore past 30 days that skipped the writer',
    () async {
      final device = _Device(server);
      await device.write([PlanItemChange.create(item())]);
      await device.write([PlanItemChange.delete(item())]);
      final deleted = device.state.items['i1']!;
      // A device whose clock is 31 days behind its own deletion time.
      _clockTime = _clockTime.add(const Duration(days: 31));
      final lateDevice = _Device(server);
      await _settle();
      final result = await lateDevice.writer.write([
        PlanItemChange.restore(deleted.copyWith(deletedAt: _clockTime)),
      ]);
      final outcome = await (result as Ok<List<NutritionBatch>, Failure>)
          .value
          .single
          .confirmed;
      expect(outcome.isErr, isTrue);
      await device.store.dispose();
      await lateDevice.store.dispose();
    },
  );

  test('a rejected batch is dropped from the store', () async {
    final device = _Device(server);
    // Updating a document the server does not have is refused.
    final batches = await device.write([FoodChange.update(food())]);
    expect((await batches.single.confirmed).isErr, isTrue);
    await _settle();
    expect(device.state.foods, isEmpty);
    await device.store.dispose();
  });

  test('the store stops listening when disposed', () async {
    final device = _Device(server);
    final states = <NutritionState>[];
    final subscription = device.store.watch().listen(states.add);
    await _settle();
    await device.store.dispose();
    final before = states.length;
    await MemoryNutritionBackend(
      server,
      clock: () => _clockTime,
    ).writer(_scope).write([FoodChange.create(food())]);
    await _settle();
    expect(states.length, before);
    await subscription.cancel();
  });
}
