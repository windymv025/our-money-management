import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_write_plan.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionScope;
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/shopping_range.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_today_tab.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart' show testHouseholdId;
import '../../support/shell_harness.dart';

const NutritionScope _scope = NutritionScope(
  householdId: testHouseholdId,
  uid: 'u1',
);

/// Monday 14 December 2026, 15:30 local.
final DateTime _now = DateTime(2026, 12, 14, 15, 30);
final CalendarDay _today = CalendarDay(2026, 12, 14);

/// The most one step may take to build (Story 23.5).
const Duration _budget = Duration(seconds: 1);

/// Loading the whole stored household into the state.
const Duration _loadBudget = Duration(seconds: 5);

const int _profileCount = 4;
const int _foodCount = 500;
const int _dayCount = 730;
const int _itemsPerDay = 12;
const int _weightCount = 400;

/// Four people, two years of plan (about 35,000 items), 500 foods and 400
/// weigh-ins, all made up.
///
/// The server takes the batches before a device listens to it: a device
/// works its state out again after every commit, which is slow for 3,500.
MemoryNutritionServer _bigServer() {
  final server = MemoryNutritionServer();
  final start = _today.addDays(-(_dayCount - 30));
  const meals = MealType.values;
  final planned =
      NutritionWritePlanner(
        householdId: _scope.householdId,
        uid: _scope.uid,
        clock: () => _now,
        newWriteId: newId,
      ).plan([
        for (var p = 0; p < _profileCount; p++)
          ProfileChange.create(
            fixtures
                .profile(id: 'p${p + 1}', planStartOn: start)
                .copyWith(
                  displayName: 'Người ${String.fromCharCode(65 + p)}',
                  membershipId: p == 0 ? 'm1' : null,
                ),
          ),
        for (var f = 0; f < _foodCount; f++)
          FoodChange.create(
            fixtures
                .food(id: 'f$f')
                .copyWith(name: 'Món thử $f', shortName: 'Món $f'),
          ),
        for (var d = 0; d < _dayCount; d++)
          for (var p = 0; p < _profileCount; p++)
            for (var n = 0; n < _itemsPerDay; n++)
              PlanItemChange.create(
                fixtures
                    .item(
                      id: 'i-$d-$p-$n',
                      profileId: 'p${p + 1}',
                      occurredOn: start.addDays(d),
                      foodId: 'f${(d * 7 + p * 13 + n) % _foodCount}',
                      quantity: 1 + (n % 3) / 2,
                      status: start.addDays(d).isBefore(_today)
                          ? ItemStatus.eaten
                          : ItemStatus.open,
                    )
                    .copyWith(meal: meals[n % meals.length]),
              ),
        for (var w = 0; w < _weightCount; w++)
          WeightChange.create(
            WeightEntry(
              id: 'w$w',
              profileId: 'p${w % _profileCount + 1}',
              occurredOn: start.addDays((w ~/ _profileCount) * 7),
              weightKg: 70 - (w ~/ _profileCount) * 0.05,
              editedAt: DateTime.utc(2026, 12, 14),
            ),
          ),
      ]);
  switch (planned) {
    case Ok(:final value):
      for (final batch in value) {
        expect(server.commit(batch.writes), isTrue);
      }
    case Err(:final error):
      fail('seed failed: $error');
  }
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryNutritionBackend backend,
  String location,
) async {
  final router = await pumpShell(
    tester,
    location: location,
    settle: false,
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
  await tester.pump();
  backend.setSettings(
    NutritionSettings(
      editedAt: DateTime.utc(2026, 12, 14),
      enabled: true,
      consentId: 'c1',
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return router;
}

/// How long [step] takes to finish, frames included.
Future<Duration> _time(Future<void> Function() step) async {
  final watch = Stopwatch()..start();
  await step();
  return (watch..stop()).elapsed;
}

void main() {
  group('a big household stays fast', () {
    late MemoryNutritionServer server;

    setUpAll(() => server = _bigServer());

    testWidgets('every step builds within a second once the data is in', (
      tester,
    ) async {
      final backend = MemoryNutritionBackend(server);
      // Loading and decoding the stored data is the one step with its own
      // budget; the hub already listens to it.
      late final GoRouter router;
      final loaded = await _time(() async {
        router = await _pump(tester, backend, AppRoutes.household);
      });
      expect(loaded, lessThan(_loadBudget), reason: 'load the data: $loaded');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WidgetsApp)),
      );

      // The best of three rounds: other test files run beside this one, and
      // a busy machine must not fail a step that is fast.
      final timings = <String, Duration>{};
      for (var round = 0; round < 3; round++) {
        final now = <String, Duration>{};
        now['open Hôm nay'] = await _time(() async {
          router.go(AppRoutes.meals);
          await tester.pumpAndSettle();
        });
        now['change day'] = await _time(() async {
          await tester.tap(find.byKey(mealsDayPreviousKey));
          await tester.pumpAndSettle();
        });
        now['open Cá nhân'] = await _time(() async {
          router.go(AppRoutes.mealsMe);
          await tester.pumpAndSettle();
        });
        now['open Đi chợ, Cuối tuần'] = await _time(() async {
          router.go(AppRoutes.mealsShopping);
          await tester.pumpAndSettle();
          container
              .read(shoppingRangeChoiceProvider.notifier)
              .selectPreset(MealRangePreset.weekend);
          await tester.pumpAndSettle();
        });

        now.forEach(
          (key, value) =>
              timings[key] = timings.containsKey(key) && timings[key]! < value
              ? timings[key]!
              : value,
        );
        router.go(AppRoutes.household);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      for (final MapEntry(:key, :value) in timings.entries) {
        expect(value, lessThan(_budget), reason: '$key: $value');
      }
    });

    testWidgets('the derived data of each screen is worked out quickly', (
      tester,
    ) async {
      final backend = MemoryNutritionBackend(server);
      await _pump(tester, backend, AppRoutes.household);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WidgetsApp)),
      );
      final steps = <String, void Function()>{
        'items by day': () => container.invalidate(mealsItemsByDayProvider),
        'meals of the household': () =>
            container.read(mealGroupsForProvider(null, _today)),
        'intake of one person': () =>
            container.read(personIntakeOfProvider('p1', _today)),
        'week table': () => container.read(weekTableOfProvider('p1', 1)),
        'weight chart': () => container.read(weightChartOfProvider('p1')),
        'deficit': () => container.read(deficitOfProvider('p1')),
        'shopping list': () => container.read(shoppingListForProvider),
      };
      for (final MapEntry(:key, :value) in steps.entries) {
        final watch = Stopwatch()..start();
        value();
        if (key == 'items by day') container.read(mealsItemsByDayProvider);
        expect(watch.elapsed, lessThan(_budget), reason: '$key: $watch');
      }
    });
  });

  group('a change of one item builds that row only', () {
    testWidgets('the other rows are not built again', (tester) async {
      final backend = MemoryNutritionBackend(MemoryNutritionServer());
      final writer = backend.writer(_scope);
      MealPlanItem item(
        String id,
        String profile,
        MealType meal,
        String food,
      ) => fixtures
          .item(id: id, profileId: profile, occurredOn: _today, foodId: food)
          .copyWith(meal: meal);
      await writer.write([
        for (var p = 1; p <= 2; p++)
          ProfileChange.create(
            fixtures
                .profile(id: 'p$p', planStartOn: CalendarDay(2026, 12, 7))
                .copyWith(
                  displayName: 'Người $p',
                  membershipId: p == 1 ? 'm1' : null,
                ),
          ),
        for (var f = 1; f <= 6; f++)
          FoodChange.create(fixtures.food(id: 'f$f')),
        // One dish per row: every person eats different foods.
        for (var f = 1; f <= 4; f++)
          PlanItemChange.create(item('a$f', 'p1', MealType.lunch, 'f$f')),
        for (var f = 5; f <= 6; f++)
          PlanItemChange.create(item('b$f', 'p2', MealType.lunch, 'f$f')),
      ]);
      await _pump(tester, backend, AppRoutes.meals);
      expect(find.byKey(mealsRowKey('a1')), findsOneWidget);

      final rebuilt = <String>[];
      final before = debugOnRebuildDirtyWidget;
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        final key = element.widget.key;
        if (key is ValueKey<String> && key.value.startsWith('meals-row-')) {
          rebuilt.add(key.value);
        }
      };
      addTearDown(() => debugOnRebuildDirtyWidget = before);

      await writer.write([
        PlanItemChange.update(
          item('a1', 'p1', MealType.lunch, 'f1').copyWith(
            status: ItemStatus.eaten,
            editedAt: DateTime.utc(2026, 12, 15),
          ),
        ),
      ]);
      await tester.pumpAndSettle();
      debugOnRebuildDirtyWidget = before;

      expect(rebuilt, contains('meals-row-a1'));
      expect(
        rebuilt.where((key) => key != 'meals-row-a1'),
        isEmpty,
        reason: 'rebuilt rows: $rebuilt',
      );

      // A change of the quantity shows on that row, and still only on it.
      rebuilt.clear();
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        final key = element.widget.key;
        if (key == mealsRowKey('a2') || key == mealsRowKey('a3')) {
          rebuilt.add((key! as ValueKey<String>).value);
        }
      };
      await writer.write([
        PlanItemChange.update(
          item(
            'a2',
            'p1',
            MealType.lunch,
            'f2',
          ).copyWith(quantity: 3, editedAt: DateTime.utc(2026, 12, 16)),
        ),
      ]);
      await tester.pumpAndSettle();
      debugOnRebuildDirtyWidget = before;
      expect(rebuilt, contains('meals-row-a2'));
      expect(rebuilt, isNot(contains('meals-row-a3')));
      expect(find.textContaining('3'), findsWidgets);
    });
  });
}
