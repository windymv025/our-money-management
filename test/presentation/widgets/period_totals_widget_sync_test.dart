import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_app_lock.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_quick_record_surface.dart';
import '../../support/fake_user_settings_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedAccount(server, account('wallet', name: 'Ví', type: AccountType.cash));
  seedAccount(server, account('bank', name: 'Bank'));
  seedCategory(server, category('food', name: 'Chợ'));
  // Test clock: 24/11/2026, the Period is 01/11 to 30/11.
  seedTransaction(
    server,
    income('i1', amount: vnd(5000000), account: owned('wallet')),
  );
  seedTransaction(
    server,
    expense('e1', amount: vnd(1200000), account: owned('wallet')),
  );
  // Not counted: an internal transfer, another Period, a deleted one.
  seedTransaction(
    server,
    transfer(
      't1',
      amount: vnd(700000),
      from: owned('wallet'),
      to: owned('bank'),
    ),
  );
  seedTransaction(
    server,
    expense(
      'old',
      amount: vnd(900000),
      account: owned('wallet'),
      occurredOn: CalendarDay(2026, 10, 31),
    ),
  );
  seedTransaction(
    server,
    expense(
      'gone',
      amount: vnd(800000),
      account: owned('wallet'),
      deletedAt: seededAt,
    ),
  );
  return server;
}

void main() {
  late FakeQuickRecordSurface surface;

  setUp(() => surface = FakeQuickRecordSurface());

  Future<void> pump(
    WidgetTester tester, {
    HouseholdRole role = HouseholdRole.owner,
    Locale locale = fallbackLocale,
    FakeAuthService? auth,
    FakeHouseholdRepository? households,
    FakeUserSettingsRepository? settings,
    bool lock = false,
  }) => pumpAuthApp(
    tester,
    auth: auth ?? FakeAuthService.signedIn(),
    households:
        households ?? FakeHouseholdRepository.owner(testHousehold(role: role)),
    ledger: MemoryLedgerBackend(_seeded()),
    quickRecord: surface,
    settings: settings,
    locale: locale,
    appLock: lock ? lockedConfig() : null,
  );

  group('the store of the Period totals widget', () {
    testWidgets('holds income, expense and what remains of the Period', (
      tester,
    ) async {
      await pump(tester);
      final data = surface.storedTotals!;
      expect(data.period, 'Kỳ này · 01/11/2026 – 30/11/2026');
      expect(data.incomeLabel, 'Thu');
      expect(data.expenseLabel, 'Chi');
      expect(data.remainingLabel, 'Còn lại');
      expect(data.figures?.income, '5.000.000 ₫');
      expect(data.figures?.expense, '1.200.000 ₫');
      expect(data.figures?.remaining, '3.800.000 ₫');
      expect(
        data.description,
        'Thu kỳ này 5.000.000 đồng, Chi kỳ này 1.200.000 đồng, '
        'Còn lại 3.800.000 đồng',
      );
    });

    testWidgets('carries the widget opacity and rewrites when it changes', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository();
      await pump(tester, settings: settings);
      expect(surface.storedTotals?.opacityPercent, 100);

      settings.emit(const UserSettings(widgetOpacityPercent: 90));
      await tester.pumpAndSettle();

      expect(surface.storedTotals?.opacityPercent, 90);
    });

    testWidgets('a viewer sees the same figures', (tester) async {
      await pump(tester, role: HouseholdRole.viewer);
      expect(surface.storedTotals?.figures?.remaining, '3.800.000 ₫');
    });

    testWidgets('has the words of the language of the app', (tester) async {
      await pump(tester, locale: const Locale('en'));
      final data = surface.storedTotals!;
      expect(data.period, startsWith('This Period · '));
      expect(data.incomeLabel, 'Income');
      expect(data.remainingLabel, 'Remaining');
      expect(data.figures?.income, '₫5,000,000');
    });

    testWidgets('while the app lock is on holds no figure at all', (
      tester,
    ) async {
      await pump(tester, lock: true);
      final data = surface.storedTotals!;
      expect(data.figures, isNull);
      expect(data.note, 'Mở khoá để xem');
      expect(data.description, 'Mở khoá để xem');
      final json = data.toJsonString();
      expect(json, contains('"figures":null'));
      expect(json, isNot(contains('5.000')));
      expect(json, isNot(contains('1.200')));
      expect(json, isNot(contains('3.800')));
    });

    testWidgets('is written again when the language changes only', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository();
      await pump(tester, settings: settings);
      final first = surface.totalsWrites.length;

      settings.emit(const UserSettings(textScalePercent: 120));
      await tester.pumpAndSettle();
      expect(surface.totalsWrites.length, first);

      settings.emit(const UserSettings(language: AppLanguage.en));
      await tester.pumpAndSettle();
      expect(surface.totalsWrites.length, first + 1);
      expect(surface.storedTotals?.incomeLabel, 'Income');
    });

    testWidgets('follows a transaction that arrives from another device', (
      tester,
    ) async {
      final server = _seeded();
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(server),
        quickRecord: surface,
      );
      final first = surface.totalsWrites.length;
      expect(surface.storedTotals?.figures?.expense, '1.200.000 ₫');

      seedTransaction(
        server,
        expense('e2', amount: vnd(300000), account: owned('wallet')),
      );
      await tester.pumpAndSettle();

      expect(surface.totalsWrites.length, first + 1);
      expect(surface.storedTotals?.figures?.expense, '1.500.000 ₫');
      expect(surface.storedTotals?.figures?.remaining, '3.500.000 ₫');
    });

    testWidgets('turning the app lock on writes it again without figures', (
      tester,
    ) async {
      await pump(tester);
      expect(surface.storedTotals?.figures, isNotNull);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      final enabled = await container
          .read(appLockControllerProvider.notifier)
          .enable(testPin, timeout: AppLockTimeout.immediately);
      await tester.pumpAndSettle();

      expect(enabled, isTrue);
      expect(surface.storedTotals?.figures, isNull);
      expect(surface.storedTotals?.note, 'Mở khoá để xem');
    });

    testWidgets('signing out empties it', (tester) async {
      await pump(tester);
      expect(surface.storedTotals, isNotNull);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      final signedOut = await container
          .read(signOutControllerProvider.notifier)
          .signOut();
      await tester.pumpAndSettle();

      expect(signedOut, isTrue);
      expect(surface.storedTotals, isNull);
    });

    testWidgets('signed out: nothing is written', (tester) async {
      await pump(tester, auth: FakeAuthService.signedOut());
      expect(surface.storedTotals, isNull);
      expect(surface.totalsWrites, isEmpty);
    });
  });
}
