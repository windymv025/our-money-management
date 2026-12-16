import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_user.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/presentation/admin/admin_reason_dialog.dart';
import 'package:our_money/presentation/admin/admin_user_page.dart';
import 'package:our_money/presentation/admin/admin_users_page.dart';

import '../test/support/admin_user_fixtures.dart';
import '../test/support/fake_admin_api.dart';
import '../test/support/shell_harness.dart';
import 'support/screenshots.dart';

/// An [FakeAdminApi] that keeps one user's sources, so a gift made through
/// `grantPlan` shows after the page reloads and `revokeEntitlement` turns it
/// into a revoked source, like the Commands do.
class _StatefulAdminApi extends FakeAdminApi {
  new() : super(searchResult: Ok(sampleAdminHits()));

  final List<AdminUserSource> _sources = [];

  @override
  Future<Result<AdminUserDetail, AdminFailure>> getUser({
    required String uid,
  }) async {
    userCalls.add(uid);
    return Ok(sampleAdminUser(sources: List.of(_sources)));
  }

  @override
  Future<Result<void, AdminFailure>> grantPlan({
    required String uid,
    required AdminGrantDuration duration,
    required String reason,
  }) {
    _sources.add(
      AdminUserSource(
        id: 'gift-${_sources.length}',
        kind: AdminSourceKind.grant,
        tier: AdminPlanTier.premium,
        state: AdminSourceState.active,
        startsAt: DateTime.utc(2026, 12, 16),
        expiresAt: DateTime.utc(2027, 3, 16),
        reason: reason,
      ),
    );
    return super.grantPlan(uid: uid, duration: duration, reason: reason);
  }

  @override
  Future<Result<void, AdminFailure>> revokeEntitlement({
    required String entitlementId,
    required String reason,
  }) {
    final index = _sources.indexWhere((source) => source.id == entitlementId);
    final source = _sources[index];
    _sources[index] = AdminUserSource(
      id: source.id,
      kind: source.kind,
      tier: source.tier,
      state: AdminSourceState.revoked,
      startsAt: source.startsAt,
      revokedAt: DateTime.utc(2026, 12, 16),
      reason: reason,
    );
    return super.revokeEntitlement(
      entitlementId: entitlementId,
      reason: reason,
    );
  }
}

/// Story 18.5 (web; the `AdminApi` is a stateful stand-in, so no Emulator is
/// needed here: the Commands are tested on the Auth and Firestore Emulators
/// in `functions/test/admin_users.test.ts`): an admin searches for a user,
/// opens S58, gives Premium for 3 months with a reason, sees the new source,
/// revokes it and sees "Đã thu hồi". Checked with `flutter analyze` in the
/// batch; the epic QA step runs it.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('search, give Premium, revoke', (tester) async {
    final api = _StatefulAdminApi();
    await pumpShell(
      tester,
      location: AppRoutes.adminUsers,
      size: expandedSize,
      overrides: [
        adminApiProvider.overrideWithValue(api),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
      ],
    );

    await tester.enterText(find.byKey(adminUsersSearchFieldKey), 'lan');
    await tester.tap(find.byKey(adminUsersSearchButtonKey));
    await tester.pumpAndSettle();
    expect(find.byKey(adminUserRowKey('user-1')), findsOneWidget);

    await tester.tap(find.byKey(adminUserRowKey('user-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(adminUserPageKey), findsOneWidget);
    await takeScreenshot(binding, tester, 'admin_user_detail');

    await tester.tap(find.byKey(adminActionKey('grant')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(adminGrantDurationKey(AdminGrantDuration.month3)),
    );
    await tester.enterText(find.byKey(adminReasonFieldKey), 'Family gift');
    await tester.pump();
    await tester.tap(find.byKey(adminReasonConfirmKey));
    await tester.pumpAndSettle();

    expect(find.byKey(adminSourceRowKey('gift-0')), findsOneWidget);
    await takeScreenshot(binding, tester, 'admin_user_granted');

    await tester.ensureVisible(find.byKey(adminSourceRevokeKey('gift-0')));
    await tester.tap(find.byKey(adminSourceRevokeKey('gift-0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(adminReasonFieldKey), 'Abuse');
    await tester.pump();
    await tester.tap(find.byKey(adminReasonConfirmKey));
    await tester.pumpAndSettle();

    expect(find.byKey(adminSourceRevokeKey('gift-0')), findsNothing);
    expect(find.textContaining('Đã thu hồi'), findsOneWidget);
    await takeScreenshot(binding, tester, 'admin_user_revoked');
  });
}
