import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_proposal_repository.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meal_plan_preview.dart';
import 'package:our_money/domain/nutrition/meal_plan_proposal.dart';
import 'package:our_money/domain/nutrition/meal_plan_proposal_use_cases.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import '../../support/fake_proposal_repository.dart';
import 'nutrition_fixtures.dart' as fixtures;

const _scope = NutritionScope(householdId: 'h1', uid: 'u1');

void main() {
  final day1 = CalendarDay(2026, 12, 16);
  final day2 = CalendarDay(2026, 12, 17);
  final now = DateTime.utc(2026, 12, 15, 8);
  final food = fixtures.food();
  final foods = {food.id: food};
  final profile = fixtures.profile();

  MealPlanProposal proposal({
    MealPlanMode mode = MealPlanMode.add,
    List<ProposedMealItem>? items,
  }) => MealPlanProposal(
    id: 'prop1',
    profileId: 'p1',
    mode: mode,
    items:
        items ??
        [
          ProposedMealItem(
            day: day1,
            meal: MealType.lunch,
            foodId: 'f1',
            quantity: 1,
          ),
          ProposedMealItem(
            day: day2,
            meal: MealType.dinner,
            foodId: 'f1',
            quantity: 2,
          ),
        ],
    clientName: 'Claude',
    createdAt: now,
    expiresAt: now.add(const Duration(days: 7)),
  );

  MealPlanItem existing(
    String id, {
    CalendarDay? on,
    MealType meal = MealType.lunch,
    ItemStatus status = ItemStatus.open,
    bool unplanned = false,
  }) => fixtures
      .item(
        id: id,
        occurredOn: on ?? day1,
        status: status,
        unplanned: unplanned,
      )
      .copyWith(meal: meal);

  group('replacedItems', () {
    test('only open planned items in a pair of the proposal', () {
      final items = [
        existing('open'),
        existing('eaten', status: ItemStatus.eaten),
        existing('skipped', status: ItemStatus.skipped),
        existing('extra', unplanned: true, status: ItemStatus.eaten),
        existing('other-meal', meal: MealType.snack),
        existing('other-day', on: CalendarDay(2026, 12, 20)),
      ];
      final replaced = replacedItems(
        proposal(mode: MealPlanMode.replace),
        items,
      );
      expect([for (final item in replaced) item.id], ['open']);
    });

    test('add replaces nothing', () {
      expect(replacedItems(proposal(), [existing('open')]), isEmpty);
    });
  });

  group('mealPlanPreview', () {
    test('adds the proposed items to the totals of each day', () {
      final days = mealPlanPreview(proposal(), [existing('a')], foods);
      expect(days.map((d) => d.day), [day1, day2]);
      // 150 g of 200 kcal per 100 g: 300 kcal per bát.
      expect(days[0].kcal, 600);
      expect(days[1].kcal, 600);
      expect(days[0].protein, 30);
    });

    test('a replaced item is marked and left out of the totals', () {
      final days = mealPlanPreview(proposal(mode: MealPlanMode.replace), [
        existing('open'),
      ], foods);
      expect(days[0].kcal, 300);
      expect(days[0].lines.where((line) => line.replaced), hasLength(1));
    });
  });

  group('mealPlanProblem', () {
    test('a deleted food or profile', () {
      expect(
        mealPlanProblem(proposal(), profile: profile, foods: foods),
        isNull,
      );
      expect(
        mealPlanProblem(
          proposal(),
          profile: profile,
          foods: {'f1': fixtures.food(deletedAt: now)},
        ),
        MealPlanProblem.foodGone,
      );
      expect(
        mealPlanProblem(
          proposal(),
          profile: fixtures.profile(deletedAt: now),
          foods: foods,
        ),
        MealPlanProblem.profileGone,
      );
      expect(
        mealPlanProblem(proposal(), profile: null, foods: foods),
        MealPlanProblem.profileGone,
      );
    });
  });

  group('apply', () {
    late MemoryNutritionServer server;
    late NutritionWriter writer;
    late FakeProposalRepository repository;
    late MealPlanProposalUseCases useCases;
    var clock = DateTime.utc(2026, 12, 15, 8);

    DateTime tick() => clock = clock.add(const Duration(minutes: 1));

    setUp(() {
      server = MemoryNutritionServer();
      writer = MemoryNutritionBackend(server, clock: tick).writer(_scope);
      repository = FakeProposalRepository();
      useCases = MealPlanProposalUseCases(
        writer: writer,
        proposals: repository,
      );
    });

    Map<String, Map<String, Object?>> stored() =>
        server.documents(nutritionPlanItemsCollection);

    Future<Result<MealPlanApplied, Failure>> apply(
      MealPlanProposal p, {
      List<MealPlanItem> items = const [],
      bool canEdit = true,
      DateTime? at,
    }) => useCases.apply(
      proposal: p,
      householdId: 'h1',
      membershipId: 'm1',
      canEdit: canEdit,
      now: at ?? now,
      items: items,
      foods: foods,
      profile: profile,
    );

    test('add creates the items as open ai items and confirms', () async {
      final result = await apply(proposal());
      final applied = (result as Ok<MealPlanApplied, Failure>).value;
      expect(applied.added, 2);
      expect(applied.firstDay, day1);
      expect(stored(), hasLength(2));
      final first = stored()[nutritionProposalItemId('prop1', 0)]!;
      expect(first['origin'], 'ai');
      expect(first['proposal_id'], 'prop1');
      expect(first['status'], 'open');
      expect(repository.confirmed, ['prop1']);
    });

    test('replace soft deletes open items, keeps the marked ones', () async {
      final open = existing('open');
      final eaten = existing('eaten', status: ItemStatus.eaten);
      await writer.write([
        PlanItemChange.create(open),
        PlanItemChange.create(eaten),
      ]);
      await apply(proposal(mode: MealPlanMode.replace), items: [open, eaten]);
      expect(stored()['open']!['deleted_at'], isNotNull);
      expect(stored()['eaten']!['deleted_at'], isNull);
      expect(stored(), hasLength(4));
    });

    test('applying again creates no duplicate and removes nothing', () async {
      final p = proposal(mode: MealPlanMode.replace);
      await apply(p);
      final live = {
        for (final entry in stored().entries)
          if (entry.value['deleted_at'] == null) entry.key,
      };
      final again = await apply(
        p,
        items: [
          existing(nutritionProposalItemId('prop1', 0))
              .copyWith(proposalId: 'prop1', origin: ItemOrigin.ai),
          existing(
            nutritionProposalItemId('prop1', 1),
            on: day2,
            meal: MealType.dinner,
          ).copyWith(proposalId: 'prop1', origin: ItemOrigin.ai),
        ],
      );
      expect((again as Ok<MealPlanApplied, Failure>).value.added, 0);
      expect(stored(), hasLength(2));
      expect({
        for (final entry in stored().entries)
          if (entry.value['deleted_at'] == null) entry.key,
      }, live);
    });

    test(
      'an item deleted after an earlier apply is not created again',
      () async {
        final result = await useCases.apply(
          proposal: proposal(),
          householdId: 'h1',
          membershipId: 'm1',
          canEdit: true,
          now: now,
          items: const [],
          foods: foods,
          profile: profile,
          storedIds: {nutritionProposalItemId('prop1', 0)},
        );
        expect((result as Ok<MealPlanApplied, Failure>).value.added, 1);
        expect(stored().keys, [nutritionProposalItemId('prop1', 1)]);
      },
    );

    test('a viewer cannot apply, even for their own profile', () async {
      final result = await apply(proposal(), canEdit: false);
      expect(
        (result as Err<MealPlanApplied, Failure>).error,
        isA<PermissionDeniedFailure>(),
      );
      expect(stored(), isEmpty);
      expect(repository.confirmed, isEmpty);
    });

    test('an expired proposal or a deleted food is not found', () async {
      final late = await apply(
        proposal(),
        at: now.add(const Duration(days: 8)),
      );
      expect(
        (late as Err<MealPlanApplied, Failure>).error,
        isA<NotFoundFailure>(),
      );
      final gone = await useCases.apply(
        proposal: proposal(),
        householdId: 'h1',
        membershipId: 'm1',
        canEdit: true,
        now: now,
        items: const [],
        foods: {'f1': fixtures.food(deletedAt: now)},
        profile: profile,
      );
      expect(
        (gone as Err<MealPlanApplied, Failure>).error,
        isA<NotFoundFailure>(),
      );
      expect(stored(), isEmpty);
    });
  });

  group('mealPlanProposalFrom', () {
    Map<String, Object?> data() => {
      'id': 'prop1',
      'action': 'meal_plan',
      'target_id': 'p1',
      'created_at': null,
      'expires_at': null,
      'payload': {'mode': 'add', 'items': <Object?>[], 'note': null},
    };

    test('a proposal without timestamps is ignored', () {
      expect(mealPlanProposalFrom(data()), isNull);
    });

    test('a transaction proposal is not a meal plan', () {
      expect(mealPlanProposalFrom({...data(), 'action': 'create'}), isNull);
    });
  });
}
