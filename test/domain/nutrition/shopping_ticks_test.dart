import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/shopping_list.dart';
import 'package:our_money/domain/nutrition/shopping_share_text.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';
import 'package:our_money/domain/nutrition/shopping_tick_use_cases.dart';
import 'package:our_money/domain/nutrition/shopping_ticks.dart';

const _scope = NutritionScope(householdId: 'h1', uid: 'u1');
const _key = '202612144-202612153';

ShoppingRow _row(String id, String name, {String unit = 'bát'}) => ShoppingRow(
  foodId: id,
  name: name,
  unit: unit,
  foodDeleted: false,
  quantity: 2,
  grams: 300,
  parts: const [],
);

String _line(ShoppingRow row) => '${row.name}: 2 ${row.unit}';

ShoppingTick _ok(Result<ShoppingTick, Failure> result) =>
    (result as Ok<ShoppingTick, Failure>).value;

void main() {
  group('nutritionTickId', () {
    test('is the same for the same household, range and food', () {
      expect(
        nutritionTickId('h1', _key, 'f1'),
        nutritionTickId('h1', _key, 'f1'),
      );
    });

    test('differs by household, range and food', () {
      final id = nutritionTickId('h1', _key, 'f1');
      expect(nutritionTickId('h2', _key, 'f1'), isNot(id));
      expect(nutritionTickId('h1', '202612141-202612142', 'f1'), isNot(id));
      expect(nutritionTickId('h1', _key, 'f2'), isNot(id));
    });
  });

  group('shoppingProgress and boughtLast', () {
    final list = ShoppingList(
      sections: [
        ShoppingSection(
          group: 'Rau củ',
          rows: [_row('a', 'A'), _row('b', 'B')],
        ),
        ShoppingSection(group: 'Tinh bột', rows: [_row('c', 'C')]),
      ],
      readyMade: [_row('d', 'D')],
      meals: const [],
    );

    test('counts the foods to buy, not the ready-made ones', () {
      expect(
        shoppingProgress(list, {'a', 'c', 'd'}),
        const ShoppingProgress(bought: 2, total: 3),
      );
    });

    test('moves the bought rows to the end, keeping the order', () {
      final rows = list.sections.first.rows;
      expect(boughtLast(rows, {'a'}).map((row) => row.foodId), ['b', 'a']);
      expect(boughtLast(rows, {}), same(rows));
    });
  });

  group('shoppingShareText', () {
    test('lists each group with ☐ and ☑, the ready-made with •', () {
      final list = ShoppingList(
        sections: [
          ShoppingSection(
            group: 'Rau củ',
            rows: [_row('a', 'Cải'), _row('b', 'Su su')],
          ),
          const ShoppingSection(group: 'Trống', rows: []),
          ShoppingSection(group: '', rows: [_row('c', 'Muối')]),
        ],
        readyMade: [_row('d', 'Cà phê', unit: 'ly')],
        meals: const [],
      );
      final text = shoppingShareText(
        list: list,
        boughtFoodIds: {'a'},
        strings: const ShoppingShareStrings(
          title: '🛒 Đi chợ: Tối T2 → Phụ T3',
          noGroup: 'Khác',
          readyMade: 'Mua sẵn / ăn ngoài',
          footer: '— Gửi từ OurMoney',
          line: _line,
        ),
      );
      expect(
        text,
        [
          '🛒 Đi chợ: Tối T2 → Phụ T3',
          '',
          'Rau củ',
          '☐ Su su: 2 bát',
          '☑ Cải: 2 bát',
          '',
          'Khác',
          '☐ Muối: 2 bát',
          '',
          'Mua sẵn / ăn ngoài',
          '• Cà phê: 2 ly',
          '',
          '— Gửi từ OurMoney',
        ].join('\n'),
      );
    });

    test('follows the language of the strings and drops empty groups', () {
      final list = ShoppingList(
        sections: [
          ShoppingSection(group: 'Veg', rows: [_row('a', 'Cabbage')]),
          const ShoppingSection(group: 'Empty', rows: []),
        ],
        readyMade: const [],
        meals: const [],
      );
      final text = shoppingShareText(
        list: list,
        boughtFoodIds: {},
        strings: const ShoppingShareStrings(
          title: '🛒 Shopping: Mon → Tue',
          noGroup: 'Other',
          readyMade: 'Ready made / eating out',
          footer: '— Sent from OurMoney',
          line: _line,
        ),
      );
      expect(text, startsWith('🛒 Shopping: Mon → Tue\n\nVeg\n☐ Cabbage'));
      expect(text, endsWith('\n\n— Sent from OurMoney'));
      expect(text, isNot(contains('Empty')));
      expect(text, isNot(contains('Ready made')));
    });
  });

  group('NutritionTickUseCases', () {
    late MemoryNutritionServer server;
    late NutritionTickUseCases useCases;
    var clock = DateTime.utc(2026, 12, 14, 8);

    DateTime next() => clock = clock.add(const Duration(minutes: 1));

    setUp(() {
      clock = DateTime.utc(2026, 12, 14, 8);
      server = MemoryNutritionServer();
      final backend = MemoryNutritionBackend(server, clock: next);
      useCases = NutritionTickUseCases(
        writer: backend.writer(_scope),
        householdId: 'h1',
      );
    });

    Map<String, Map<String, Object?>> stored() =>
        server.documents(nutritionShoppingTicksCollection);

    test('the first tap creates the tick bought, under the UUID v5', () async {
      final tick = _ok(await useCases.toggle(rangeKey: _key, foodId: 'f1'));
      expect(tick.bought, isTrue);
      expect(tick.id, nutritionTickId('h1', _key, 'f1'));
      expect(stored().keys, [tick.id]);
    });

    test('the next tap writes the same document with bought flipped', () async {
      final first = _ok(await useCases.toggle(rangeKey: _key, foodId: 'f1'));
      final second = _ok(
        await useCases.toggle(rangeKey: _key, foodId: 'f1', stored: first),
      );
      expect(second.id, first.id);
      expect(second.bought, isFalse);
      expect(stored(), hasLength(1));
      expect(second.editedAt.isAfter(first.editedAt), isTrue);
    });

    test('clearAll sets every bought tick to false and deletes none', () async {
      final a = _ok(await useCases.toggle(rangeKey: _key, foodId: 'a'));
      final b = _ok(await useCases.toggle(rangeKey: _key, foodId: 'b'));
      final on = _ok(await useCases.toggle(rangeKey: _key, foodId: 'c'));
      final c = _ok(
        await useCases.toggle(rangeKey: _key, foodId: 'c', stored: on),
      );
      final result = await useCases.clearAll([a, b, c]);
      expect(result, isA<Ok<int, Failure>>());
      expect((result as Ok<int, Failure>).value, 2);
      expect(stored(), hasLength(3));
      expect(stored().values.every((doc) => doc['bought'] == false), isTrue);
      expect(stored().values.every((doc) => doc['deleted_at'] == null), isTrue);
    });

    test('clearAll writes nothing when none is bought', () async {
      final result = await useCases.clearAll(const []);
      expect((result as Ok<int, Failure>).value, 0);
      expect(stored(), isEmpty);
    });
  });
}
