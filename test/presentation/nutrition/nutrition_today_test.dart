import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionScope;
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/meals_today_card.dart';
import 'package:our_money/presentation/nutrition/nutrition_today_tab.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart' show testHouseholdId;
import '../../support/shell_harness.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

const NutritionScope _scope = NutritionScope(
  householdId: testHouseholdId,
  uid: 'u1',
);

/// Monday 14 December 2026, 15:30 local: the snack is next.
final DateTime _now = DateTime(2026, 12, 14, 15, 30);
final CalendarDay _today = CalendarDay(2026, 12, 14);

const Size _mediumSize = Size(768, 1024);

NutritionProfile _person(String id, String name, {String? membershipId}) =>
    fixtures
        .profile(id: id, planStartOn: CalendarDay(2026, 12, 7))
        .copyWith(displayName: name, membershipId: membershipId);

List<NutritionFood> _foods() => [
  fixtures.food().copyWith(name: 'Cơm trắng', shortName: 'Cơm'),
  fixtures
      .food(id: 'f2', unit: 'quả', gramsPerUnit: 60)
      .copyWith(name: 'Trứng gà luộc', kcalPer100g: 155, proteinPer100g: 13),
];

MealPlanItem _item(
  String id,
  String profileId,
  MealType meal,
  String foodId,
  double quantity, {
  ItemStatus status = ItemStatus.open,
  bool unplanned = false,
  CalendarDay? day,
}) => fixtures
    .item(
      id: id,
      profileId: profileId,
      occurredOn: day ?? _today,
      foodId: foodId,
      quantity: quantity,
      status: status,
      unplanned: unplanned,
    )
    .copyWith(meal: meal);

