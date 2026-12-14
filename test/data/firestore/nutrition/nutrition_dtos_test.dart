import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_food_dto.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_plan_item_dto.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_profile_dto.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_settings_dto.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_weight_dto.dart';
import 'package:our_money/data/firestore/nutrition/shopping_tick_dto.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart' show WriteOp;
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import '../../../domain/nutrition/nutrition_fixtures.dart';

final DateTime _at = DateTime.utc(2026, 12, 14, 8);

WriteStamp _stamp() => WriteStamp(
  writeOp: WriteOp.create,
  writeId: 'w1',
  editedAt: _at,
  updatedBy: 'u1',
  serverUpdatedAt: DateTime.utc(2026, 12, 14, 8, 0, 1),
);

T _ok<T>(Result<T, Object?> result) => switch (result) {
  Ok(:final value) => value,
  Err() => throw StateError('expected Ok'),
};

void _protocolFields(Map<String, Object?> map) {
  for (final key in [
    ...LedgerFields.protocol,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
  ]) {
    expect(map, contains(key), reason: key);
  }
}

void main() {
  test('a food keeps its fields and the unknown ones', () {
    final dto = NutritionFoodDto.fromFood(
      food(),
      stamp: _stamp(),
      createdBy: 'u1',
      createdAt: _at,
    );
    final map = {...dto.toMap(), 'future_field': 'kept'};
    _protocolFields(map);
    final read = _ok(NutritionFoodDto.fromMap(map));
    expect(read.food.id, 'f1');
    expect(read.food.gramsPerUnit, 150);
    expect(read.food.createdBy, 'u1');
    expect(read.extra, {'future_field': 'kept'});
    expect(read.toMap()['future_field'], 'kept');
    expect(read.toMap(), map);
  });

  test('a food needs its required fields', () {
    final map = NutritionFoodDto.fromFood(food(), stamp: _stamp()).toMap()
      ..remove('name');
    expect(NutritionFoodDto.fromMap(map).isErr, isTrue);
    final badEnum = NutritionFoodDto.fromFood(food(), stamp: _stamp()).toMap()
      ..['shopping'] = 'sometimes';
    expect(NutritionFoodDto.fromMap(badEnum).isErr, isTrue);
  });

  test('a whole number read as int is a double', () {
    final map = NutritionFoodDto.fromFood(food(), stamp: _stamp()).toMap()
      ..['kcal_per_100g'] = 200;
    expect(_ok(NutritionFoodDto.fromMap(map)).food.kcalPer100g, 200.0);
  });

  test('a profile round trips with the day as text', () {
    final dto = NutritionProfileDto.fromProfile(
      profile(minKcalOverride: 1400),
      stamp: _stamp(),
      createdBy: 'u1',
      createdAt: _at,
    );
    final map = {...dto.toMap(), 'x': 1};
    expect(map['plan_start_on'], '2026-12-01');
    expect(map['sex'], 'female');
    final read = _ok(NutritionProfileDto.fromMap(map));
    expect(read.profile.planStartOn, CalendarDay(2026, 12, 1));
    expect(read.profile.minKcalOverride, 1400);
    expect(read.profile.consentId, 'c1');
    expect(read.toMap(), map);
  });

  test('a plan item round trips and rejects a bad status', () {
    final dto = MealPlanItemDto.fromItem(
      item(status: ItemStatus.eaten),
      stamp: _stamp(),
    );
    final map = dto.toMap();
    expect(map['status'], 'eaten');
    expect(map['origin'], 'manual');
    expect(map, isNot(contains('created_by')));
    final read = _ok(MealPlanItemDto.fromMap(map));
    expect(read.item.status, ItemStatus.eaten);
    expect(read.item.occurredOn, CalendarDay(2026, 12, 1));
    expect(MealPlanItemDto.fromMap({...map, 'status': 'done'}).isErr, isTrue);
    expect(MealPlanItemDto.fromMap({...map, 'meal': 'brunch'}).isErr, isTrue);
  });

  test('a weight entry and a tick round trip', () {
    final entry = WeightEntry(
      id: 'w1',
      profileId: 'p1',
      occurredOn: CalendarDay(2026, 12, 2),
      weightKg: 64.5,
      editedAt: _at,
    );
    final weight = WeightEntryDto.fromEntry(entry, stamp: _stamp()).toMap();
    expect(_ok(WeightEntryDto.fromMap(weight)).entry.weightKg, 64.5);

    final tick = ShoppingTick(
      id: 't1',
      rangeKey: '202612021-202612034',
      foodId: 'f1',
      bought: true,
      editedAt: _at,
    );
    final tickMap = ShoppingTickDto.fromTick(tick, stamp: _stamp()).toMap();
    final read = _ok(ShoppingTickDto.fromMap(tickMap));
    expect(read.tick.bought, isTrue);
    expect(read.tick.rangeKey, '202612021-202612034');
  });

  test('a stored write still on its way reads with no server time', () {
    final dto = MealPlanItemDto.fromItem(
      item(),
      stamp: WriteStamp(
        writeOp: WriteOp.update,
        writeId: 'w1',
        editedAt: _at,
        updatedBy: 'u1',
      ),
    );
    expect(dto.toMap()['server_updated_at'], same(serverTime));
    expect(MealPlanItemDto.fromMap(dto.toMap()).isOk, isTrue);
  });

  test('the settings document reads as off when empty', () {
    final settings = _ok(NutritionSettingsDto.fromMap({})).settings;
    expect(settings.enabled, isFalse);
    expect(settings.aiEnabled, isFalse);
    final on = _ok(
      NutritionSettingsDto.fromMap({'enabled': true, 'consent_id': 'c1'}),
    ).settings;
    expect(on.enabled, isTrue);
    expect(on.consentId, 'c1');
    expect(NutritionSettingsDto.fromMap({'enabled': 'yes'}).isErr, isTrue);
  });
}
