import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/shell/app_shell.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_connectivity_service.dart';

/// The whole app (the announcer sits in its builder), signed in, on Home.
Future<void> _pumpApp(
  WidgetTester tester,
  FakeConnectivityService connectivity, {
  Locale locale = fallbackLocale,
}) async {
  await pumpAuthApp(
    tester,
    auth: FakeAuthService.signedIn(),
    connectivity: connectivity,
    locale: locale,
  );
  expect(find.byType(AppShell), findsOneWidget);
}

List<String> _messages(WidgetTester tester) => [
  for (final announcement in tester.takeAnnouncements()) announcement.message,
];

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('online at start: nothing is announced', (tester) async {
    await _pumpApp(tester, FakeConnectivityService());

    expect(_messages(tester), isEmpty);
  });

  testWidgets('offline at start: announced once', (tester) async {
    await _pumpApp(tester, FakeConnectivityService.offline());

    expect(_messages(tester), [vi.offlineBanner]);
    await tester.pumpAndSettle();
    expect(_messages(tester), isEmpty);
  });

  testWidgets('each change is announced once, a repeated value never', (
    tester,
  ) async {
    final connectivity = FakeConnectivityService();
    await _pumpApp(tester, connectivity);
    expect(_messages(tester), isEmpty);

    connectivity.online = false;
    await tester.pumpAndSettle();
    expect(_messages(tester), [vi.offlineBanner]);

    connectivity.online = false;
    await tester.pumpAndSettle();
    expect(_messages(tester), isEmpty);

    connectivity.online = true;
    await tester.pumpAndSettle();
    expect(_messages(tester), [vi.onlineAgainAnnouncement]);

    connectivity.online = true;
    await tester.pumpAndSettle();
    expect(_messages(tester), isEmpty);

    connectivity.online = false;
    await tester.pumpAndSettle();
    expect(_messages(tester), [vi.offlineBanner]);
  });

  testWidgets('in the language of the app, left to right', (tester) async {
    final connectivity = FakeConnectivityService();
    await _pumpApp(tester, connectivity, locale: const Locale('en'));

    connectivity.online = false;
    await tester.pumpAndSettle();
    connectivity.online = true;
    await tester.pumpAndSettle();

    final announcements = tester.takeAnnouncements();
    expect(
      [for (final announcement in announcements) announcement.message],
      [en.offlineBanner, en.onlineAgainAnnouncement],
    );
    expect(
      announcements.map((announcement) => announcement.textDirection),
      everyElement(TextDirection.ltr),
    );
  });

  test('the strings', () {
    expect(vi.offlineBanner, 'Offline · sẽ đồng bộ khi có mạng');
    expect(vi.onlineAgainAnnouncement, 'Đã có mạng');
    expect(en.offlineBanner, "Offline · will sync when you're back online");
    expect(en.onlineAgainAnnouncement, 'Back online');
    expect(vi.homePendingSyncCount(2), '2 Giao dịch chờ đồng bộ');
    expect(en.homePendingSyncCount(1), '1 transaction waiting to sync');
    expect(en.homePendingSyncCount(2), '2 transactions waiting to sync');
  });
}
