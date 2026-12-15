import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meal_plan_proposal.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/presentation/nutrition/meal_plan_proposal_screen.dart';
import 'package:our_money/presentation/nutrition/meal_plan_proposal_views.dart';
import 'package:our_money/presentation/proposals/proposals_screen.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/book_harness.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_proposal_repository.dart';
import '../../support/shell_harness.dart';

const _scope = NutritionScope(householdId: testHouseholdId, uid: 'u1');

/// Operating systems with their own goldens.
const Set<String> _goldenPlatforms = {'linux', 'windows'};

final DateTime _now = DateTime.utc(2026, 12, 15, 9);
final CalendarDay _day1 = CalendarDay(2026, 12, 16);
final CalendarDay _day2 = CalendarDay(2026, 12, 17);

MealPlanProposal _proposal({
  MealPlanMode mode = MealPlanMode.replace,
  String foodId = 'f1',
}) => MealPlanProposal(
  id: 'prop1',
  profileId: 'p1',
  mode: mode,
  items: [
    ProposedMealItem(
      day: _day1,
      meal: MealType.lunch,
      foodId: foodId,
      quantity: 1,
    ),
    ProposedMealItem(
      day: _day2,
      meal: MealType.dinner,
      foodId: 'f2',
      quantity: 150,
    ),
  ],
  note: 'Ít dầu mỡ, nhiều rau.',
  clientName: 'Claude',
  createdAt: _now,
  expiresAt: _now.add(const Duration(days: 7)),
);

