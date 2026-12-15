import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_export.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import 'nutrition_fixtures.dart';

final DateTime _at = DateTime.utc(2026, 12, 3, 4, 5, 6);

NutritionExport _full() => NutritionExport(
  foods: [
    food(id: 'f2'),
    food(deletedAt: _at),
  ],
  profiles: [
    profile(id: 'p2'),
    profile(),
  ],
  items: [
    item(status: ItemStatus.eaten),
    item(id: 'i0', profileId: 'p2'),
  ],
  weights: [
    WeightEntry(
      id: 'w1',
      profileId: 'p1',
      occurredOn: CalendarDay(2026, 12, 2),
      weightKg: 61.5,
      editedAt: _at,
      note: 'sáng',
    ),
  ],
  ticks: [
    ShoppingTick(
      id: 't1',
      rangeKey: '2026-12-01',
      foodId: 'f1',
      bought: true,
      editedAt: _at,
    ),
  ],
  settings: NutritionSettings(
    editedAt: _at,
    enabled: true,
    consentId: 'c1',
    aiEnabled: true,
    createdBy: 'u1',
  ),
);

List<Map<String, Object?>> _rows(Map<String, Object?> json, String key) =>
    (json[key]! as List<Object?>).cast<Map<String, Object?>>();

void main() {
  group('nutritionExportJson', () {
    test('has the six keys in order, arrays sorted by id', () {
      final json = nutritionExportJson(_full());

      expect(json.keys.toList(), nutritionExportKeys);
      expect(_rows(json, 'nutrition_foods').map((f) => f['id']), ['f1', 'f2']);
      expect(_rows(json, 'nutrition_profiles').map((p) => p['id']), [
        'p1',
        'p2',
      ]);
      expect(_rows(json, 'nutrition_plan_items').map((i) => i['id']), [
        'i0',
        'i1',
      ]);
    });

    test('an empty export still has every array and a null settings', () {
      final json = nutritionExportJson(const NutritionExport());

      for (final key in nutritionExportKeys.take(5)) {
        expect(json[key], isEmpty);
      }
      expect(json['nutrition_settings'], isNull);
    });

    test('fields keep the Firestore names, days and UTC moments', () {
      final json = nutritionExportJson(_full());

      final foodRow = _rows(json, 'nutrition_foods').first;
      expect(foodRow['deleted_at'], '2026-12-03T04:05:06.000Z');
      expect(foodRow['kcal_per_100g'], 200);
      expect(foodRow['shopping'], 'cook');
      final profileRow = _rows(json, 'nutrition_profiles').first;
      expect(profileRow['plan_start_on'], '2026-12-01');
      expect(profileRow['sex'], 'female');
      expect(profileRow['consent_id'], 'c1');
      final itemRow = _rows(json, 'nutrition_plan_items').last;
      expect(itemRow['occurred_on'], '2026-12-01');
      expect(itemRow['status'], 'eaten');
      expect(itemRow['meal'], 'lunch');
      final weightRow = _rows(json, 'nutrition_weights').single;
      expect(weightRow['weight_kg'], 61.5);
      expect(weightRow['note'], 'sáng');
      expect(weightRow['edited_at'], '2026-12-03T04:05:06.000Z');
      final tickRow = _rows(json, 'nutrition_shopping_ticks').single;
      expect(tickRow['bought'], isTrue);
      expect(tickRow['range_key'], '2026-12-01');
      final settings = json['nutrition_settings']! as Map<String, Object?>;
      expect(settings['enabled'], isTrue);
      expect(settings['ai_enabled'], isTrue);
      expect(settings['consent_id'], 'c1');
    });

    test('never writes updated_at', () {
      expect(
        nutritionExportJson(_full()).toString(),
        isNot(contains('updated_at')),
      );
    });
  });

  group('nutritionExportOf', () {
    test('nothing to export: null', () {
      expect(nutritionExportOf(null, null), isNull);
      expect(nutritionExportOf(const NutritionState(), null), isNull);
      // Settings never written count as none.
      expect(
        nutritionExportOf(
          const NutritionState(),
          NutritionSettings(editedAt: DateTime.utc(1970)),
        ),
        isNull,
      );
    });

    test('data or enabled settings: an export', () {
      final withData = nutritionExportOf(
        NutritionState(profiles: {'p1': profile()}),
        null,
      );
      expect(withData!.profiles, hasLength(1));
      expect(withData.settings, isNull);

      final enabled = nutritionExportOf(
        const NutritionState(),
        NutritionSettings(editedAt: _at, enabled: true),
      );
      expect(enabled!.settings!.enabled, isTrue);
    });

    test('deleted documents are included', () {
      final export = nutritionExportOf(
        NutritionState(profiles: {'p1': profile(deletedAt: _at)}),
        null,
      );
      expect(export!.profiles.single.deletedAt, _at);
    });

    test('toString holds no name or number', () {
      expect(_full().toString(), isNot(contains('Người')));
    });
  });
}
