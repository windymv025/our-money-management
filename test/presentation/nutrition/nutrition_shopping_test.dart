import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionScope;
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/shopping_range.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_shopping_tab.dart';
import 'package:our_money/presentation/nutrition/shopping_range_sheet.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart' show testHouseholdId;
import '../../support/shell_harness.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

const NutritionScope _scope = NutritionScope(
  householdId: testHouseholdId,
  uid: 'u1',
);

/// Monday 14 December 2026, 15:30 local.
final DateTime _now = DateTime(2026, 12, 14, 15, 30);
final CalendarDay _today = CalendarDay(2026, 12, 14);

List<NutritionFood> _foods() => [
  fixtures.food().copyWith(name: 'Cơm trắng', shortName: 'Cơm'),
  fixtures
      .food(id: 'f2', unit: 'quả', gramsPerUnit: 60)
      .copyWith(name: 'Trứng gà luộc', group: 'Thịt - Cá - Trứng'),
  fixtures
      .food(id: 'f3', unit: 'g', gramsPerUnit: 1)
      .copyWith(name: 'Rau muống', group: 'Rau củ'),
  fixtures
      .food(id: 'f4', unit: 'ly')
      .copyWith(name: 'Cà phê', shopping: FoodShopping.readyMade),
];

MealPlanItem _item(
  String id,
  String profileId,
  MealType meal,
  String foodId,
  double quantity, {
  CalendarDay? day,
  ItemStatus status = ItemStatus.open,
}) => fixtures
    .item(
      id: id,
      profileId: profileId,
      occurredOn: day ?? _today,
      foodId: foodId,
      quantity: quantity,
      status: status,
    )
    .copyWith(meal: meal);

