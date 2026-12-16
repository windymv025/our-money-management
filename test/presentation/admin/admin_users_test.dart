import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_users_page.dart';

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
  }) async {
    final fake =
        api ??
        FakeAdminApi(
          searchResult: Ok(sampleAdminHits()),
          userResult: Ok(sampleAdminUser()),
        );
    await pumpShell(
      tester,
      location: '/admin/users',
      size: size,
      textScale: textScale,
      overrides: [
        adminApiProvider.overrideWithValue(fake),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
      ],
    );
    return fake;
  }

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(adminUsersSearchFieldKey), text);
    await tester.tap(find.byKey(adminUsersSearchButtonKey));
    await tester.pumpAndSettle();
  }

  testWidgets('starts with the intro and no call', (tester) async {
    final api = await pump(tester);

    expect(find.byKey(adminUsersPageKey), findsOneWidget);
    expect(find.text(vi.adminUsersIntro), findsOneWidget);
    expect(api.searchCalls, isEmpty);
  });

  testWidgets('a query under 3 characters asks for more and calls nothing', (
    tester,
  ) async {
    final api = await pump(tester);

    await search(tester, 'la');

    expect(find.byKey(adminUsersTooShortKey), findsOneWidget);
    expect(api.searchCalls, isEmpty);
  });

  testWidgets('searches the trimmed query and lists the users', (tester) async {
    final api = await pump(tester);

    await search(tester, '  lan ');

    expect(api.searchCalls, ['lan']);
    expect(find.byKey(adminUsersTooShortKey), findsNothing);
    expect(find.byKey(adminUserRowKey('user-1')), findsOneWidget);
    expect(find.byKey(adminUserRowKey('user-2')), findsOneWidget);
    expect(find.text('lan@example.com'), findsOneWidget);
    // The second line holds the Plan and, for a user never seen, "never".
    expect(find.textContaining(vi.planTierPremium), findsOneWidget);
    expect(find.textContaining(vi.adminUserNeverActive), findsOneWidget);
  });

  testWidgets('the keyboard search action searches too', (tester) async {
    final api = await pump(tester);

    await tester.enterText(find.byKey(adminUsersSearchFieldKey), 'lan');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(api.searchCalls, ['lan']);
  });

  testWidgets('a row opens the user page', (tester) async {
    final api = await pump(tester);
    await search(tester, 'lan');

    await tester.tap(find.byKey(adminUserRowKey('user-1')));
    await tester.pumpAndSettle();

    expect(api.userCalls, ['user-1']);
    expect(find.byKey(const ValueKey('admin-page-user')), findsOneWidget);
  });

  testWidgets('no result shows the empty state', (tester) async {
    await pump(tester, api: FakeAdminApi());

    await search(tester, 'zzz');

    expect(find.byKey(adminUsersEmptyKey), findsOneWidget);
    expect(find.text(vi.adminUsersNoResults), findsOneWidget);
  });

  testWidgets('a failed search shows the failure and retries', (tester) async {
    final api = FakeAdminApi(searchResult: const Err(AdminFailure.unknown));
    await pump(tester, api: api);

    await search(tester, 'lan');
    expect(find.byKey(adminUsersFailedKey), findsOneWidget);

    api.searchResult = Ok(sampleAdminHits());
    await tester.tap(find.text(vi.authTryAgain));
    await tester.pumpAndSettle();

    expect(find.byKey(adminUserRowKey('user-1')), findsOneWidget);
    expect(api.searchCalls, ['lan', 'lan']);
  });

  testWidgets('200% text does not overflow, compact and expanded', (
    tester,
  ) async {
    await pump(tester, textScale: 2);
    await search(tester, 'lan');
    expect(tester.takeException(), isNull);

    await pump(tester, size: expandedSize, textScale: 2);
    await search(tester, 'lan');
    expect(tester.takeException(), isNull);
  });
}
