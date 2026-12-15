import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/nutrition/food_rules.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';

import 'nutrition_fixtures.dart';

NutritionFood _named(
  String name, {
  String id = 'x',
  String group = 'Tinh bột',
  bool favorite = false,
  DateTime? deletedAt,
  String? shortName,
}) => food(
  id: id,
  deletedAt: deletedAt,
).copyWith(name: name, group: group, favorite: favorite, shortName: shortName);

void main() {
  group('foodIssues', () {
    test('a valid food has none', () {
      expect(foodIssues(food()), isEmpty);
    });

    test('checks the ranges of AD-35', () {
      expect(foodIssues(food().copyWith(name: '  ')), {FoodField.name});
      expect(foodIssues(food().copyWith(name: 'a' * 81)), {FoodField.name});
      expect(foodIssues(food().copyWith(name: 'a' * 80)), isEmpty);
      expect(foodIssues(food().copyWith(shortName: 'a' * 41)), {
        FoodField.shortName,
      });
      expect(foodIssues(food().copyWith(unit: '')), {FoodField.unit});
      expect(foodIssues(food().copyWith(unit: 'a' * 21)), {FoodField.unit});
      expect(foodIssues(food().copyWith(gramsPerUnit: 0)), {
        FoodField.gramsPerUnit,
      });
      expect(foodIssues(food().copyWith(gramsPerUnit: 5001)), {
        FoodField.gramsPerUnit,
      });
      expect(foodIssues(food().copyWith(gramsPerUnit: 5000)), isEmpty);
      expect(foodIssues(food().copyWith(kcalPer100g: 1000)), {FoodField.kcal});
      expect(foodIssues(food().copyWith(kcalPer100g: -1)), {FoodField.kcal});
      expect(foodIssues(food().copyWith(kcalPer100g: 900)), isEmpty);
      expect(foodIssues(food().copyWith(proteinPer100g: 101)), {
        FoodField.protein,
      });
      expect(foodIssues(food().copyWith(carbPer100g: 101)), {FoodField.carb});
      expect(foodIssues(food().copyWith(fatPer100g: -0.1)), {FoodField.fat});
      expect(foodIssues(food().copyWith(group: 'a' * 41)), {FoodField.group});
      expect(foodIssues(food().copyWith(portionG: 0)), {FoodField.portion});
      expect(foodIssues(food().copyWith(portionG: 5001)), {FoodField.portion});
      expect(foodIssues(food().copyWith(portionG: 120)), isEmpty);
      expect(foodIssues(food().copyWith(note: 'a' * 501)), {FoodField.note});
      expect(foodIssues(food().copyWith(note: 'a' * 500)), isEmpty);
    });

    test('NaN and infinity are out of range', () {
      expect(foodIssues(food().copyWith(kcalPer100g: double.nan)), {
        FoodField.kcal,
      });
      expect(foodIssues(food().copyWith(gramsPerUnit: double.infinity)), {
        FoodField.gramsPerUnit,
      });
    });
  });

  group('names', () {
    test('case, diacritics and extra spaces are ignored', () {
      expect(normalizeFoodName(' cơm  TRẮNG '), 'com trang');
      expect(normalizeFoodName('Đậu hũ'), 'dau hu');
    });

    test('foodNameTaken finds a live food with the same name', () {
      final foods = [_named('Cơm trắng', id: 'a')];
      expect(foodNameTaken(foods, ' cơm  TRẮNG '), isTrue);
      expect(foodNameTaken(foods, 'com trang'), isTrue);
      expect(foodNameTaken(foods, 'Cơm tấm'), isFalse);
      expect(foodNameTaken(foods, '   '), isFalse);
    });

    test('a food does not clash with itself, nor with a deleted one', () {
      final foods = [
        _named('Cơm trắng', id: 'a'),
        _named('Phở', id: 'b', deletedAt: DateTime.utc(2026, 12)),
      ];
      expect(foodNameTaken(foods, 'Cơm trắng', exceptId: 'a'), isFalse);
      expect(foodNameTaken(foods, 'Phở'), isFalse);
    });
  });

  group('portion kcal', () {
    test('uses the suggested portion, else one unit', () {
      // 200 kcal per 100 g.
      expect(foodPortionKcal(food(gramsPerUnit: 150)), 300);
      expect(foodPortionKcal(food().copyWith(portionG: 50)), 100);
      expect(foodPortionGrams(food(gramsPerUnit: 150)), 150);
      expect(foodKcalOfGrams(food(), 25), 50);
    });
  });

  group('searchFoods', () {
    final foods = [
      _named('Cà phê sữa', id: 'a', group: 'Đồ uống', favorite: true),
      _named('Cơm trắng', id: 'b'),
      _named('Phở bò', id: 'c', group: 'Món nước', shortName: 'Phở'),
      _named('Đã xoá', id: 'd', deletedAt: DateTime.utc(2026, 12)),
    ];

    test('matches without case and diacritics', () {
      expect(searchFoods(foods, query: 'ca phe').map((f) => f.id), ['a']);
      expect(searchFoods(foods, query: 'CƠM').map((f) => f.id), ['b']);
      expect(searchFoods(foods, query: 'pho').map((f) => f.id), ['c']);
    });

    test('extra spaces and a different group case still match', () {
      expect(searchFoods(foods, query: ' com  ').map((f) => f.id), ['b']);
      expect(searchFoods(foods, group: 'MON nuoc').map((f) => f.id), ['c']);
    });

    test('a blank query matches every live food', () {
      expect(searchFoods(foods, query: '  ').map((f) => f.id), ['a', 'b', 'c']);
    });

    test('filters by group and by favorites', () {
      expect(searchFoods(foods, group: 'Món nước').map((f) => f.id), ['c']);
      expect(searchFoods(foods, favoritesOnly: true).map((f) => f.id), ['a']);
      expect(searchFoods(foods, query: 'com', favoritesOnly: true), isEmpty);
    });
  });

  group('sortFoods', () {
    final foods = [
      _named('B', id: 'b').copyWith(kcalPer100g: 100),
      _named('A', id: 'a').copyWith(kcalPer100g: 300, favorite: true),
      _named('C', id: 'c').copyWith(kcalPer100g: 100),
    ];

    test('by name, ties by name', () {
      expect(sortFoods(foods, FoodSort.name).map((f) => f.id), ['a', 'b', 'c']);
      expect(sortFoods(foods, FoodSort.kcal).map((f) => f.id), ['b', 'c', 'a']);
    });

    test('the default order goes by sort_order, then name', () {
      final ordered = [
        _named('B', id: 'b'),
        _named('A', id: 'a').copyWith(sortOrder: 2),
        _named('C', id: 'c').copyWith(sortOrder: 1),
      ];
      expect(sortFoods(ordered, FoodSort.order).map((f) => f.id), [
        'c',
        'a',
        'b',
      ]);
    });

    test('descending reverses the column, not the tie order', () {
      expect(
        sortFoods(foods, FoodSort.kcal, ascending: false).map((f) => f.id),
        ['a', 'b', 'c'],
      );
    });

    test('favorites come first', () {
      expect(sortFoods(foods, FoodSort.favorite).first.id, 'a');
    });
  });

  group('suggestions', () {
    test('the most used first, deleted foods left out', () {
      final foods = [
        _named('a', id: '1').copyWith(unit: 'bát'),
        _named('b', id: '2').copyWith(unit: 'quả'),
        _named('c', id: '3').copyWith(unit: 'quả'),
        _named(
          'd',
          id: '4',
          deletedAt: DateTime.utc(2026, 12),
        ).copyWith(unit: 'ly'),
      ];
      expect(foodUnitSuggestions(foods), ['quả', 'bát']);
      expect(foodGroupSuggestions(foods), ['Tinh bột']);
    });
  });

  test('isGramUnit ignores case and spaces', () {
    expect(isGramUnit(' G '), isTrue);
    expect(isGramUnit('gói'), isFalse);
  });
}
