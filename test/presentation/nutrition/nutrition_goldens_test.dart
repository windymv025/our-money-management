import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionScope;
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/presentation/nutrition/nutrition_food_form_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_foods_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_personal_tab.dart'
    show mealsPersonRoute;
import 'package:our_money/presentation/nutrition/nutrition_profile_form_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_profile_purge_dialog.dart';
import 'package:our_money/presentation/nutrition/nutrition_settings_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_targets_card.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart' show testHouseholdId;
import '../../support/shell_harness.dart';

/// Operating systems with their own goldens: run `flutter test
/// --update-goldens` on both (Linux in WSL on Windows) after an intended UI
/// change.
const Set<String> _goldenPlatforms = {'linux', 'windows'};

Future<void> _pump(
  WidgetTester tester,
  String location, {
  Size size = compactSize,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool enabled = false,
  bool withProfile = false,
  bool withFoods = false,
}) async {
  final backend = MemoryNutritionBackend(MemoryNutritionServer());
  if (withProfile) {
    await backend
        .writer(const NutritionScope(householdId: testHouseholdId, uid: 'u1'))
        .write([
          ProfileChange.create(fixtures.profile().copyWith(membershipId: 'm1')),
        ]);
  }
  if (withFoods) {
    await backend
        .writer(const NutritionScope(householdId: testHouseholdId, uid: 'u1'))
        .write([for (final food in _sampleFoods) FoodChange.create(food)]);
  }
  await pumpShell(
    tester,
    location: location,
    size: size,
    settle: false,
    textScale: textScale,
    brightness: brightness,
    overrides: [
      nutritionBackendProvider.overrideWithValue(backend),
      ledgerScopeProvider.overrideWithValue(
        const LedgerScope(
          householdId: testHouseholdId,
          uid: 'u1',
          membershipId: 'm1',
        ),
      ),
      consentStateProvider.overrideWith(
        (ref) => Stream.value(acceptedConsent()),
      ),
    ],
  );
  backend.setSettings(
    NutritionSettings(
      editedAt: DateTime.utc(2026, 12, 14),
      enabled: enabled || withProfile || withFoods,
      consentId: enabled || withProfile || withFoods ? 'c1' : null,
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// Made-up foods; one favorite, three groups.
final List<NutritionFood> _sampleFoods = [
  fixtures.food().copyWith(
    name: 'Cơm trắng',
    kcalPer100g: 130,
    proteinPer100g: 2.7,
    favorite: true,
  ),
  fixtures
      .food(id: 'f2', unit: 'quả', gramsPerUnit: 60)
      .copyWith(
        name: 'Trứng gà luộc',
        kcalPer100g: 155,
        proteinPer100g: 13,
        group: 'Đạm',
      ),
  fixtures
      .food(id: 'f3', unit: 'g', gramsPerUnit: 1)
      .copyWith(
        name: 'Rau muống xào tỏi',
        kcalPer100g: 70,
        proteinPer100g: 3,
        group: 'Rau',
      ),
  fixtures
      .food(id: 'f4', unit: 'ly', gramsPerUnit: 200)
      .copyWith(
        name: 'Cà phê sữa đá',
        kcalPer100g: 60,
        proteinPer100g: 2,
        group: 'Đồ uống',
      ),
];

Future<void> _expectGolden(String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
);

void main() {
  const variants = <({String suffix, Brightness brightness, double scale})>[
    (suffix: '', brightness: Brightness.light, scale: 1),
    (suffix: '_dark', brightness: Brightness.dark, scale: 1),
    (suffix: '_200', brightness: Brightness.light, scale: 2),
  ];

  for (final variant in variants) {
    testWidgets('S70 compact${variant.suffix}', (tester) async {
      await _pump(
        tester,
        AppRoutes.meals,
        textScale: variant.scale,
        brightness: variant.brightness,
      );
      expect(find.byKey(mealsSwitchKey), findsOneWidget);
      await _expectGolden('nutrition_settings_compact${variant.suffix}');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('consent compact${variant.suffix}', (tester) async {
      await _pump(
        tester,
        AppRoutes.mealsConsent,
        textScale: variant.scale,
        brightness: variant.brightness,
      );
      await _expectGolden('nutrition_consent_compact${variant.suffix}');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  }

  const profileVariants =
      <({String suffix, Brightness brightness, double scale})>[
        (suffix: '', brightness: Brightness.light, scale: 1),
        (suffix: '_200', brightness: Brightness.light, scale: 2),
      ];

  for (final variant in profileVariants) {
    testWidgets('S66 compact${variant.suffix}', (tester) async {
      await _pump(
        tester,
        AppRoutes.mealsNewPerson,
        textScale: variant.scale,
        brightness: variant.brightness,
        withProfile: true,
      );
      expect(find.byKey(mealsProfileFieldKey('name')), findsOneWidget);
      await _expectGolden('nutrition_profile_form_compact${variant.suffix}');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  }

  testWidgets('S66 purge dialog compact', (tester) async {
    await _pump(tester, mealsPersonRoute('p1'), withProfile: true);
    await tester.ensureVisible(find.byKey(mealsProfilePurgeKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(mealsProfilePurgeKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(mealsProfilePurgeNameKey), 'Người A');
    await tester.pumpAndSettle();
    await _expectGolden('nutrition_profile_purge_compact');
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  for (final suffix in ['', '_dark']) {
    testWidgets('Cá nhân compact$suffix', (tester) async {
      await _pump(
        tester,
        AppRoutes.mealsMe,
        brightness: suffix.isEmpty ? Brightness.light : Brightness.dark,
        withProfile: true,
      );
      expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
      await _expectGolden('nutrition_targets_compact$suffix');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  }

  testWidgets('Cá nhân expanded', (tester) async {
    await _pump(
      tester,
      AppRoutes.mealsMe,
      size: expandedSize,
      withProfile: true,
    );
    expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
    await _expectGolden('nutrition_targets_expanded');
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  const foodVariants = <({String suffix, Brightness brightness, double scale})>[
    (suffix: '', brightness: Brightness.light, scale: 1),
    (suffix: '_dark', brightness: Brightness.dark, scale: 1),
    (suffix: '_200', brightness: Brightness.light, scale: 2),
  ];

  for (final variant in foodVariants) {
    testWidgets('S64 compact${variant.suffix}', (tester) async {
      await _pump(
        tester,
        AppRoutes.mealsFoods,
        textScale: variant.scale,
        brightness: variant.brightness,
        withFoods: true,
      );
      expect(find.byKey(mealsFoodRowKey('f1')), findsOneWidget);
      await _expectGolden('nutrition_foods_compact${variant.suffix}');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  }

  testWidgets('S64 expanded', (tester) async {
    await _pump(
      tester,
      AppRoutes.mealsFoods,
      size: expandedSize,
      withFoods: true,
    );
    expect(find.byKey(mealsFoodsTableKey), findsOneWidget);
    await _expectGolden('nutrition_foods_expanded');
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('food form compact', (tester) async {
    await _pump(tester, AppRoutes.mealsNewFood, withFoods: true);
    expect(find.byKey(mealsFoodFieldKey('name')), findsOneWidget);
    await _expectGolden('nutrition_food_form_compact');
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('the module frame expanded', (tester) async {
    await _pump(tester, AppRoutes.meals, size: expandedSize, enabled: true);
    await _expectGolden('nutrition_shell_expanded');
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  // Story 23.5: the screens above also have a medium (768 x 1024) and an
  // expanded golden.
  const mediumSize = Size(768, 1024);
  final wide =
      <({String name, String route, Size size, bool profile, bool foods})>[
        for (final (suffix, size) in [
          ('medium', mediumSize),
          ('expanded', expandedSize),
        ]) ...[
          (
            name: 'nutrition_settings_$suffix',
            route: AppRoutes.meals,
            size: size,
            profile: false,
            foods: false,
          ),
          (
            name: 'nutrition_consent_$suffix',
            route: AppRoutes.mealsConsent,
            size: size,
            profile: false,
            foods: false,
          ),
          (
            name: 'nutrition_profile_form_$suffix',
            route: AppRoutes.mealsNewPerson,
            size: size,
            profile: true,
            foods: false,
          ),
          (
            name: 'nutrition_food_form_$suffix',
            route: AppRoutes.mealsNewFood,
            size: size,
            profile: false,
            foods: true,
          ),
        ],
        (
          name: 'nutrition_targets_medium',
          route: AppRoutes.mealsMe,
          size: mediumSize,
          profile: true,
          foods: false,
        ),
        (
          name: 'nutrition_foods_medium',
          route: AppRoutes.mealsFoods,
          size: mediumSize,
          profile: false,
          foods: true,
        ),
      ];
  for (final golden in wide) {
    testWidgets('golden ${golden.name}', (tester) async {
      await _pump(
        tester,
        golden.route,
        size: golden.size,
        withProfile: golden.profile,
        withFoods: golden.foods,
      );
      await _expectGolden(golden.name);
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  }
}
