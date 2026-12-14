import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meals_today.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;

const _scope = NutritionScope(householdId: 'h1', uid: 'u1');

Future<void> _settle() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late MemoryNutritionServer server;
  late MemoryNutritionBackend backend;
  late ProviderContainer container;
  var now = DateTime.utc(2026, 12, 14, 8);

  setUp(() async {
    now = DateTime.utc(2026, 12, 14, 8);
    server = MemoryNutritionServer();
    backend = MemoryNutritionBackend(server, clock: () => now);
    container = ProviderContainer(
      overrides: [
        nutritionBackendProvider.overrideWithValue(backend),
        ledgerScopeProvider.overrideWithValue(
          const LedgerScope(householdId: 'h1', uid: 'u1', membershipId: 'm1'),
        ),
        appClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    container.listen(nutritionStateProvider, (_, _) {});
    backend.setSettings(
      NutritionSettings(
        editedAt: DateTime.utc(2026, 12),
        enabled: true,
        consentId: 'c1',
      ),
    );
    await _settle();
  });

  Future<void> write(List<NutritionChange> changes) async {
    await backend.writer(_scope).write(changes);
    await _settle();
  }

  NutritionProfile person(
    String id,
    String name, {
    String? membershipId,
    DateTime? deletedAt,
  }) => fixtures
      .profile(id: id, deletedAt: deletedAt)
      .copyWith(displayName: name, membershipId: membershipId);

  test(
    'liveProfiles lists live profiles by name and hides deleted ones',
    () async {
      expect(container.read(liveProfilesProvider), isEmpty);
      await write([
        ProfileChange.create(person('p2', 'Bình')),
        ProfileChange.create(person('p1', 'an')),
        ProfileChange.create(person('p3', 'Chi')),
      ]);
      expect(
        [for (final p in container.read(liveProfilesProvider)) p.id],
        ['p1', 'p2', 'p3'],
      );
      await write([
        ProfileChange.delete(container.read(liveProfilesProvider)[1]),
      ]);
      expect(
        [for (final p in container.read(liveProfilesProvider)) p.id],
        ['p1', 'p3'],
      );
    },
  );

  test(
    'profilePlan follows the profile and is null once it is deleted',
    () async {
      await write([ProfileChange.create(person('p1', 'An'))]);
      final before = container.read(profilePlanProvider('p1'))!;
      expect(before.dailyTarget, greaterThan(0));
      expect(container.read(profilePlanProvider('nope')), isNull);

      now = now.add(const Duration(minutes: 1));
      final stored = container.read(nutritionProfileProvider('p1'))!;
      await write([ProfileChange.update(stored.copyWith(goalWeightKg: 50))]);
      final after = container.read(profilePlanProvider('p1'))!;
      expect(after.dailyTarget, lessThanOrEqualTo(before.dailyTarget));
      expect(after.kgToLose, greaterThan(before.kgToLose));

      now = now.add(const Duration(minutes: 1));
      await write([
        ProfileChange.delete(container.read(nutritionProfileProvider('p1'))!),
      ]);
      expect(container.read(profilePlanProvider('p1')), isNull);
    },
  );

  test(
    'the plan of one profile does not notify when another changes',
    () async {
      await write([
        ProfileChange.create(person('p1', 'An')),
        ProfileChange.create(person('p2', 'Bình')),
      ]);
      var notified = 0;
      container.listen(profilePlanProvider('p1'), (_, _) => notified++);
      now = now.add(const Duration(minutes: 1));
      final other = container.read(nutritionProfileProvider('p2'))!;
      await write([ProfileChange.update(other.copyWith(age: 41))]);
      expect(notified, 0);
    },
  );

  test('ownProfile and shownProfile: chosen, else own, else first', () async {
    expect(container.read(shownProfileProvider), isNull);
    await write([
      ProfileChange.create(person('p1', 'An')),
      ProfileChange.create(person('p2', 'Bình', membershipId: 'm1')),
    ]);
    expect(container.read(ownProfileProvider)!.id, 'p2');
    expect(container.read(shownProfileProvider)!.id, 'p2');

    container.read(selectedMealsProfileProvider.notifier).select('p1');
    expect(container.read(shownProfileProvider)!.id, 'p1');

    container.read(selectedMealsProfileProvider.notifier).select('gone');
    expect(container.read(shownProfileProvider)!.id, 'p2');
  });

  test(
    'shownProfile is the first one when nobody is linked to the member',
    () async {
      await write([
        ProfileChange.create(person('p2', 'Bình')),
        ProfileChange.create(person('p1', 'An')),
      ]);
      expect(container.read(ownProfileProvider), isNull);
      expect(container.read(shownProfileProvider)!.id, 'p1');
    },
  );

  test(
    'restorableProfiles keeps the deleted ones inside the 30 days',
    () async {
      await write([
        ProfileChange.create(person('p1', 'An')),
        ProfileChange.create(person('p2', 'Bình')),
      ]);
      now = now.add(const Duration(days: 1));
      await write([
        ProfileChange.delete(container.read(nutritionProfileProvider('p1'))!),
      ]);
      final entry = container.read(restorableProfilesProvider).single;
      expect(entry.profile.id, 'p1');
      expect(entry.daysLeft, 30);
    },
  );

  test('latestWeighInOf is the newest weigh-in of the profile', () async {
    await write([ProfileChange.create(person('p1', 'An'))]);
    expect(container.read(latestWeighInOfProvider('p1')), isNull);
    await write([
      WeightChange.create(
        WeightEntry(
          id: 'w1',
          profileId: 'p1',
          occurredOn: CalendarDay(2026, 12, 3),
          weightKg: 64,
          editedAt: now,
        ),
      ),
      WeightChange.create(
        WeightEntry(
          id: 'w2',
          profileId: 'p1',
          occurredOn: CalendarDay(2026, 12, 9),
          weightKg: 63,
          editedAt: now,
        ),
      ),
    ]);
    expect(container.read(latestWeighInOfProvider('p1'))!.id, 'w2');
  });

  test('without the module on there is no state and no use cases', () async {
    backend.setSettings(NutritionSettings(editedAt: DateTime.utc(2026, 12)));
    await _settle();
    expect(container.read(liveProfilesProvider), isEmpty);
    expect(container.read(nutritionLoadedProvider), isFalse);
    expect(container.read(nutritionProfileUseCasesProvider), isNull);
  });

  group('Today providers (Story 21.7)', () {
    final day = CalendarDay(2026, 12, 14);

    ProviderContainer containerFor(NutritionState state) {
      final scoped = ProviderContainer(
        overrides: [
          nutritionStateProvider.overrideWith((ref) => Stream.value(state)),
          nutritionSettingsProvider.overrideWith(
            (ref) => Stream.value(
              NutritionSettings(
                editedAt: DateTime.utc(2026, 12),
                enabled: true,
                consentId: 'c1',
              ),
            ),
          ),
          appClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(scoped.dispose);
      scoped
        ..listen(nutritionStateProvider, (_, _) {})
        ..listen(nutritionEnabledProvider, (_, _) {});
      return scoped;
    }

    NutritionState stateWith(List<MealPlanItem> items) => NutritionState(
      profiles: {'p1': person('p1', 'An'), 'p2': person('p2', 'Bình')},
      foods: {'f1': fixtures.food()},
      items: {for (final item in items) item.id: item},
    );

    test('the day and the person default to today and the household', () async {
      final scoped = containerFor(stateWith(const []));
      await _settle();
      expect(scoped.read(shownMealsDayProvider), day);
      expect(scoped.read(shownMealsViewProvider), isNull);
      scoped.read(mealsViewProvider.notifier).select('p2');
      expect(scoped.read(shownMealsViewProvider), 'p2');
      // A profile that is gone falls back to the household.
      scoped.read(mealsViewProvider.notifier).select('p9');
      expect(scoped.read(shownMealsViewProvider), isNull);
      scoped.read(mealsDayProvider.notifier).select(CalendarDay(2026, 12, 15));
      expect(scoped.read(shownMealsDayProvider), CalendarDay(2026, 12, 15));
    });

    test('the intake and the groups come from the state, per person', () async {
      final scoped = containerFor(
        stateWith([
          fixtures.item(id: 'a', occurredOn: day, status: ItemStatus.eaten),
          fixtures.item(id: 'b', profileId: 'p2', occurredOn: day),
        ]),
      );
      await _settle();
      final first = scoped.read(personIntakeOfProvider('p1', day))!;
      expect(first.kcal, closeTo(300, 1e-9));
      // An open item counts as eaten until it is skipped (FR-75).
      expect(scoped.read(personIntakeOfProvider('p2', day))!.kcal, 300);
      expect(scoped.read(personIntakeOfProvider('nope', day)), isNull);
      final everyone = scoped.read(mealGroupsForProvider(null, day));
      expect(everyone[1].rows.single.people, 2);
      final one = scoped.read(mealGroupsForProvider('p2', day));
      expect(one[1].rows.single.parts.single.itemId, 'b');
    });

    test(
      'Home shows the next meal by the clock, and nothing when off',
      () async {
        now = DateTime.utc(2026, 12, 14, 15);
        final scoped = containerFor(
          stateWith([
            fixtures
                .item(id: 'a', occurredOn: day)
                .copyWith(meal: MealType.snack),
          ]),
        );
        await _settle();
        final home = scoped.read(homeMealsProvider)!;
        expect(home.meal, nextMealAt(now.toLocal().hour));
        expect(home.intakes.length, 2);
        final empty = containerFor(const NutritionState());
        await _settle();
        expect(empty.read(homeMealsProvider), isNull);
      },
    );

    test('a day switch rebuilds in a second with 35,000 items', () async {
      final profiles = {
        for (var p = 0; p < 4; p++) 'p$p': person('p$p', 'Người $p'),
      };
      final foods = {
        for (var f = 0; f < 500; f++)
          'f$f': fixtures.food(id: 'f$f', unit: 'g', gramsPerUnit: 1),
      };
      final items = <String, MealPlanItem>{};
      for (var n = 0; n < 35000; n++) {
        final item = fixtures
            .item(
              id: 'i$n',
              profileId: 'p${n % 4}',
              occurredOn: day.addDays(-(n % 60)),
              foodId: 'f${n % 500}',
              quantity: 100,
              status: ItemStatus.eaten,
            )
            .copyWith(meal: MealType.values[n % 4]);
        items[item.id] = item;
      }
      final scoped = containerFor(
        NutritionState(profiles: profiles, foods: foods, items: items),
      );
      await _settle();
      // Warm: the first build groups every item once.
      scoped.read(mealGroupsForProvider(null, day));
      final watch = Stopwatch()..start();
      final other = day.addDays(-7);
      scoped.read(mealGroupsForProvider(null, other));
      for (final id in profiles.keys) {
        scoped.read(personIntakeOfProvider(id, other));
      }
      watch.stop();
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    });
  });

  group('Meal edit providers (Story 21.8)', () {
    test('mealItem is the item by ID and ignores other items', () async {
      await write([
        ProfileChange.create(person('p1', 'An')),
        FoodChange.create(fixtures.food()),
        PlanItemChange.create(fixtures.item()),
      ]);
      var calls = 0;
      container.listen(mealItemProvider('i1'), (_, _) => calls++);
      expect(container.read(mealItemProvider('i1'))?.id, 'i1');
      expect(container.read(mealItemProvider('nope')), isNull);

      now = now.add(const Duration(minutes: 1));
      await write([PlanItemChange.create(fixtures.item(id: 'i2'))]);
      expect(calls, 0);

      now = now.add(const Duration(minutes: 1));
      final stored = container.read(mealItemProvider('i1'))!;
      await write([PlanItemChange.update(stored.copyWith(quantity: 3))]);
      expect(calls, 1);
      expect(container.read(mealItemProvider('i1'))!.quantity, 3);
    });

    test('mealsEditRight follows the membership', () async {
      expect(container.read(mealsEditRightProvider).ownProfileId, isNull);
      await write([
        ProfileChange.create(person('p1', 'An', membershipId: 'm1')),
        ProfileChange.create(person('p2', 'Bình')),
      ]);
      final right = container.read(mealsEditRightProvider);
      expect(right.ownProfileId, 'p1');
      // No household is open here, so the member cannot edit everything.
      expect(right.all, isFalse);
    });

    test('mealsEditRight is all for a member who can edit meals', () async {
      final editor = ProviderContainer(
        overrides: [
          nutritionBackendProvider.overrideWithValue(backend),
          ledgerScopeProvider.overrideWithValue(
            const LedgerScope(householdId: 'h1', uid: 'u1', membershipId: 'm1'),
          ),
          canEditMealsProvider.overrideWithValue(true),
        ],
      );
      addTearDown(editor.dispose);
      expect(editor.read(mealsEditRightProvider).all, isTrue);
    });

    test('the use cases exist while the module is on', () async {
      expect(container.read(nutritionMealUseCasesProvider), isNotNull);
    });

    test(
      'foodPickerSections: favorites first, then groups, by search',
      () async {
        await write([
          FoodChange.create(
            fixtures.food().copyWith(name: 'Cơm trắng', group: 'Tinh bột'),
          ),
          FoodChange.create(
            fixtures
                .food(id: 'f2')
                .copyWith(name: 'Trứng gà', group: 'Đạm', favorite: true),
          ),
          FoodChange.create(
            fixtures.food(id: 'f3').copyWith(name: 'Rau muống', group: 'Rau'),
          ),
        ]);
        final all = container.read(foodPickerSectionsProvider(''));
        expect(all.first.favorites, isTrue);
        expect([for (final f in all.first.foods) f.id], ['f2']);
        expect(
          [for (final s in all.skip(1)) s.group],
          ['Đạm', 'Rau', 'Tinh bột'],
        );
        final found = container.read(foodPickerSectionsProvider('rau muong'));
        expect(found, hasLength(1));
        expect(found.single.group, 'Rau');
        expect(container.read(foodPickerSectionsProvider('zzz')), isEmpty);
      },
    );
  });
}
