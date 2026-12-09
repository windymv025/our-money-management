import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_app_shortcuts.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_user_settings_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedAccount(server, account('wallet', name: 'Ví', type: AccountType.cash));
  seedAccount(server, account('bank', name: 'Bank'));
  seedCategory(server, category('food', name: 'Chợ'));
  return server;
}

void main() {
  late FakeAppShortcuts shortcuts;

  setUp(() => shortcuts = FakeAppShortcuts());

  Future<void> pump(
    WidgetTester tester, {
    HouseholdRole role = HouseholdRole.owner,
    bool writeLocked = false,
    Locale locale = fallbackLocale,
    FakeAuthService? auth,
    FakeHouseholdRepository? households,
    FakeUserSettingsRepository? settings,
  }) => pumpAuthApp(
    tester,
    auth: auth ?? FakeAuthService.signedIn(),
    households:
        households ??
        FakeHouseholdRepository.owner(
          testHousehold(role: role, writeLocked: writeLocked),
        ),
    ledger: MemoryLedgerBackend(_seeded()),
    shortcuts: shortcuts,
    settings: settings,
    locale: locale,
  );

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  group('the shortcuts of the app icon', () {
    testWidgets('are the three records, for the owner', (tester) async {
      await pump(tester);
      expect(shortcuts.current.map((s) => s.title), [
        'Ghi Chi',
        'Ghi Thu',
        'Chuyển khoản',
      ]);
      expect(shortcuts.current.map((s) => s.type), [
        '/transaction/new/expense?source=shortcut',
        '/transaction/new/income?source=shortcut',
        '/transaction/new/transfer?source=shortcut',
      ]);
      for (final shortcut in shortcuts.current) {
        expect(allowedQuickRecordLocation(shortcut.type), shortcut.type);
      }
    });

    testWidgets('a Recorder gets them', (tester) async {
      await pump(tester, role: HouseholdRole.editor);
      expect(shortcuts.current, hasLength(3));
    });

    for (final (name, role, locked) in [
      ('a viewer', HouseholdRole.viewer, false),
      ('a locked Recorder', HouseholdRole.editor, true),
    ]) {
      testWidgets('$name gets none', (tester) async {
        await pump(tester, role: role, writeLocked: locked);
        expect(shortcuts.current, isEmpty);
        expect(shortcuts.sets, isEmpty);
      });
    }

    testWidgets('are set again in the new language', (tester) async {
      final settings = FakeUserSettingsRepository();
      await pump(tester, settings: settings);

      settings.emit(const UserSettings(language: AppLanguage.en));
      await tester.pumpAndSettle();

      expect(shortcuts.current.map((s) => s.title), [
        'Record expense',
        'Record income',
        'Transfer',
      ]);
    });

    testWidgets('signed out: removed', (tester) async {
      await pump(tester, auth: FakeAuthService.signedOut());
      expect(shortcuts.current, isEmpty);
      expect(shortcuts.clears, greaterThan(0));
    });

    testWidgets('signing out removes them', (tester) async {
      await pump(tester);
      expect(shortcuts.current, isNotEmpty);

      await containerOf(tester)
          .read(signOutControllerProvider.notifier)
          .signOut();
      await tester.pumpAndSettle();

      expect(shortcuts.current, isEmpty);
    });

    testWidgets('no household any more: removed', (tester) async {
      final households = FakeHouseholdRepository.owner();
      await pump(tester, households: households);
      expect(shortcuts.current, isNotEmpty);

      households.emit(const []);
      await tester.pumpAndSettle();

      expect(shortcuts.current, isEmpty);
    });

    testWidgets('come back when the role is Recorder again', (tester) async {
      final households = FakeHouseholdRepository.owner(
        testHousehold(role: HouseholdRole.viewer),
      );
      await pump(tester, households: households);
      expect(shortcuts.current, isEmpty);

      households.emit([testHousehold(role: HouseholdRole.editor)]);
      await tester.pumpAndSettle();

      expect(shortcuts.current, hasLength(3));
    });

    testWidgets('a change of the role to Viewer removes them', (tester) async {
      final households = FakeHouseholdRepository.owner();
      await pump(tester, households: households);
      expect(shortcuts.current, isNotEmpty);

      households.emit([testHousehold(role: HouseholdRole.viewer)]);
      await tester.pumpAndSettle();

      expect(shortcuts.current, isEmpty);
    });
  });

  group('a tap on a shortcut', () {
    for (final kind in ['expense', 'income', 'transfer']) {
      testWidgets('opens the $kind form through the gate', (tester) async {
        await pump(tester);
        shortcuts.tap(shortcutRecordLocation(kind));
        await tester.pumpAndSettle();
        expect(pathOf(tester), '/transaction/new/$kind');
        expect(
          routerOf(tester).state.uri.queryParameters['source'],
          'shortcut',
        );
      });
    }

    testWidgets('of a viewer (a pinned one) goes Home', (tester) async {
      await pump(tester, role: HouseholdRole.viewer);
      shortcuts.tap(shortcutRecordLocation('expense'));
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/home');
      expect(find.text('Vai trò Người xem không ghi được Giao dịch'), findsOne);
    });

    testWidgets('with a type outside the list goes Home', (tester) async {
      await pump(tester);
      shortcuts.tap('https://evil.example/transaction/new/expense');
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/home');
    });

    testWidgets('with nobody signed in goes to S1', (tester) async {
      await pump(tester, auth: FakeAuthService.signedOut());
      shortcuts.tap(shortcutRecordLocation('income'));
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/sign-in');
    });
  });
}
