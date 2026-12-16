import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:our_money/domain/plan/plan_ports.dart';
import 'package:our_money/domain/plan/promo_redeem.dart';
import 'package:our_money/presentation/plan/plan_screen.dart';

import '../test/support/fake_household_repository.dart';
import '../test/support/shell_harness.dart';
import 'support/screenshots.dart';

const String _secondId = '019a0000-0000-7000-8000-000000000000';

/// The server of Story 18.1 in memory: one gift of the user that applies to
/// one household, the plan of each household following it, as
/// `applyEntitlement` and `recomputeHouseholdPlan` do. The Command, the rules
/// and the recompute are tested on the Emulator in `functions/test/` and
/// `test/rules/`; this test runs the screens. Checked with `flutter analyze`
/// in the batch; the epic QA step runs it.
class _InMemoryPlanServer implements PlanReader, PlanEntitlementsRepository {
  new(String appliedTo) : _appliedTo = appliedTo;

  String? _appliedTo;
  final StreamController<void> _changes = StreamController.broadcast();

  PlanEntitlement get _gift => PlanEntitlement(
    id: 'gift',
    kind: PlanSourceKind.grant,
    tier: PlanTier.premium,
    appliedHouseholdId: _appliedTo,
    startsAt: null,
    expiresAt: null,
    revokedAt: null,
  );

  EffectivePlan _planOf(String householdId) => householdId == _appliedTo
      ? const EffectivePlan(
          tier: PlanTier.premium,
          source: PlanSourceKind.grant,
        )
      : EffectivePlan.free;

  @override
  Future<Result<RedeemOutcome, RedeemFailure>> redeemCode({
    required String code,
    required String deviceId,
    String? householdId,
  }) async => const Err(RedeemFailure.invalid);

  @override
  Stream<EffectivePlan> watchPlan(String householdId) async* {
    yield _planOf(householdId);
    await for (final _ in _changes.stream) {
      yield _planOf(householdId);
    }
  }

  @override
  Stream<HouseholdPlanTier> watch(String householdId) =>
      watchPlan(householdId).map(householdPlanTierOf);

  @override
  Stream<List<PlanEntitlement>> watchOwn(String uid) async* {
    yield [_gift];
    await for (final _ in _changes.stream) {
      yield [_gift];
    }
  }

  @override
  Future<Result<void, Failure>> apply({
    required String entitlementId,
    required String householdId,
  }) async {
    _appliedTo = householdId;
    _changes.add(null);
    return const Ok(null);
  }
}

/// Story 18.1: a gift from OurMoney applies to the first household, the
/// household shows Premium, the user moves it to the second household, and
/// the plans follow.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a gift moves from one household to another', (tester) async {
    final first = testHousehold();
    final households = FakeHouseholdRepository.owner(first)
      ..emit([
        first,
        testHousehold(
          id: _secondId,
          name: 'Nhà Ngoại',
          role: HouseholdRole.editor,
        ),
      ]);
    final server = _InMemoryPlanServer(first.id);
    await pumpShell(
      tester,
      location: AppRoutes.plan,
      households: households,
      overrides: [
        planSourceEnabledProvider.overrideWithValue(true),
        planReaderProvider.overrideWithValue(server),
        planEntitlementsRepositoryProvider.overrideWithValue(server),
      ],
    );

    expect(find.byKey(planEntitlementKey('gift')), findsOneWidget);
    expect(find.text('Premium'), findsWidgets);
    await takeScreenshot(binding, tester, 'plan_gift_applied_first');

    await tester.tap(find.byKey(planApplyKey('gift')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(planApplyChoiceKey(_secondId)));
    await tester.pumpAndSettle();

    // The household shown (the newest ID, the first) is now on Free.
    expect(find.text('Miễn phí'), findsWidgets);
    await takeScreenshot(binding, tester, 'plan_gift_applied_second');
  });
}