Future<void> _pump(
  WidgetTester tester,
  String location, {
  Size size = compactSize,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool withItems = true,
  int people = 2,
  List<MealPlanItem> extra = const [],
}) async {
  final backend = MemoryNutritionBackend(MemoryNutritionServer());
  await backend.writer(_scope).write([
    for (var n = 0; n < people; n++)
      ProfileChange.create(
        _person(
          'p${n + 1}',
          n == 0 ? 'Người A' : 'Người ${String.fromCharCode(65 + n)}',
          membershipId: n == 0 ? 'm1' : null,
        ),
      ),
    for (final food in _foods()) FoodChange.create(food),
    for (final item in extra) PlanItemChange.create(item),
    if (withItems) ...[
      PlanItemChange.create(
        _item(
          'i1',
          'p1',
          MealType.lunch,
          'f1',
          1.5,
          status: ItemStatus.eaten,
        ).copyWith(cooking: 'nấu'),
      ),
      PlanItemChange.create(
        _item('i2', 'p2', MealType.lunch, 'f1', 1).copyWith(cooking: 'nấu'),
      ),
      PlanItemChange.create(
        _item(
          'i3',
          'p1',
          MealType.lunch,
          'f2',
          0.5,
          status: ItemStatus.skipped,
        ),
      ),
      PlanItemChange.create(
        _item(
          'i4',
          'p2',
          MealType.breakfast,
          'f2',
          2,
          status: ItemStatus.eaten,
          unplanned: true,
        ),
      ),
      PlanItemChange.create(
        _item(
          'i5',
          'p1',
          MealType.snack,
          'f2',
          1,
          day: CalendarDay(2026, 12, 15),
        ),
      ),
    ],
  ]);
  await pumpShell(
    tester,
    location: location,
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
  // The settings arrive once a screen listens (Home loads its household
  // first).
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

  group('Today tab', () {
    testWidgets('the household: cards, four meals and one joined row', (
      tester,
    ) async {
      // Tall, so the lazy list builds every meal.
      await _pump(tester, AppRoutes.meals, size: const Size(360, 2400));
      expect(find.byKey(mealsIntakeKey('p1')), findsOneWidget);
      expect(find.byKey(mealsIntakeKey('p2')), findsOneWidget);
      for (final meal in MealType.values) {
        expect(find.byKey(mealsGroupKey(meal)), findsOneWidget);
      }
      // Lunch: the rice of both people is one row, "2 người".
      expect(find.text('Cơm (nấu)'), findsOneWidget);
      expect(find.textContaining('2 người'), findsOneWidget);
      // The snack and the dinner have nothing today.
      expect(find.text(vi.mealsMealEmpty), findsNWidgets(2));
      // The unplanned egg of p2 carries the tag.
      expect(find.text(vi.mealsItemUnplanned), findsOneWidget);
      expect(find.text(vi.mealsStatusNoData), findsNothing);
    });

    testWidgets('one person shows one card and only their rows', (
      tester,
    ) async {
      await _pump(tester, AppRoutes.meals);
      await tester.tap(find.byKey(const ValueKey('meals-view-p2')));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsIntakeKey('p1')), findsNothing);
      expect(find.byKey(mealsIntakeKey('p2')), findsOneWidget);
      expect(find.textContaining('2 người'), findsNothing);
    });

    testWidgets('over the target shows "Vượt N kcal" and the status', (
      tester,
    ) async {
      // 20 bát of rice = 6,000 kcal on top of p1's day: far over the target
      // and over TDEE.
      await _pump(
        tester,
        AppRoutes.meals,
        extra: [_item('big', 'p1', MealType.dinner, 'f1', 20)],
      );
      // The "Vượt N kcal" line and the "Vượt TDEE" status.
      expect(find.textContaining('Vượt '), findsNWidgets(2));
      expect(find.text(vi.mealsStatusOverTdee), findsOneWidget);
      expect(find.textContaining('Protein'), findsNWidgets(2));
    });

    testWidgets('a person under the target has no over line', (tester) async {
      await _pump(tester, AppRoutes.meals);
      expect(find.textContaining('Vượt '), findsNothing);
    });

    testWidgets('a skipped row is struck through and not in the meal kcal', (
      tester,
    ) async {
      await _pump(tester, AppRoutes.meals, size: const Size(360, 2400));
      final egg = tester.widget<Text>(find.text('Trứng gà luộc').last);
      expect(egg.style?.decoration, TextDecoration.lineThrough);
      // Lunch: the joined rice (450 + 300 kcal); the skipped egg adds none.
      expect(find.text(vi.mealsMealHeader(vi.mealsMealLunch, '750')), findsOne);
    });

    testWidgets('the week line reads the week so far', (tester) async {
      await _pump(tester, AppRoutes.meals);
      expect(find.textContaining('Tuần 2: '), findsWidgets);
    });

    testWidgets('the next day is the plan, and a day without items is empty', (
      tester,
    ) async {
      await _pump(tester, AppRoutes.meals);
      await tester.tap(find.byKey(mealsDayNextKey));
      await tester.pumpAndSettle();
      expect(find.text(vi.mealsIntakePlanned), findsWidgets);
      await tester.tap(find.byKey(mealsDayNextKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsDayEmptyKey), findsOneWidget);
      await tester.tap(find.byKey(mealsDayPreviousKey));
      await tester.tap(find.byKey(mealsDayPreviousKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsDayEmptyKey), findsNothing);
    });

    testWidgets('the status icons are read as words', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, AppRoutes.meals);
      expect(find.bySemanticsLabel(RegExp('Đã ăn')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Không ăn')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Chưa đánh dấu')), findsWidgets);
      handle.dispose();
    });

    for (final scale in [1.0, 2.0]) {
      for (final width in [320.0, 360.0]) {
        testWidgets('no overflow at $width px, text $scale', (tester) async {
          await _pump(
            tester,
            AppRoutes.meals,
            size: Size(width, 800),
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('no overflow on medium and expanded windows', (tester) async {
      await _pump(tester, AppRoutes.meals, size: _mediumSize);
      expect(tester.takeException(), isNull);
      await _pump(tester, AppRoutes.meals, size: expandedSize);
      expect(tester.takeException(), isNull);
    });
  });

  group('hub card', () {
    testWidgets('names the next meal and each person, and opens the tab', (
      tester,
    ) async {
      await _pump(tester, AppRoutes.household);
      expect(find.byKey(mealsTodayCardKey), findsOneWidget);
      expect(find.text(vi.mealsHomeTitle), findsOneWidget);
      // 15:30 is before 17:00: the snack, which has no dish today.
      expect(
        find.text(vi.mealsHomeNoDishes(vi.mealsMealSnack)),
        findsOneWidget,
      );
      expect(find.textContaining('Người A'), findsOneWidget);
      await tester.tap(find.byKey(mealsTodayCardKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsIntakeKey('p1')), findsOneWidget);
    });

    testWidgets(
      'the card lists the dishes of the next meal, not skipped ones',
      (tester) async {
        await _pump(
          tester,
          AppRoutes.household,
          extra: [
            _item('s1', 'p1', MealType.snack, 'f2', 1),
            _item(
              's2',
              'p2',
              MealType.snack,
              'f1',
              1,
              status: ItemStatus.skipped,
            ),
          ],
        );
        expect(
          find.text(vi.mealsHomeNext(vi.mealsMealSnack, 'Trứng gà luộc')),
          findsOneWidget,
        );
      },
    );

    testWidgets('more than four people end in "+N người"', (tester) async {
      await _pump(tester, AppRoutes.household, people: 6);
      expect(find.text(vi.mealsHomeMore(2)), findsOneWidget);
    });

    testWidgets('no profile, no card', (tester) async {
      await _pump(tester, AppRoutes.household, people: 0);
      expect(find.byKey(mealsTodayCardKey), findsNothing);
    });

    testWidgets('no overflow at 320 px with 200% text', (tester) async {
      await _pump(
        tester,
        AppRoutes.household,
        size: const Size(320, 800),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('goldens', () {
    final skip = !_goldenPlatforms.contains(Platform.operatingSystem);

    for (final (suffix, brightness, scale) in [
      ('', Brightness.light, 1.0),
      ('_dark', Brightness.dark, 1.0),
      ('_200', Brightness.light, 2.0),
    ]) {
      testWidgets('family compact$suffix', (tester) async {
        await _pump(
          tester,
          AppRoutes.meals,
          brightness: brightness,
          textScale: scale,
        );
        await _expectGolden('meals_today_family_compact$suffix');
      }, skip: skip);
    }

    testWidgets('person compact', (tester) async {
      await _pump(tester, AppRoutes.meals);
      await tester.tap(find.byKey(const ValueKey('meals-view-p2')));
      await tester.pumpAndSettle();
      await _expectGolden('meals_today_person_compact');
    }, skip: skip);

    testWidgets('medium', (tester) async {
      await _pump(tester, AppRoutes.meals, size: _mediumSize);
      await _expectGolden('meals_today_medium');
    }, skip: skip);

    testWidgets('expanded', (tester) async {
      await _pump(tester, AppRoutes.meals, size: expandedSize);
      await _expectGolden('meals_today_expanded');
    }, skip: skip);

    testWidgets('hub card compact', (tester) async {
      await _pump(tester, AppRoutes.household);
      await _expectGolden('hub_meals_card_compact');
    }, skip: skip);
  });
}
