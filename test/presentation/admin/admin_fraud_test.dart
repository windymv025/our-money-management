import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_fraud.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_fraud_page.dart';
import 'package:our_money/presentation/admin/admin_reason_dialog.dart';
import 'package:our_money/presentation/admin/admin_user_page.dart';

import '../../support/admin_user_fixtures.dart';
import '../../support/fake_admin_api.dart';
import '../../support/shell_harness.dart';

List<AdminFraudFlag> _flags() => [
  AdminFraudFlag(
    id: 'f1',
    kind: 'shared_device',
    uid: 'user-1',
    email: 'lan@example.com',
    createdAt: DateTime.utc(2026, 12, 16, 3),
    counts: const {'account_count': 3},
  ),
  AdminFraudFlag(
    id: 'f2',
    kind: 'redeem_burst',
    uid: 'user-2',
    email: 'minh@example.com',
    createdAt: DateTime.utc(2026, 12, 15, 3),
    counts: const {'count': 5},
  ),
  AdminFraudFlag(
    id: 'f3',
    kind: 'refund_after_use',
    uid: 'user-3',
    email: '',
    createdAt: DateTime.utc(2026, 12, 14, 3),
    counts: const {'active_days': 9},
  ),
  const AdminFraudFlag(
    id: 'f4',
    kind: 'app_check_failures',
    uid: 'user-4',
    email: 'huy@example.com',
    counts: {'count': 3},
  ),
  const AdminFraudFlag(
    id: 'f5',
    kind: 'plan_mismatch',
    uid: 'user-5',
    email: 'an@example.com',
  ),
];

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
  }) async {
    final fake = api ?? FakeAdminApi(fraudFlags: Ok(_flags()));
    await pumpShell(
      tester,
      location: '/admin/fraud',
      size: size,
      textScale: textScale,
      brightness: brightness,
      overrides: [
        adminApiProvider.overrideWithValue(fake),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
      ],
    );
    return fake;
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> confirmNote(WidgetTester tester, String note) async {
    await tester.enterText(find.byKey(adminReasonFieldKey), note);
    await tester.pump();
    await tester.tap(find.byKey(adminReasonConfirmKey));
    await tester.pumpAndSettle();
  }

  testWidgets('lists the open flags in plain sentences', (tester) async {
    final api = await pump(tester);

    expect(find.byKey(adminFraudPageKey), findsOneWidget);
    expect(api.fraudListCalls, 1);
    expect(
      find.text('3 tài khoản đổi mã từ cùng một thiết bị'),
      findsOneWidget,
    );
    expect(find.text('5 lần đổi mã trong 10 phút'), findsOneWidget);
    expect(find.text('Hoàn tiền sau 9 ngày dùng Premium'), findsOneWidget);
    expect(
      find.text('3 lần App Check thất bại khi đổi mã trong 24 giờ'),
      findsOneWidget,
    );
    expect(find.text(vi.adminFraudPlanMismatch), findsOneWidget);
    expect(find.textContaining('lan@example.com'), findsOneWidget);
    // A user without an email shows the uid.
    expect(find.textContaining('user-3'), findsOneWidget);
  });

  testWidgets('shows the empty state without open flags', (tester) async {
    await pump(tester, api: FakeAdminApi());

    expect(find.byKey(adminFraudPageKey), findsOneWidget);
    expect(find.byKey(adminFraudEmptyKey), findsOneWidget);
    expect(find.text('Không có dấu hiệu nào đang mở'), findsOneWidget);
  });

  testWidgets('shows a failure with a retry', (tester) async {
    final api = await pump(
      tester,
      api: FakeAdminApi(fraudFlags: const Err(AdminFailure.unknown)),
    );
    expect(find.byKey(adminFraudFailedKey), findsOneWidget);

    api.fraudFlags = Ok(_flags());
    await tester.tap(find.text(vi.authTryAgain));
    await tester.pumpAndSettle();

    expect(find.byKey(adminFraudRowKey('f1')), findsOneWidget);
    expect(api.fraudListCalls, 2);
  });

  testWidgets('a tap on a flag opens the user', (tester) async {
    final api = await pump(tester);
    api.userResult = Ok(sampleAdminUser());

    await tester.tap(find.byKey(adminFraudRowKey('f1')));
    await tester.pumpAndSettle();

    expect(find.byKey(adminUserPageKey), findsOneWidget);
    expect(api.userCalls, ['user-1']);
  });

  testWidgets('"Đã xử lý" needs a note, then sends it and reloads', (
    tester,
  ) async {
    final api = await pump(tester);

    await tapKey(tester, adminFraudResolveKey('f1'));
    final confirm = tester.widget<FilledButton>(
      find.byKey(adminReasonConfirmKey),
    );
    expect(confirm.onPressed, isNull);

    api.fraudFlags = Ok(_flags().sublist(1));
    await confirmNote(tester, 'Revoked the promo');

    final call = api.actionCalls.single;
    expect(call.name, 'resolveFraudFlag');
    expect(call.args['id'], 'f1');
    expect(call.args['status'], AdminFlagResolution.resolved);
    expect(call.args['note'], 'Revoked the promo');
    expect(find.byKey(adminFraudRowKey('f1')), findsNothing);
    expect(find.byKey(adminFraudRowKey('f2')), findsOneWidget);
    expect(find.text(vi.adminFraudDone), findsOneWidget);
  });

  testWidgets('"Bỏ qua" sends the dismissed status', (tester) async {
    final api = await pump(tester);

    await tapKey(tester, adminFraudDismissKey('f2'));
    await confirmNote(tester, 'Family phone');

    final call = api.actionCalls.single;
    expect(call.args['id'], 'f2');
    expect(call.args['status'], AdminFlagResolution.dismissed);
  });

  testWidgets('cancelling the dialog sends nothing', (tester) async {
    final api = await pump(tester);

    await tapKey(tester, adminFraudResolveKey('f1'));
    await tapKey(tester, adminReasonCancelKey);

    expect(api.actionCalls, isEmpty);
    expect(find.byKey(adminFraudRowKey('f1')), findsOneWidget);
  });

  testWidgets('a failed resolve says so and keeps the flag', (tester) async {
    final api = await pump(
      tester,
      api: FakeAdminApi(
        fraudFlags: Ok(_flags()),
        actionAnswers: const [Err(AdminFailure.failedPrecondition)],
      ),
    );

    await tapKey(tester, adminFraudResolveKey('f1'));
    await confirmNote(tester, 'Done');

    expect(find.text(vi.adminFailPrecondition), findsOneWidget);
    expect(api.fraudListCalls, 1);
    expect(find.byKey(adminFraudRowKey('f1')), findsOneWidget);
  });

  testWidgets('works at 200% text', (tester) async {
    await pump(tester, textScale: 2);

    expect(tester.takeException(), isNull);
  });

  for (final (name, brightness) in [
    ('', Brightness.light),
    ('_dark', Brightness.dark),
  ]) {
    testWidgets('S60 expanded golden$name', (tester) async {
      await pump(tester, size: expandedSize, brightness: brightness);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/admin_fraud_expanded$name.png',
        ),
      );
    });
  }
}
