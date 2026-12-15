import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/profile_rules.dart';
import 'package:our_money/domain/nutrition/profile_use_cases.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import 'nutrition_fixtures.dart';

const _scope = NutritionScope(householdId: 'h1', uid: 'u1');

Failure _failure(Result<NutritionProfile, Failure> result) =>
    (result as Err<NutritionProfile, Failure>).error;

NutritionProfile _draft({String? membershipId, String name = 'Người A'}) =>
    profile().copyWith(
      id: 'draft',
      consentId: '',
      displayName: name,
      membershipId: membershipId,
    );

void main() {
  late MemoryNutritionServer server;
  late MemoryNutritionBackend backend;
  late NutritionProfileUseCases useCases;
  var clock = DateTime.utc(2026, 12, 14, 8);
  var counter = 0;

  setUp(() {
    clock = DateTime.utc(2026, 12, 14, 8);
    counter = 0;
    server = MemoryNutritionServer();
    backend = MemoryNutritionBackend(server, clock: () => clock);
    useCases = NutritionProfileUseCases(
      backend: backend,
      writer: backend.writer(_scope),
      scope: _scope,
      newProfileId: () => 'p${++counter}',
    );
  });

  Map<String, Map<String, Object?>> stored() =>
      server.documents(nutritionProfilesCollection);

  Future<Result<NutritionProfile, Failure>> create(
    NutritionProfile draft, {
    Iterable<NutritionProfile> existing = const [],
    String? ownMembershipId,
  }) => useCases.create(
    draft,
    existing: existing,
    ownMembershipId: ownMembershipId,
    policyVersion: 2,
    locale: 'vi',
  );

  group('create', () {
    test(
      'records the consent first, then writes the profile with it',
      () async {
        final result = await create(
          _draft(membershipId: 'm1'),
          ownMembershipId: 'm1',
        );
        final created = (result as Ok<NutritionProfile, Failure>).value;
        expect(created.id, 'p1');
        expect(created.consentId, 'profile-consent-1');
        expect(backend.profileConsents, [
          (
            policyVersion: 2,
            locale: 'vi',
            subjectProfileId: 'p1',
            subjectIsSelf: true,
          ),
        ]);
        expect(stored().keys, ['p1']);
        expect(stored()['p1']!['consent_id'], 'profile-consent-1');
        expect(stored()['p1']!['created_by'], 'u1');
      },
    );

    test("a profile of someone else is not the caller's own", () async {
      await create(_draft(), ownMembershipId: 'm1');
      expect(backend.profileConsents.single.subjectIsSelf, isFalse);
    });

    test('offline: nothing is recorded or written', () async {
      backend.setOnline(online: false);
      final result = await create(_draft());
      expect(_failure(result), isA<NetworkRequiredFailure>());
      expect(stored(), isEmpty);
      expect(backend.profileConsents, isEmpty);
    });

    test('a refused consent writes no profile', () async {
      backend.failure = const PermissionDeniedFailure();
      final result = await create(_draft());
      expect(_failure(result), isA<PermissionDeniedFailure>());
      expect(stored(), isEmpty);
    });

    test('out of range values write nothing and record no consent', () async {
      final result = await create(_draft().copyWith(age: 5));
      expect(_failure(result), isA<InvalidDataFailure>());
      expect(backend.profileConsents, isEmpty);
      expect(stored(), isEmpty);
    });

    test(
      'the 11th live profile is refused, a deleted one does not count',
      () async {
        final ten = [for (var i = 0; i < 10; i++) profile(id: 'x$i')];
        expect(profileLimitReached(ten), isTrue);
        expect(
          _failure(await create(_draft(), existing: ten)),
          isA<ConflictFailure>(),
        );
        expect(backend.profileConsents, isEmpty);

        final nine = [
          for (var i = 0; i < 9; i++) profile(id: 'x$i'),
          profile(id: 'gone', deletedAt: DateTime.utc(2026, 12)),
        ];
        expect(profileLimitReached(nine), isFalse);
        expect(
          await create(_draft(), existing: nine),
          isA<Ok<NutritionProfile, Failure>>(),
        );
      },
    );

    test('a member gets one profile only', () async {
      final mine = profile(id: 'x1').copyWith(membershipId: 'm1');
      expect(memberHasProfile([mine], 'm1'), isTrue);
      expect(memberHasProfile([mine], 'm2'), isFalse);
      expect(
        memberHasProfile([mine.copyWith(deletedAt: DateTime.utc(2026))], 'm1'),
        isFalse,
      );
      final result = await create(
        _draft(membershipId: 'm1'),
        existing: [mine],
        ownMembershipId: 'm1',
      );
      expect(_failure(result), isA<ConflictFailure>());
      expect(stored(), isEmpty);
    });
  });

  group('update', () {
    late NutritionProfile created;

    setUp(() async {
      created = ((await create(
        _draft(membershipId: 'm1'),
        ownMembershipId: 'm1',
      )) as Ok<NutritionProfile, Failure>).value;
    });

    test('works offline: shown at once, sent when back online', () async {
      backend.setOnline(online: false);
      clock = clock.add(const Duration(minutes: 5));
      final result = await useCases.update(
        created,
        created.copyWith(goalWeightKg: 55, membershipId: 'other'),
      );
      expect(result, isA<Ok<NutritionProfile, Failure>>());
      expect(stored()['p1']!['goal_weight_kg'], 60);
      backend.setOnline(online: true);
      await Future<void>.delayed(Duration.zero);
      expect(stored()['p1']!['goal_weight_kg'], 55);
      // The member and the consent stay those of the stored profile.
      expect(stored()['p1']!['membership_id'], 'm1');
      expect(stored()['p1']!['consent_id'], 'profile-consent-1');
    });

    test('a value out of range is refused', () async {
      final result = await useCases.update(
        created,
        created.copyWith(heightCm: 50),
      );
      expect(_failure(result), isA<InvalidDataFailure>());
    });

    test('a deleted profile cannot be edited', () async {
      final result = await useCases.update(
        created.copyWith(deletedAt: DateTime.utc(2026, 12, 14)),
        created,
      );
      expect(_failure(result), isA<NotFoundFailure>());
    });

    test(
      'a new stretch takes the day and weight of the latest weigh-in',
      () async {
        clock = clock.add(const Duration(minutes: 5));
        final weigh = WeightEntry(
          id: 'w1',
          profileId: created.id,
          occurredOn: CalendarDay(2026, 12, 10),
          weightKg: 62.5,
          editedAt: clock,
        );
        final result = await useCases.startNewStretch(created, weigh);
        final next = (result as Ok<NutritionProfile, Failure>).value;
        expect(next.planStartOn, CalendarDay(2026, 12, 10));
        expect(next.startWeightKg, 62.5);
        expect(stored()['p1']!['plan_start_on'], '2026-12-10');
        expect(stored()['p1']!['start_weight_kg'], 62.5);
      },
    );
  });

  group('delete and restore', () {
    late NutritionProfile created;

    setUp(() async {
      created =
          ((await create(_draft())) as Ok<NutritionProfile, Failure>).value;
    });

    test('a soft delete keeps the document, restore brings it back', () async {
      clock = clock.add(const Duration(days: 1));
      final deleted = ((await useCases.delete(
        created,
      )) as Ok<NutritionProfile, Failure>).value;
      expect(deleted.deletedAt, clock);
      expect(stored()['p1']!['deleted_at'], isNotNull);

      clock = clock.add(const Duration(days: 29));
      final restored = await useCases.restore(deleted);
      expect(restored, isA<Ok<NutritionProfile, Failure>>());
      expect(stored()['p1']!['deleted_at'], isNull);
    });

    test('after 30 days the restore is a conflict', () async {
      final deleted = ((await useCases.delete(
        created,
      )) as Ok<NutritionProfile, Failure>).value;
      clock = clock.add(const Duration(days: 31));
      expect(_failure(await useCases.restore(deleted)), isA<ConflictFailure>());
    });

    test(
      'restore refuses past the limit or for a member who has another',
      () async {
        final deleted = ((await useCases.delete(
          created,
        )) as Ok<NutritionProfile, Failure>).value;
        final full = [
          for (var i = 0; i < maxNutritionProfiles; i++)
            profile().copyWith(id: 'x$i'),
        ];
        expect(
          _failure(await useCases.restore(deleted, existing: full)),
          isA<ConflictFailure>(),
        );
        final linked = deleted.copyWith(membershipId: 'm1');
        expect(
          _failure(
            await useCases.restore(
              linked,
              existing: [profile().copyWith(id: 'y', membershipId: 'm1')],
            ),
          ),
          isA<ConflictFailure>(),
        );
        expect(stored()['p1']!['deleted_at'], isNotNull);
      },
    );

    test('a live profile cannot be restored', () async {
      expect(
        _failure(await useCases.restore(created)),
        isA<InvalidDataFailure>(),
      );
    });
  });

  group('purge', () {
    late NutritionProfile mine;

    setUp(() async {
      mine = ((await create(_draft())) as Ok<NutritionProfile, Failure>).value;
      final other = ((await create(
        _draft(name: 'Người B'),
      )) as Ok<NutritionProfile, Failure>).value;
      final writer = backend.writer(_scope);
      await writer.write([
        PlanItemChange.create(item(profileId: mine.id)),
        PlanItemChange.create(item(id: 'i2', profileId: other.id)),
        WeightChange.create(
          WeightEntry(
            id: 'w1',
            profileId: mine.id,
            occurredOn: CalendarDay(2026, 12, 1),
            weightKg: 60,
            editedAt: clock,
          ),
        ),
        WeightChange.create(
          WeightEntry(
            id: 'w2',
            profileId: other.id,
            occurredOn: CalendarDay(2026, 12, 1),
            weightKg: 70,
            editedAt: clock,
          ),
        ),
      ]);
    });

    test('removes the profile, its items and weights, and no others', () async {
      expect(await useCases.purge(mine), isA<Ok<void, Failure>>());
      expect(stored().keys, ['p2']);
      expect(server.documents(nutritionPlanItemsCollection).keys, ['i2']);
      expect(server.documents(nutritionWeightsCollection).keys, ['w2']);
    });

    test('offline: a network failure and nothing is deleted', () async {
      backend.setOnline(online: false);
      final result = await useCases.purge(mine);
      expect(
        (result as Err<void, Failure>).error,
        isA<NetworkRequiredFailure>(),
      );
      expect(stored().keys, containsAll(['p1', 'p2']));
    });

    test('a refusal of the server comes back as the failure', () async {
      backend.failure = const PermissionDeniedFailure();
      final result = await useCases.purge(mine);
      expect(
        (result as Err<void, Failure>).error,
        isA<PermissionDeniedFailure>(),
      );
      expect(stored().keys, containsAll(['p1', 'p2']));
    });

    test('an unknown profile is not found', () async {
      await useCases.purge(mine);
      final result = await useCases.purge(mine);
      expect((result as Err<void, Failure>).error, isA<NotFoundFailure>());
    });
  });

  group('latestWeighIn', () {
    WeightEntry weigh(
      String id,
      int day, {
      String profile = 'p1',
      DateTime? deleted,
    }) => WeightEntry(
      id: id,
      profileId: profile,
      occurredOn: CalendarDay(2026, 12, day),
      weightKg: 60.0 + day,
      editedAt: DateTime.utc(2026, 12, day),
      deletedAt: deleted,
    );

    test('is the newest live entry of the profile', () {
      final entries = [
        weigh('a', 3),
        weigh('b', 9),
        weigh('c', 12, profile: 'p2'),
        weigh('d', 11, deleted: DateTime.utc(2026, 12, 12)),
      ];
      expect(latestWeighIn(entries, 'p1')!.id, 'b');
      expect(latestWeighIn(entries, 'p3'), isNull);
    });

    test('on the same day the later write wins', () {
      final first = weigh('a', 5);
      final second = first.copyWith(
        id: 'b',
        editedAt: DateTime.utc(2026, 12, 5, 12),
      );
      expect(latestWeighIn([first, second], 'p1')!.id, 'b');
    });
  });
}