void main() {
  late MemoryNutritionBackend backend;
  late FakeProposalRepository proposals;
  late GoRouter router;

  Future<void> pump(
    WidgetTester tester, {
    String location = '/household/meals',
    HouseholdRole role = HouseholdRole.owner,
    bool writeLocked = false,
    Size size = compactSize,
    double textScale = 1,
    MealPlanProposal? proposal,
    bool deleteFood = false,
  }) async {
    backend = MemoryNutritionBackend(MemoryNutritionServer());
    final writer = backend.writer(_scope);
    await writer.write([
      ProfileChange.create(fixtures.profile().copyWith(membershipId: 'm1')),
      FoodChange.create(
        fixtures.food().copyWith(name: 'Cơm trắng', kcalPer100g: 130),
      ),
      FoodChange.create(
        fixtures
            .food(id: 'f2', unit: 'g', gramsPerUnit: 1)
            .copyWith(name: 'Ức gà luộc', kcalPer100g: 165),
      ),
      PlanItemChange.create(
        fixtures.item(id: 'old', occurredOn: _day1, quantity: 2),
      ),
    ]);
    if (deleteFood) {
      await writer.write([
        FoodChange.delete(fixtures.food(id: 'f2', unit: 'g', gramsPerUnit: 1)),
      ]);
    }
    proposals = FakeProposalRepository(mealPlans: [proposal ?? _proposal()]);
    router = await pumpShell(
      tester,
      location: location,
      size: size,
      textScale: textScale,
      settle: false,
      clock: () => _now,
      ledger: MemoryLedgerBackend(bookServer()),
      households: FakeHouseholdRepository.owner(
        testHousehold(role: role, writeLocked: writeLocked),
      ),
      overrides: [
        nutritionBackendProvider.overrideWithValue(backend),
        proposalRepositoryProvider.overrideWithValue(proposals),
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
        enabled: true,
        consentId: 'c1',
      ),
    );
    await tester.pumpAndSettle();
  }

  Map<String, Map<String, Object?>> stored() =>
      backend.server.documents(nutritionPlanItemsCollection);

  group('S42 and S61', () {
    testWidgets('S42 lists the meal plan card, S61 shows the banner', (
      tester,
    ) async {
      await pump(tester);
      router.go(AppRoutes.proposals);
      await tester.pumpAndSettle();
      expect(find.byKey(mealPlanCardKey('prop1')), findsOneWidget);
      expect(find.byKey(proposalsConfirmAllKey), findsNothing);
      expect(find.textContaining('Thực đơn 2 ngày cho'), findsOneWidget);
      expect(find.textContaining('2 món'), findsOneWidget);
    });

    testWidgets('the banner opens S68', (tester) async {
      await pump(tester);
      expect(find.byType(MealPlanBanner), findsOneWidget);
      expect(find.byKey(mealPlanBannerKey), findsOneWidget);
      expect(find.text('1 thực đơn đề xuất từ AI'), findsOneWidget);
      await tester.tap(find.byKey(mealPlanBannerKey));
      await tester.pumpAndSettle();
      expect(find.text('Thực đơn AI đề xuất'), findsOneWidget);
      expect(find.byKey(mealPlanApplyKey), findsOneWidget);
    });
  });

  group('S68', () {
    testWidgets('shows each day with the totals after the apply', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsProposal('prop1'));
      expect(find.byKey(mealPlanDayKey('2026-12-16')), findsOneWidget);
      expect(find.byKey(mealPlanDayKey('2026-12-17')), findsOneWidget);
      // The old open lunch is replaced by the proposed one.
      expect(find.byKey(mealPlanReplaceTagKey), findsOneWidget);
      expect(find.text('Ít dầu mỡ, nhiều rau.'), findsOneWidget);
      expect(find.byKey(mealPlanApplyKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a deleted food warns and leaves only Bỏ', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsProposal('prop1'),
        deleteFood: true,
      );
      expect(find.byKey(mealPlanProblemKey), findsOneWidget);
      expect(find.byKey(mealPlanApplyKey), findsNothing);
      expect(find.byKey(mealPlanDismissKey), findsOneWidget);
    });

    testWidgets('a viewer has no Áp dụng, even on their own profile', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsProposal('prop1'),
        role: HouseholdRole.viewer,
      );
      expect(find.byKey(mealPlanReadOnlyKey), findsOneWidget);
      expect(find.byKey(mealPlanApplyKey), findsNothing);
    });

    testWidgets('a locked recorder has no Áp dụng', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsProposal('prop1'),
        role: HouseholdRole.editor,
        writeLocked: true,
      );
      expect(find.byKey(mealPlanApplyKey), findsNothing);
    });

    testWidgets('Áp dụng writes the items and confirms the proposal', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsProposal('prop1'));
      await tester.tap(find.byKey(mealPlanApplyKey));
      await tester.pumpAndSettle();
      expect(proposals.confirmed, ['prop1']);
      expect(stored()[nutritionProposalItemId('prop1', 0)], isNotNull);
      expect(stored()['old']!['deleted_at'], isNotNull);
      expect(find.text('Đã thêm 2 món'), findsOneWidget);
      expect(find.byKey(mealPlanApplyKey), findsNothing);
    });

    testWidgets('Bỏ marks it dismissed after the undo window', (tester) async {
      await pump(tester, location: AppRoutes.mealsProposal('prop1'));
      await tester.tap(find.byKey(mealPlanDismissKey));
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(proposals.dismissed, ['prop1']);
    });
  });

  group('goldens', () {
    final skip = !_goldenPlatforms.contains(Platform.operatingSystem);

    Future<void> expectGolden(String name) => expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
    );

    testWidgets('S68 compact', (tester) async {
      await pump(tester, location: AppRoutes.mealsProposal('prop1'));
      await expectGolden('meals_ai_preview_compact');
    }, skip: skip);

    testWidgets('S68 compact 200%', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsProposal('prop1'),
        textScale: 2,
      );
      await expectGolden('meals_ai_preview_compact_200');
    }, skip: skip);

    testWidgets('S68 medium', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsProposal('prop1'),
        size: const Size(768, 1024),
      );
      await expectGolden('meals_ai_preview_medium');
    }, skip: skip);

    testWidgets('S68 expanded', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsProposal('prop1'),
        size: expandedSize,
      );
      await expectGolden('meals_ai_preview_expanded');
    }, skip: skip);

    testWidgets('S42 meal plan card compact', (tester) async {
      await pump(tester);
      router.go(AppRoutes.proposals);
      await tester.pumpAndSettle();
      await expectGolden('proposals_meal_plan_card_compact');
    }, skip: skip);
  });

  test('the router exposes S68 below Ăn uống', () {
    expect(AppRoutes.mealsProposal('a b'), '/household/meals/proposal/a%20b');
  });
}
