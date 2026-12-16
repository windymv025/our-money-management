import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_user.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_reason_dialog.dart';
import 'package:our_money/presentation/admin/admin_user_page.dart';

import '../../support/admin_user_fixtures.dart';
import '../../support/fake_admin_api.dart';
import '../../support/shell_harness.dart';

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<FakeAdminApi> pump(
    WidgetTester tester, {
    FakeAdminApi? api,
    Size size = compactSize,
    double textScale = 1,
    Brightness brightness = Brightness.light,
    List<Uri>? opened,
  }) async {
    final fake = api ?? FakeAdminApi(userResult: Ok(sampleAdminUser()));
    await pumpShell(
      tester,
      location: '/admin/users/user-1',
      size: size,
      textScale: textScale,
      brightness: brightness,
      overrides: [
        adminApiProvider.overrideWithValue(fake),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
        if (opened != null)
          linkOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
      ],
    );
    return fake;
  }

  Future<void> fillAndConfirm(WidgetTester tester, String reason) async {
    await tester.enterText(find.byKey(adminReasonFieldKey), reason);
    await tester.pump();
    await tester.tap(find.byKey(adminReasonConfirmKey));
    await tester.pumpAndSettle();
  }

  Future<void> openAction(WidgetTester tester, String id) async {
    final row = find.byKey(adminActionKey(id));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  group('what it shows', () {
    testWidgets('account, households by short ID, flags and the log', (
      tester,
    ) async {
      await pump(tester);

      expect(find.byKey(adminUserPageKey), findsOneWidget);
      expect(find.text('lan@example.com'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('android, web'), findsOneWidget);
      expect(find.text(vi.adminUserStatusActive), findsOneWidget);
      expect(find.text(vi.adminUserRedeemAllowed), findsOneWidget);
      expect(find.text(vi.adminUserHouseholdLabel('01a27dc8')), findsOneWidget);
      expect(
        find.text(vi.adminUserHouseholdValue(vi.roleOwner, 3)),
        findsOneWidget,
      );
      expect(find.text(vi.adminFlagSharedDevice), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(adminUserGroupKey('audit')),
          matching: find.text(vi.adminAuditGrant),
        ),
        findsOneWidget,
      );
      expect(
        find.text(vi.adminAuditFailedSuffix(vi.adminAuditRevoke)),
        findsOneWidget,
      );
    });

    testWidgets('a locked, blocked user shows the opposite actions', (
      tester,
    ) async {
      await pump(
        tester,
        api: FakeAdminApi(
          userResult: Ok(sampleAdminUser(disabled: true, redeemBlocked: true)),
        ),
      );

      expect(find.text(vi.adminUserStatusLocked), findsOneWidget);
      expect(find.text(vi.adminUserRedeemBlocked), findsOneWidget);
      expect(find.text(vi.adminActionUnlock), findsOneWidget);
      expect(find.text(vi.adminActionUnblock), findsOneWidget);
      expect(find.text(vi.adminActionLock), findsNothing);
    });

    testWidgets('a user without sources, flags or log says so', (tester) async {
      final user = sampleAdminUser(sources: const []);
      await pump(
        tester,
        api: FakeAdminApi(
          userResult: Ok(
            AdminUserDetail(uid: user.uid, email: user.email, plan: user.plan),
          ),
        ),
      );

      expect(find.text(vi.adminUserNoSources), findsOneWidget);
      expect(find.text(vi.adminUserNoFlags), findsOneWidget);
      expect(find.text(vi.adminUserNoAudit), findsOneWidget);
      expect(find.text(vi.adminUserNoHouseholds), findsOneWidget);
    });

    testWidgets('an unknown user shows "not found"', (tester) async {
      await pump(tester, api: FakeAdminApi());

      expect(find.byKey(adminUserNotFoundKey), findsOneWidget);
    });

    testWidgets('a failed load shows the failure and retries', (tester) async {
      final api = FakeAdminApi(userResult: const Err(AdminFailure.unknown));
      await pump(tester, api: api);
      expect(find.byKey(adminUserFailedKey), findsOneWidget);

      api.userResult = Ok(sampleAdminUser());
      await tester.tap(find.text(vi.authTryAgain));
      await tester.pumpAndSettle();

      expect(find.text('lan@example.com'), findsOneWidget);
    });

    testWidgets('"back" goes to the user list', (tester) async {
      await pump(tester);

      await tester.tap(find.byKey(adminUserBackKey));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('admin-page-users')), findsOneWidget);
    });
  });

  group('sources', () {
    testWidgets('only an active gift or promo source has "Thu hồi"', (
      tester,
    ) async {
      await pump(tester);

      expect(find.byKey(adminSourceRevokeKey('grant-active')), findsOneWidget);
      expect(find.byKey(adminSourceRevokeKey('promo-expired')), findsNothing);
      expect(find.byKey(adminSourceRevokeKey('grant-revoked')), findsNothing);
      expect(find.byKey(adminSourceRevokeKey('store-active')), findsNothing);
      expect(find.textContaining(vi.adminSourceStateRevoked), findsOneWidget);
      expect(find.textContaining(vi.adminSourceStateExpired), findsOneWidget);
    });

    testWidgets('a store source has links, no revoke, and the hint', (
      tester,
    ) async {
      final opened = <Uri>[];
      await pump(tester, opened: opened);

      expect(find.textContaining(vi.adminStoreSourceHint), findsOneWidget);
      final play = find.byKey(adminOpenPlayConsoleKey);
      await tester.ensureVisible(play);
      await tester.tap(play);
      final revenueCat = find.byKey(adminOpenRevenueCatKey);
      await tester.ensureVisible(revenueCat);
      await tester.tap(revenueCat);

      expect(opened, [
        playConsoleLinkOf(Flavor.dev, define: ''),
        revenueCatLinkOf(Flavor.dev, define: ''),
      ]);
    });

    testWidgets('"Thu hồi" needs a reason, then revokes and reloads', (
      tester,
    ) async {
      final api = await pump(tester);
      final revoke = find.byKey(adminSourceRevokeKey('grant-active'));
      await tester.ensureVisible(revoke);
      await tester.tap(revoke);
      await tester.pumpAndSettle();

      expect(find.text(vi.adminDialogRevokeBody), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(adminReasonConfirmKey))
            .onPressed,
        isNull,
      );
      await fillAndConfirm(tester, 'Abuse');

      expect(api.actionCalls.single.name, 'revokeEntitlement');
      expect(api.actionCalls.single.args, {
        'entitlementId': 'grant-active',
        'reason': 'Abuse',
      });
      expect(api.userCalls, ['user-1', 'user-1']);
      expect(find.text(vi.adminActionDone), findsOneWidget);
    });
  });

  group('actions', () {
    testWidgets('a reason of only spaces or over 200 characters is refused', (
      tester,
    ) async {
      await pump(tester);
      await openAction(tester, 'lock');

      await tester.enterText(find.byKey(adminReasonFieldKey), '   ');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(adminReasonConfirmKey))
            .onPressed,
        isNull,
      );

      await tester.enterText(find.byKey(adminReasonFieldKey), 'x' * 201);
      await tester.pump();
      // The field stops at 200, so the text is usable.
      expect(
        tester.widget<TextField>(find.byKey(adminReasonFieldKey)).maxLength,
        adminReasonMaxLength,
      );
      expect(isUsableAdminReason('x' * 201), isFalse);
      expect(isUsableAdminReason('x' * 200), isTrue);
    });

    testWidgets('cancelling the dialog calls nothing', (tester) async {
      final api = await pump(tester);
      await openAction(tester, 'lock');

      await tester.tap(find.byKey(adminReasonCancelKey));
      await tester.pumpAndSettle();

      expect(api.actionCalls, isEmpty);
    });

    testWidgets('"Tặng Premium" sends the duration and the reason', (
      tester,
    ) async {
      final api = await pump(tester);
      await openAction(tester, 'grant');

      await tester.tap(
        find.byKey(adminGrantDurationKey(AdminGrantDuration.month3)),
      );
      await tester.pump();
      await fillAndConfirm(tester, '  Family gift ');

      final call = api.actionCalls.single;
      expect(call.name, 'grantPlan');
      expect(call.args, {
        'uid': 'user-1',
        'duration': AdminGrantDuration.month3,
        'reason': 'Family gift',
      });
      expect(find.text(vi.adminActionDone), findsOneWidget);
    });

    testWidgets('the default duration is one month, lifetime can be chosen', (
      tester,
    ) async {
      final api = await pump(tester);
      await openAction(tester, 'grant');
      await fillAndConfirm(tester, 'a');
      expect(api.actionCalls.last.args['duration'], AdminGrantDuration.month1);

      await openAction(tester, 'grant');
      await tester.tap(
        find.byKey(adminGrantDurationKey(AdminGrantDuration.lifetime)),
      );
      await tester.pump();
      await fillAndConfirm(tester, 'b');
      expect(
        api.actionCalls.last.args['duration'],
        AdminGrantDuration.lifetime,
      );
    });

    testWidgets('lock sends disabled true; unlock sends false', (tester) async {
      final api = await pump(tester);
      await openAction(tester, 'lock');
      // The page reloads after the action and then shows the locked user.
      api.userResult = Ok(sampleAdminUser(disabled: true));
      await fillAndConfirm(tester, 'Abuse');
      expect(api.actionCalls.single.name, 'setUserDisabled');
      expect(api.actionCalls.single.args['disabled'], isTrue);

      await openAction(tester, 'lock');
      await fillAndConfirm(tester, 'Sorry');
      expect(api.actionCalls.last.args['disabled'], isFalse);
    });

    testWidgets('block sends blocked true; unblock sends false', (
      tester,
    ) async {
      final api = await pump(tester);
      await openAction(tester, 'block');
      api.userResult = Ok(sampleAdminUser(redeemBlocked: true));
      await fillAndConfirm(tester, 'Farming');
      expect(api.actionCalls.single.name, 'setRedeemBlocked');
      expect(api.actionCalls.single.args['blocked'], isTrue);

      await openAction(tester, 'block');
      await fillAndConfirm(tester, 'Cleared');
      expect(api.actionCalls.last.args['blocked'], isFalse);
    });

    testWidgets('a refused action shows the message and does not reload', (
      tester,
    ) async {
      final api = FakeAdminApi(
        userResult: Ok(sampleAdminUser()),
        actionAnswers: [const Err(AdminFailure.failedPrecondition)],
      );
      await pump(tester, api: api);
      await openAction(tester, 'lock');
      await fillAndConfirm(tester, 'Abuse');

      expect(find.text(vi.adminFailPrecondition), findsOneWidget);
      expect(api.userCalls, ['user-1']);
    });

    testWidgets('an old sign-in asks to sign in again, then retries once', (
      tester,
    ) async {
      final api = FakeAdminApi(
        userResult: Ok(sampleAdminUser()),
        actionAnswers: [const Err(AdminFailure.reauth), const Ok(null)],
      );
      await pump(tester, api: api);
      await openAction(tester, 'lock');
      await fillAndConfirm(tester, 'Abuse');

      expect(find.text(vi.adminReauthTitle), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('admin-reauth-confirm')));
      await tester.pumpAndSettle();

      expect(api.actionCalls.map((call) => call.name), [
        'setUserDisabled',
        'setUserDisabled',
      ]);
      expect(find.text(vi.adminActionDone), findsOneWidget);
      expect(api.userCalls, ['user-1', 'user-1']);
    });

    testWidgets('closing the sign-in dialog does nothing more', (tester) async {
      final api = FakeAdminApi(
        userResult: Ok(sampleAdminUser()),
        actionAnswers: [const Err(AdminFailure.reauth), const Ok(null)],
      );
      await pump(tester, api: api);
      await openAction(tester, 'lock');
      await fillAndConfirm(tester, 'Abuse');

      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();

      expect(api.actionCalls, hasLength(1));
      expect(find.text(vi.adminFailReauth), findsOneWidget);
    });
  });

  group('layout', () {
    testWidgets('200% text does not overflow, compact and expanded', (
      tester,
    ) async {
      await pump(tester, textScale: 2);
      expect(tester.takeException(), isNull);
      await pump(tester, size: expandedSize, textScale: 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the reason dialog does not overflow at 200%', (tester) async {
      await pump(tester, textScale: 2);
      await openAction(tester, 'grant');
      expect(tester.takeException(), isNull);
    });

    for (final (name, brightness) in [
      ('', Brightness.light),
      ('_dark', Brightness.dark),
    ]) {
      testWidgets('admin user expanded golden$name', (tester) async {
        await pump(tester, size: expandedSize, brightness: brightness);

        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            'goldens/${Platform.operatingSystem}/admin_user_expanded$name.png',
          ),
        );
      });
    }
  });
}
