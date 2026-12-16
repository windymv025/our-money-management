import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_promo.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:our_money/domain/plan/plan_ports.dart';
import 'package:our_money/domain/plan/promo_redeem.dart';
import 'package:our_money/presentation/admin/admin_promo_page.dart';
import 'package:our_money/presentation/admin/admin_reason_dialog.dart';
import 'package:our_money/presentation/plan/household_plan_row.dart';
import 'package:our_money/presentation/plan/plan_screen.dart';
import 'package:our_money/presentation/plan/redeem_code_sheet.dart';

import '../test/support/fake_admin_api.dart';
import '../test/support/fake_household_repository.dart';
import '../test/support/shell_harness.dart';
import 'support/screenshots.dart';

/// The server of Story 18.6 in memory: the batch the admin makes (two codes,
/// one use each) and the redemptions of the user, with the same rules as
/// `redeemCode`: a used code is `used_up`, a second code of the same batch is
/// `already_redeemed`. The Commands are tested on the Emulator in
/// `functions/test/promo_commands.test.ts`; this test runs the screens.
class _PromoServer {
  final List<String> codes = [];
  final Set<String> used = {};
  bool redeemedInBatch = false;

  RedeemOutcome? outcome;
  final StreamController<void> changes = StreamController.broadcast();
}

class _Admin extends FakeAdminApi {
  new(this._server);

  final _PromoServer _server;

  @override
  Future<Result<AdminCreatedBatch, AdminFailure>> createPromoBatch({
    required AdminPromoBatchInput input,
    required String reason,
  }) async {
    _server.codes
      ..clear()
      ..addAll([
        for (var i = 0; i < input.count; i++)
          '${input.prefix}-AAAA-BBBB-CC${i}0',
      ]);
    return Ok(
      AdminCreatedBatch(
        batchId: '019a0000-0000-7000-8000-000000000001',
        codes: List.of(_server.codes),
      ),
    );
  }
}

class _User implements PlanReader, PlanEntitlementsRepository {
  new(this._server, this._householdId);

  final _PromoServer _server;
  final String _householdId;

  EffectivePlan get _plan => _server.outcome == null
      ? EffectivePlan.free
      : const EffectivePlan(
          tier: PlanTier.premium,
          source: PlanSourceKind.promo,
        );

  @override
  Stream<EffectivePlan> watchPlan(String householdId) async* {
    yield _plan;
    await for (final _ in _server.changes.stream) {
      yield _plan;
    }
  }

  @override
  Stream<HouseholdPlanTier> watch(String householdId) =>
      watchPlan(householdId).map(householdPlanTierOf);

  @override
  Stream<List<PlanEntitlement>> watchOwn(String uid) async* {
    yield const [];
  }

  @override
  Future<Result<void, Failure>> apply({
    required String entitlementId,
    required String householdId,
  }) async => const Ok(null);

  @override
  Future<Result<RedeemOutcome, RedeemFailure>> redeemCode({
    required String code,
    required String deviceId,
    String? householdId,
  }) async {
    final known = _server.codes.any(
      (one) => normalizePromoCode(one) == normalizePromoCode(code),
    );
    if (!known) return const Err(RedeemFailure.invalid);
    if (_server.redeemedInBatch) {
      return const Err(RedeemFailure.alreadyRedeemed);
    }
    if (!_server.used.add(code)) return const Err(RedeemFailure.usedUp);
    _server.redeemedInBatch = true;
    final outcome = RedeemOutcome(appliedHouseholdId: _householdId, months: 3);
    _server.outcome = outcome;
    _server.changes.add(null);
    return Ok(outcome);
  }
}

/// Story 18.6 (web; the Commands are stood in for, so no Emulator is needed
/// here): an admin makes a batch of two codes and sees them once; a user
/// redeems the first code at S55 ("Đã nhận Premium"), S23 shows
/// "Premium · Mã ưu đãi"; the second code of the same batch says "Bạn đã dùng
/// một mã của đợt này". Checked with `flutter analyze` in the batch; the epic
/// QA step runs it.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('make a batch, redeem one code, the second is refused', (
    tester,
  ) async {
    final server = _PromoServer();
    final household = testHousehold();
    final user = _User(server, household.id);
    // Every pumpShell call passes the same set of overrides: the scope
    // cannot gain an override between two calls.
    final overrides = [
      adminApiProvider.overrideWithValue(_Admin(server)),
      adminEnabledProvider.overrideWithValue(true),
      flavorProvider.overrideWithValue(Flavor.dev),
      planSourceEnabledProvider.overrideWithValue(true),
      planReaderProvider.overrideWithValue(user),
      planEntitlementsRepositoryProvider.overrideWithValue(user),
    ];
    await pumpShell(
      tester,
      location: AppRoutes.adminPromo,
      size: expandedSize,
      households: FakeHouseholdRepository.owner(household),
      overrides: overrides,
    );

    await tester.enterText(find.byKey(adminPromoPrefixKey), 'TET');
    await tester.enterText(find.byKey(adminPromoCountKey), '2');
    await tester.enterText(find.byKey(adminPromoRedeemByKey), '2099-01-31');
    await tester.pump();
    await tester.ensureVisible(find.byKey(adminPromoCreateKey));
    await tester.tap(find.byKey(adminPromoCreateKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(adminReasonFieldKey), 'Tet campaign');
    await tester.pump();
    await tester.tap(find.byKey(adminReasonConfirmKey));
    await tester.pumpAndSettle();
    expect(find.byKey(adminPromoCodesPanelKey), findsOneWidget);
    await takeScreenshot(binding, tester, 'admin_promo_codes');

    Future<void> openPlan() => pumpShell(
      tester,
      location: AppRoutes.plan,
      households: FakeHouseholdRepository.owner(household),
      overrides: overrides,
    );
    Future<void> redeem(String code) async {
      await tester.ensureVisible(find.byKey(planRedeemRowKey));
      await tester.tap(find.byKey(planRedeemRowKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(redeemCodeFieldKey), code);
      await tester.pump();
      await tester.tap(find.byKey(redeemCodeButtonKey));
      await tester.pumpAndSettle();
    }

    await openPlan();
    await redeem(server.codes.first);
    expect(find.byKey(redeemCodeSuccessKey), findsOneWidget);
    expect(find.textContaining('Đã nhận Premium 3 tháng'), findsOneWidget);
    await takeScreenshot(binding, tester, 'redeem_code_success');

    await tester.tap(find.byKey(redeemCodeDoneKey));
    await tester.pumpAndSettle();
    await pumpShell(
      tester,
      location: '/household/household-settings',
      households: FakeHouseholdRepository.owner(household),
      overrides: overrides,
    );
    expect(find.byKey(householdPlanRowKey), findsOneWidget);
    expect(find.textContaining('Premium'), findsWidgets);
    expect(find.textContaining('Mã ưu đãi'), findsWidgets);
    await takeScreenshot(binding, tester, 'household_plan_promo');

    await openPlan();
    await redeem(server.codes.last);
    expect(find.byKey(redeemCodeErrorKey), findsOneWidget);
    expect(find.text('Bạn đã dùng một mã của đợt này'), findsOneWidget);
    await takeScreenshot(binding, tester, 'redeem_code_already_redeemed');
  });
}
