import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_write_plan.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';

import '../../../domain/nutrition/nutrition_fixtures.dart';

final DateTime _now = DateTime.utc(2026, 12, 14, 9);

NutritionWritePlanner _planner({int docsPerBatch = 10}) {
  var count = 0;
  return NutritionWritePlanner(
    householdId: 'h1',
    uid: 'u1',
    clock: () => _now,
    newWriteId: () => 'w${++count}',
    docsPerBatch: docsPerBatch,
  );
}

List<NutritionPlannedBatch> _plan(
  List<NutritionChange> changes, {
  int docsPerBatch = 10,
}) => switch (_planner(docsPerBatch: docsPerBatch).plan(changes)) {
  Ok(:final value) => value,
  Err(:final error) => throw StateError('$error'),
};

void main() {
  test('a create sets the whole document with the full AD-12 field set', () {
    final batch = _plan([FoodChange.create(food())]).single;
    final write = batch.writes.single;
    expect(write.path, 'households/h1/nutrition_foods/f1');
    expect(write.merge, isFalse);
    expect(write.data['write_op'], 'create');
    expect(write.data['write_id'], 'w1');
    expect(write.data['edited_at'], _now);
    expect(write.data['updated_by'], 'u1');
    expect(write.data['schema_version'], ledgerSchemaVersion);
    expect(write.data['server_updated_at'], same(serverTime));
    expect(write.data['created_by'], 'u1');
    expect(write.data['created_at'], _now);
    expect(write.data['deleted_at'], isNull);
    expect(write.data, contains('deleted_at'));
    final stamped = batch.changes.single as FoodChange;
    expect(stamped.food.editedAt, _now);
    expect(stamped.food.createdBy, 'u1');
  });

  test('an update merges and leaves the creator alone', () {
    final write = _plan([PlanItemChange.update(item())]).single.writes.single;
    expect(write.merge, isTrue);
    expect(write.data['write_op'], 'update');
    expect(write.data, isNot(contains('created_by')));
    expect(write.data, isNot(contains('created_at')));
  });

  test('a delete stamps deleted_at and a restore clears it', () {
    final deleted = _plan([ProfileChange.delete(profile())]).single;
    expect(deleted.writes.single.data['deleted_at'], _now);
    expect(deleted.writes.single.data['write_op'], 'delete');
    final restored = _plan([
      ProfileChange.restore(
        profile(deletedAt: _now.subtract(const Duration(days: 29))),
      ),
    ]).single;
    expect(restored.writes.single.data['deleted_at'], isNull);
    expect(restored.writes.single.data['write_op'], 'restore');
  });

  test('a restore after 30 days is a conflict', () {
    final result = _planner().plan([
      FoodChange.restore(
        food(deletedAt: _now.subtract(const Duration(days: 31))),
      ),
    ]);
    expect(result, isA<Err<List<NutritionPlannedBatch>, Failure>>());
    expect((result as Err).error, isA<ConflictFailure>());
  });

  test('a restore of a live document is invalid', () {
    final result = _planner().plan([FoodChange.restore(food())]);
    expect((result as Err).error, isA<InvalidDataFailure>());
  });

  test('an unplanned item must be eaten', () {
    final result = _planner().plan([
      PlanItemChange.create(item(unplanned: true)),
    ]);
    expect((result as Err).error, isA<InvalidDataFailure>());
    expect(
      _planner().plan([
        PlanItemChange.create(item(unplanned: true, status: ItemStatus.eaten)),
      ]),
      isA<Ok<List<NutritionPlannedBatch>, Failure>>(),
    );
  });

  test('changes split into batches, one write_id each', () {
    final batches = _plan([
      for (var i = 0; i < 25; i++) PlanItemChange.create(item(id: 'i$i')),
    ]);
    expect(batches.map((batch) => batch.writes.length), [10, 10, 5]);
    expect(batches.map((batch) => batch.writeId), ['w1', 'w2', 'w3']);
    for (final batch in batches) {
      expect(batch.writes.map((write) => write.data['write_id']).toSet(), {
        batch.writeId,
      });
    }
  });

  test('a tick can be created then updated with the same ID', () {
    final tick = ShoppingTick(
      id: 't1',
      rangeKey: '202612011-202612074',
      foodId: 'f1',
      bought: true,
      editedAt: _now,
    );
    final created = _plan([TickChange.create(tick)]).single.writes.single;
    final updated = _plan([TickChange.update(tick)]).single.writes.single;
    expect(created.path, updated.path);
    expect(created.merge, isFalse);
    expect(updated.merge, isTrue);
    expect(updated.data['bought'], isTrue);
  });
}
