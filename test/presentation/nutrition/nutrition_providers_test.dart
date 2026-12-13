import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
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
}
