import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_fraud.dart';
import 'package:our_money/domain/admin/admin_user.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/presentation/admin/admin_fraud_page.dart';
import 'package:our_money/presentation/admin/admin_reason_dialog.dart';
import 'package:our_money/presentation/admin/admin_shell.dart';
import 'package:our_money/presentation/admin/admin_user_page.dart';

import '../test/support/admin_user_fixtures.dart';
import '../test/support/fake_admin_api.dart';
import '../test/support/shell_harness.dart';
import 'support/screenshots.dart';

/// A stand-in for the server of Story 18.7: one `shared_device` flag raised
/// by three accounts redeeming from one device, a user with an active `promo`
/// source, and the same rules as the Commands: revoking turns the source into
/// a revoked one, resolving takes the flag off the open list. The rules and
/// Commands run on the Emulator in `functions/test/fraud_commands.test.ts`;
/// this test runs the screens.
class _FraudServer extends FakeAdminApi {
  new() : super();

  final List<AdminFraudFlag> _open = [
    AdminFraudFlag(
      id: 'flag-1',
      kind: 'shared_device',
      uid: 'user-1',
      email: 'lan@example.com',
      createdAt: DateTime.utc(2026, 12, 16, 3),
      counts: const {'account_count': 3},
    ),
  ];
  AdminUserSource _promo = AdminUserSource(
    id: 'promo-1',
    kind: AdminSourceKind.promo,
    tier: AdminPlanTier.premium,
    state: AdminSourceState.active,
    startsAt: DateTime.utc(2026, 12, 16),
    expiresAt: DateTime.utc(2027, 3, 16),
  );

  @override
  Future<Result<List<AdminFraudFlag>, AdminFailure>> listFraudFlags() async {
    fraudListCalls++;
    return Ok(List.of(_open));
  }

  @override
  Future<Result<AdminUserDetail, AdminFailure>> getUser({
    required String uid,
  }) async {
    userCalls.add(uid);
    return Ok(sampleAdminUser(sources: [_promo]));
  }

  @override
  Future<Result<void, AdminFailure>> revokeEntitlement({
    required String entitlementId,
    required String reason,
  }) {
    _promo = AdminUserSource(
      id: _promo.id,
      kind: _promo.kind,
      tier: _promo.tier,
      state: AdminSourceState.revoked,
      startsAt: _promo.startsAt,
      revokedAt: DateTime.utc(2026, 12, 16),
      reason: reason,
    );
    return super.revokeEntitlement(
      entitlementId: entitlementId,
      reason: reason,
    );
  }

  @override
  Future<Result<void, AdminFailure>> resolveFraudFlag({
    required String id,
    required AdminFlagResolution status,
    required String note,
  }) {
    _open.removeWhere((flag) => flag.id == id);
    return super.resolveFraudFlag(id: id, status: status, note: note);
  }
}

/// Story 18.7 (web; the `AdminApi` is a stateful stand-in, so no Emulator is
/// needed here): three accounts redeemed codes from one device, so S60 lists a
/// `shared_device` flag; the admin opens the user (S58), revokes the `promo`
/// source, goes back to S60, marks the flag "Đã xử lý" with a note, and the
/// flag leaves the list. Checked with `flutter analyze` in the batch; the
/// epic QA step runs it.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('flag, open the user, revoke, mark handled', (tester) async {
    final api = _FraudServer();
    await pumpShell(
      tester,
      location: AppRoutes.adminFraud,
      size: expandedSize,
      overrides: [
        adminApiProvider.overrideWithValue(api),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
      ],
    );

    expect(find.byKey(adminFraudRowKey('flag-1')), findsOneWidget);
    expect(
      find.text('3 tài khoản đổi mã từ cùng một thiết bị'),
      findsOneWidget,
    );
    await takeScreenshot(binding, tester, 'admin_fraud_flag');

    await tester.tap(find.byKey(adminFraudRowKey('flag-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(adminUserPageKey), findsOneWidget);

    await tester.ensureVisible(find.byKey(adminSourceRevokeKey('promo-1')));
    await tester.tap(find.byKey(adminSourceRevokeKey('promo-1')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(adminReasonFieldKey), 'Shared codes');
    await tester.pump();
    await tester.tap(find.byKey(adminReasonConfirmKey));
    await tester.pumpAndSettle();
    expect(find.byKey(adminSourceRevokeKey('promo-1')), findsNothing);
    await takeScreenshot(binding, tester, 'admin_fraud_promo_revoked');

    await tester.tap(find.byKey(adminNavKey(AdminSection.fraud)));
    await tester.pumpAndSettle();
    expect(find.byKey(adminFraudRowKey('flag-1')), findsOneWidget);

    await tester.tap(find.byKey(adminFraudResolveKey('flag-1')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(adminReasonFieldKey), 'Revoked promo');
    await tester.pump();
    await tester.tap(find.byKey(adminReasonConfirmKey));
    await tester.pumpAndSettle();

    expect(find.byKey(adminFraudRowKey('flag-1')), findsNothing);
    expect(find.byKey(adminFraudEmptyKey), findsOneWidget);
    await takeScreenshot(binding, tester, 'admin_fraud_resolved');
  });
}
