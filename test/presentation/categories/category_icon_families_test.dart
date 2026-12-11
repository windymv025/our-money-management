import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/categories/category_icons.dart';

/// The family of each picker group before the per-icon exceptions (Story
/// 4.21, UX-DR452).
const Map<CategoryIconGroup, CategoryIconFamily> _groupFamily = {
  CategoryIconGroup.food: CategoryIconFamily.amber,
  CategoryIconGroup.shopping: CategoryIconFamily.sand,
  CategoryIconGroup.family: CategoryIconFamily.sand,
  CategoryIconGroup.home: CategoryIconFamily.teal,
  CategoryIconGroup.transport: CategoryIconFamily.sky,
  CategoryIconGroup.education: CategoryIconFamily.indigo,
  CategoryIconGroup.fun: CategoryIconFamily.violet,
  CategoryIconGroup.health: CategoryIconFamily.pink,
  CategoryIconGroup.income: CategoryIconFamily.green,
  CategoryIconGroup.other: CategoryIconFamily.slate,
};

const Map<String, CategoryIconFamily> _exceptions = {
  'baby': CategoryIconFamily.indigo,
  'receipt': CategoryIconFamily.teal,
  'sparkle': CategoryIconFamily.pink,
  'scissors': CategoryIconFamily.pink,
};

void main() {
  test('there are nine families', () {
    expect(CategoryIconFamily.values, hasLength(9));
    expect(CategoryIconFamily.values.map((f) => f.name), [
      'amber',
      'sand',
      'teal',
      'sky',
      'indigo',
      'violet',
      'pink',
      'green',
      'slate',
    ]);
  });

  test('every key of the catalog has exactly one family, and no other key '
      'has one (a new key without a family fails here)', () {
    expect(categoryIconFamilies.keys.toSet(), categoryIcons.keys.toSet());
  });

  test('a family follows the group of the key, with the exceptions', () {
    for (final MapEntry(key: group, value: keys)
        in categoryIconGroups.entries) {
      for (final key in keys) {
        expect(
          categoryIconFamilies[key],
          _exceptions[key] ?? _groupFamily[group],
          reason: key,
        );
      }
    }
  });

  test('only the keys of the income group are green', () {
    final green = categoryIconFamilies.entries
        .where((e) => e.value == CategoryIconFamily.green)
        .map((e) => e.key)
        .toSet();
    expect(green, categoryIconGroups[CategoryIconGroup.income]!.toSet());
  });

  test('the family of an unknown or missing key is null', () {
    expect(categoryIconFamilyOf(null), isNull);
    expect(categoryIconFamilyOf('a-key-from-a-newer-app'), isNull);
    expect(categoryIconFamilyOf('fork-knife'), CategoryIconFamily.amber);
  });
}