Future<void> _pump(
  WidgetTester tester, {
  Size size = compactSize,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool withItems = true,
}) async {
  final backend = MemoryNutritionBackend(MemoryNutritionServer());
  final tomorrow = _today.addDays(1);
  await backend.writer(_scope).write([
    ProfileChange.create(
      fixtures
          .profile(planStartOn: CalendarDay(2026, 12, 7))
          .copyWith(displayName: 'Người A', membershipId: 'm1'),
    ),
    ProfileChange.create(
      fixtures
          .profile(id: 'p2', planStartOn: CalendarDay(2026, 12, 7))
          .copyWith(displayName: 'Người B'),
    ),
    for (final food in _foods()) FoodChange.create(food),
    if (withItems) ...[
      PlanItemChange.create(_item('i1', 'p1', MealType.dinner, 'f1', 2)),
      PlanItemChange.create(_item('i2', 'p2', MealType.dinner, 'f1', 1)),
      PlanItemChange.create(_item('i3', 'p1', MealType.dinner, 'f2', 2)),
      PlanItemChange.create(_item('i4', 'p1', MealType.dinner, 'f3', 200)),
      PlanItemChange.create(_item('i5', 'p2', MealType.dinner, 'f4', 1)),
      PlanItemChange.create(
        _item('i6', 'p1', MealType.breakfast, 'f2', 1, day: tomorrow),
      ),
      PlanItemChange.create(
        _item('i7', 'p2', MealType.lunch, 'f1', 1.5, day: tomorrow),
      ),
      // Not in the default range: tomorrow's dinner.
      PlanItemChange.create(
        _item('i8', 'p1', MealType.dinner, 'f2', 9, day: tomorrow),
      ),
      // Not eaten: skipped.
      PlanItemChange.create(
        _item(
          'i9',
          'p1',
          MealType.snack,
          'f2',
          9,
          day: tomorrow,
          status: ItemStatus.skipped,
        ),
      ),
    ],
  ]);
  await pumpShell(
    tester,
    location: AppRoutes.mealsShopping,
    size: size,
    settle: false,
    textScale: textScale,
    brightness: brightness,
    clock: () => _now,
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
  await tester.pumpAndSettle();
  backend.setSettings(
    NutritionSettings(
      editedAt: DateTime.utc(2026, 12, 14),
      enabled: true,
      consentId: 'c1',
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _expectGolden(String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  group('Đi chợ tab', () {
    testWidgets('shows the default range, grouped, with the parts', (
      tester,
    ) async {
      await _pump(tester, size: const Size(360, 1600));
      expect(find.text(vi.mealsShoppingPresetTonightAndTomorrow), findsOne);
      expect(
        find.text('Tối T2 14/12 → Phụ T3 15/12'),
        findsOneWidget,
        reason: 'the range line',
      );
      // Rice: 2 + 1 + 1.5 = 4.5 bát = 675 g.
      expect(find.text('Cơm'), findsOneWidget);
      expect(find.text('4,5 bát · 675 g'), findsOneWidget);
      expect(find.text('Người A 2 · Người B 2,5'), findsOneWidget);
      // Eggs: 2 + 1 (tomorrow breakfast); the dinner of tomorrow and the
      // skipped snack are out of the count.
      expect(find.text('3 quả · 180 g'), findsOneWidget);
      // A food in grams shows no second weight.
      expect(find.text('200 g'), findsOneWidget);
      // The ready-made coffee has its own section.
      expect(find.text(vi.mealsShoppingReadyMade), findsOneWidget);
      expect(find.text('Cà phê'), findsOneWidget);
      expect(find.byKey(mealsShoppingEmptyKey), findsNothing);
    });

    testWidgets('Theo bữa lists each meal of the range', (tester) async {
      await _pump(tester, size: const Size(360, 1600));
      await tester.tap(find.byKey(const ValueKey('meals-shopping-view-meal')));
      await tester.pumpAndSettle();
      expect(find.text('Bữa tối · T2 14/12'), findsOneWidget);
      expect(find.text('Bữa sáng · T3 15/12'), findsOneWidget);
      expect(find.text('Bữa trưa · T3 15/12'), findsOneWidget);
      // The dinner of tomorrow is outside the range.
      expect(find.text('Bữa tối · T3 15/12'), findsNothing);
    });

    testWidgets('another range chip changes the range line', (tester) async {
      await _pump(tester);
      await tester.tap(
        find.byKey(mealsShoppingPresetKey(MealRangePreset.weekend)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sáng T7 19/12 → Tối CN 20/12'), findsOneWidget);
      // Nothing is planned for the weekend.
      expect(find.byKey(mealsShoppingEmptyKey), findsOneWidget);
      expect(find.text(vi.mealsShoppingEmptyTitle), findsOneWidget);
    });

    testWidgets('a day without a plan shows the empty state', (tester) async {
      await _pump(tester, withItems: false);
      expect(find.text(vi.mealsShoppingEmptyTitle), findsOneWidget);
    });

    testWidgets('the Tuỳ chọn sheet shows an error when the end is first', (
      tester,
    ) async {
      await _pump(tester);
      // Cả ngày hôm nay is breakfast to dinner of the 14th.
      await tester.tap(
        find.byKey(mealsShoppingPresetKey(MealRangePreset.today)),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(mealsShoppingPresetKey(MealRangePreset.custom)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(mealsShoppingSheetKey), findsOneWidget);
      expect(find.byKey(mealsShoppingErrorKey), findsNothing);
      await tester.tap(
        find.byKey(mealsShoppingMealKey('from', MealType.dinner)),
      );
      await tester.tap(find.byKey(mealsShoppingMealKey('to', MealType.lunch)));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsShoppingErrorKey), findsOneWidget);
      expect(find.text(vi.mealsShoppingRangeInvalid), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(mealsShoppingApplyKey))
            .onPressed,
        isNull,
      );
      // Back to a valid range: the error goes and the button works.
      await tester.tap(find.byKey(mealsShoppingMealKey('to', MealType.dinner)));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsShoppingErrorKey), findsNothing);
      await tester.tap(find.byKey(mealsShoppingApplyKey));
      await tester.pumpAndSettle();
      expect(find.text('Tối T2 14/12 → Tối T2 14/12'), findsOneWidget);
    });

    testWidgets('the Tuỳ chọn sheet applies a valid range', (tester) async {
      await _pump(tester);
      await tester.tap(
        find.byKey(mealsShoppingPresetKey(MealRangePreset.custom)),
      );
      await tester.pumpAndSettle();
      // The sheet opens on the range shown.
      await tester.tap(find.byKey(mealsShoppingApplyKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsShoppingSheetKey), findsNothing);
      expect(find.text('Tối T2 14/12 → Phụ T3 15/12'), findsOneWidget);
    });

    testWidgets('a range that ends first cannot be applied', (tester) async {
      await _pump(tester);
      // The sheet opens on the range shown: dinner of the 14th to the snack
      // of the 15th. Move the start to the 15th's dinner through the date
      // picker is not needed: the same meal twice is valid, so check the
      // error with the shown range reversed by the notifier instead.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MealsShoppingTab)),
      );
      container
          .read(shoppingRangeChoiceProvider.notifier)
          .selectCustom(
            MealCode(_today.addDays(1), MealType.dinner),
            MealCode(_today, MealType.lunch),
          );
      await tester.pumpAndSettle();
      expect(find.text(vi.mealsShoppingRangeInvalid), findsOneWidget);
      expect(find.byKey(mealsShoppingEmptyKey), findsOneWidget);
    });
  });

  group('goldens', () {
    const variants = <({String suffix, Brightness brightness, double scale})>[
      (suffix: '', brightness: Brightness.light, scale: 1),
      (suffix: '_dark', brightness: Brightness.dark, scale: 1),
      (suffix: '_200', brightness: Brightness.light, scale: 2),
    ];
    for (final variant in variants) {
      testWidgets('shopping by group compact${variant.suffix}', (tester) async {
        await _pump(
          tester,
          textScale: variant.scale,
          brightness: variant.brightness,
        );
        await _expectGolden('meals_shopping_group_compact${variant.suffix}');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('shopping by meal compact', (tester) async {
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('meals-shopping-view-meal')));
      await tester.pumpAndSettle();
      await _expectGolden('meals_shopping_meal_compact');
    });

    testWidgets('shopping expanded', (tester) async {
      await _pump(tester, size: const Size(1200, 900));
      expect(
        find.byKey(const ValueKey('meals-shopping-view-meal')),
        findsNothing,
      );
      await _expectGolden('meals_shopping_expanded');
    });
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
}
