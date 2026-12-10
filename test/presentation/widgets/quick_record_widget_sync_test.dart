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
import 'package:our_money/presentation/theme/color_themes.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_app_lock.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_quick_record_surface.dart';
import '../../support/fake_user_settings_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

MemoryLedgerServer _seeded({int templates = 6}) {
  final server = MemoryLedgerServer();
  seedAccount(server, account('wallet', name: 'Ví', type: AccountType.cash));
  seedAccount(server, account('bank', name: 'Bank'));
  seedCategory(server, category('food', name: 'Chợ'));
  for (var i = 0; i < templates; i++) {
    seedTemplate(
      server,
      template(
        't$i',
        name: 'Mẫu $i',
        amount: vnd(1000 * (i + 1)),
        sortOrder: i,
      ),
    );
  }
  seedTemplate(server, template('gone', name: 'Đã xoá', deletedAt: seededAt));
  return server;
}

void main() {
  late FakeQuickRecordSurface surface;

  setUp(() => surface = FakeQuickRecordSurface());

  Future<void> pump(
    WidgetTester tester, {
    HouseholdRole role = HouseholdRole.owner,
    bool writeLocked = false,
    Locale locale = fallbackLocale,
    FakeAuthService? auth,
    FakeHouseholdRepository? households,
    FakeUserSettingsRepository? settings,
    MemoryLedgerServer? server,
    String? location,
    bool settle = true,
    bool lock = false,
  }) => pumpAuthApp(
    tester,
    auth: auth ?? FakeAuthService.signedIn(),
    households:
        households ??
        FakeHouseholdRepository.owner(
          testHousehold(role: role, writeLocked: writeLocked),
        ),
    ledger: MemoryLedgerBackend(server ?? _seeded()),
    quickRecord: surface,
    settings: settings,
    locale: locale,
    location: location,
    settle: settle,
    appLock: lock ? lockedConfig() : null,
  );

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  group('the store of the widget', () {
    testWidgets('holds the three buttons and the first four Mẫu', (
      tester,
    ) async {
      await pump(tester);
      final data = surface.stored!;
      expect(data.canRecord, isTrue);
      expect(data.appName, 'OurMoney');
      expect(data.expense?.location, '/transaction/new/expense?source=widget');
      expect(data.income?.location, '/transaction/new/income?source=widget');
      expect(
        data.transfer?.location,
        '/transaction/new/transfer?source=widget',
      );
      expect(data.expense?.description, 'Ghi Chi');
      expect(data.income?.description, 'Ghi Thu');
      expect(data.transfer?.description, 'Ghi Chuyển khoản');
      expect(data.templates.map((t) => t.text), [
        'Mẫu 0',
        'Mẫu 1',
        'Mẫu 2',
        'Mẫu 3',
      ]);
      expect(data.templates.first.description, 'Ghi theo Mẫu Mẫu 0');
      expect(
        data.templates.first.location,
        '/transaction/new/expense?template=t0&source=widget',
      );
    });

    testWidgets('while the app lock is on holds no Mẫu name', (tester) async {
      await pump(tester, lock: true);
      final data = surface.stored!;
      expect(data.canRecord, isTrue);
      expect(data.templates, isEmpty);
    });

    testWidgets('carries no amount and every location passes the gate', (
      tester,
    ) async {
      await pump(tester);
      final data = surface.stored!;
      final json = data.toJsonString();
      expect(json, isNot(contains('amount')));
      expect(json, isNot(contains('minor')));
      for (final button in [
        data.expense!,
        data.income!,
        data.transfer!,
        ...data.templates,
      ]) {
        expect(allowedQuickRecordLocation(button.location), button.location);
      }
    });

    testWidgets('has the colours of the colour theme, light and dark', (
      tester,
    ) async {
      await pump(
        tester,
        settings: FakeUserSettingsRepository(
          const UserSettings(themeScheme: 'money'),
        ),
      );
      final data = surface.stored!;
      final light = colorSchemeFor(colorThemes[2].scheme, Brightness.light);
      final dark = colorSchemeFor(colorThemes[2].scheme, Brightness.dark);
      expect(data.light.primary, light.primary.toARGB32());
      expect(data.light.onPrimary, light.onPrimary.toARGB32());
      expect(data.light.outline, light.outline.toARGB32());
      expect(data.dark.primary, dark.primary.toARGB32());
      expect(data.dark.surface, dark.surface.toARGB32());
    });

    testWidgets('carries the widget opacity and rewrites when it changes', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository();
      await pump(tester, settings: settings);
      expect(surface.stored?.opacityPercent, 100);

      settings.emit(const UserSettings(widgetOpacityPercent: 80));
      await tester.pumpAndSettle();

      expect(surface.stored?.opacityPercent, 80);
      expect(surface.writes.last.opacityPercent, 80);
    });

    testWidgets('has the words of the language of the app', (tester) async {
      await pump(tester, locale: const Locale('en'));
      final data = surface.stored!;
      expect(data.expense?.description, 'Record expense');
      expect(data.viewOnly, 'View only');
      expect(data.templates.first.description, 'Record with template Mẫu 0');
    });

    testWidgets('a Recorder gets the buttons', (tester) async {
      await pump(tester, role: HouseholdRole.editor);
      expect(surface.stored?.canRecord, isTrue);
    });

    for (final (name, role, locked) in [
      ('a viewer', HouseholdRole.viewer, false),
      ('a locked Recorder', HouseholdRole.editor, true),
    ]) {
      testWidgets('$name gets only the name and "Chỉ xem"', (tester) async {
        await pump(tester, role: role, writeLocked: locked);
        final data = surface.stored!;
        expect(data.canRecord, isFalse);
        expect(data.appName, 'OurMoney');
        expect(data.viewOnly, 'Chỉ xem');
        expect(data.expense, isNull);
        expect(data.templates, isEmpty);
      });
    }

    testWidgets('fewer than four Mẫu, none deleted', (tester) async {
      await pump(tester, server: _seeded(templates: 2));
      expect(surface.stored?.templates.map((t) => t.text), ['Mẫu 0', 'Mẫu 1']);
    });

    testWidgets('signed out: emptied', (tester) async {
      await pump(tester, auth: FakeAuthService.signedOut());
      expect(surface.stored, isNull);
      expect(surface.clears, greaterThan(0));
    });

    testWidgets('no household any more: emptied', (tester) async {
      final households = FakeHouseholdRepository.owner();
      await pump(tester, households: households);
      expect(surface.stored, isNotNull);

      households.emit(const []);
      await tester.pumpAndSettle();
      expect(surface.stored, isNull);
    });

    testWidgets('is written again when the colour theme or language change', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository(
        const UserSettings(themeScheme: 'money'),
      );
      await pump(tester, settings: settings);
      final first = surface.writes.length;
      final before = surface.stored!;

      settings.emit(const UserSettings(themeScheme: 'sakura'));
      await tester.pumpAndSettle();
      expect(surface.writes.length, first + 1);
      expect(surface.stored!.light.primary, isNot(before.light.primary));

      settings.emit(
        const UserSettings(themeScheme: 'sakura', language: AppLanguage.en),
      );
      await tester.pumpAndSettle();
      expect(surface.writes.length, first + 2);
      expect(surface.stored!.expense?.description, 'Record expense');
    });

    testWidgets('is not written again when nothing it holds changed', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository();
      await pump(tester, settings: settings);
      final first = surface.writes.length;

      settings.emit(const UserSettings(textScalePercent: 120));
      await tester.pumpAndSettle();
      expect(surface.writes.length, first);
    });

    testWidgets('signing out empties it', (tester) async {
      await pump(tester);
      expect(surface.stored, isNotNull);

      final signedOut = await containerOf(tester)
          .read(signOutControllerProvider.notifier)
          .signOut();
      await tester.pumpAndSettle();

      expect(signedOut, isTrue);
      expect(surface.stored, isNull);
    });
  });

  group('the store of the Quick Settings tile', () {
    testWidgets('can_record for the owner, with the label and location', (
      tester,
    ) async {
      await pump(tester);
      final tile = surface.storedTile!;
      expect(tile.canRecord, isTrue);
      expect(tile.label, 'Ghi Chi');
      expect(tile.location, tileRecordLocation);
      expect(allowedQuickRecordLocation(tile.location), tile.location);
    });

    testWidgets('a Recorder may record', (tester) async {
      await pump(tester, role: HouseholdRole.editor);
      expect(surface.storedTile?.canRecord, isTrue);
    });

    for (final (name, role, locked) in [
      ('a viewer', HouseholdRole.viewer, false),
      ('a locked Recorder', HouseholdRole.editor, true),
    ]) {
      testWidgets('$name cannot: "Chỉ xem", location kept', (tester) async {
        await pump(tester, role: role, writeLocked: locked);
        final tile = surface.storedTile!;
        expect(tile.canRecord, isFalse);
        expect(tile.viewOnly, 'Chỉ xem');
        expect(tile.location, tileRecordLocation);
      });
    }

    testWidgets('has no ledger data', (tester) async {
      await pump(tester);
      final json = surface.storedTile!.toJsonString();
      expect(json, isNot(contains('Ví')));
      expect(json, isNot(contains('Mẫu')));
      expect(json, isNot(contains('amount')));
    });

    testWidgets('follows the language, written again once', (tester) async {
      final settings = FakeUserSettingsRepository();
      await pump(tester, settings: settings);
      final first = surface.tileWrites.length;

      settings.emit(const UserSettings(language: AppLanguage.en));
      await tester.pumpAndSettle();
      expect(surface.tileWrites.length, first + 1);
      expect(surface.storedTile!.label, 'Add expense');

      settings.emit(
        const UserSettings(language: AppLanguage.en, textScalePercent: 120),
      );
      await tester.pumpAndSettle();
      expect(surface.tileWrites.length, first + 1);
    });

    testWidgets('a role that becomes Viewer is written again', (tester) async {
      final households = FakeHouseholdRepository.owner(
        testHousehold(role: HouseholdRole.editor),
      );
      await pump(tester, households: households);
      expect(surface.storedTile?.canRecord, isTrue);

      households.emit([testHousehold(role: HouseholdRole.viewer)]);
      await tester.pumpAndSettle();
      expect(surface.storedTile?.canRecord, isFalse);
    });

    testWidgets('signed out: emptied', (tester) async {
      await pump(tester, auth: FakeAuthService.signedOut());
      expect(surface.storedTile, isNull);
      expect(surface.clears, greaterThan(0));
    });

    testWidgets('no household any more: emptied', (tester) async {
      final households = FakeHouseholdRepository.owner();
      await pump(tester, households: households);
      expect(surface.storedTile, isNotNull);

      households.emit(const []);
      await tester.pumpAndSettle();
      expect(surface.storedTile, isNull);
    });

    testWidgets('signing out empties it', (tester) async {
      await pump(tester);
      expect(surface.storedTile, isNotNull);

      final signedOut = await containerOf(tester)
          .read(signOutControllerProvider.notifier)
          .signOut();
      await tester.pumpAndSettle();

      expect(signedOut, isTrue);
      expect(surface.storedTile, isNull);
    });
  });

  group('a tap on the tile', () {
    testWidgets('opens the expense form through the gate', (tester) async {
      await pump(tester);
      surface.tap(tileRecordLocation);
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/transaction/new/expense');
      expect(routerOf(tester).state.uri.queryParameters['source'], 'tile');
    });

    testWidgets('that started the app opens the form', (tester) async {
      surface.launchLocation = tileRecordLocation;
      await pump(tester);
      expect(pathOf(tester), '/transaction/new/expense');
    });

    testWidgets('of a viewer still opens the app, at Home', (tester) async {
      await pump(tester, role: HouseholdRole.viewer);
      surface.tap(tileRecordLocation);
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/home');
    });

    testWidgets('with nobody signed in goes to S1', (tester) async {
      surface.launchLocation = tileRecordLocation;
      await pump(tester, auth: FakeAuthService.signedOut());
      expect(pathOf(tester), '/sign-in');
    });
  });

  group('a tap on the widget', () {
    testWidgets('opens the form of its kind', (tester) async {
      await pump(tester);
      for (final kind in ['expense', 'income', 'transfer']) {
        surface.tap('/transaction/new/$kind?source=widget');
        await tester.pumpAndSettle();
        expect(pathOf(tester), '/transaction/new/$kind');
        routerOf(tester).go('/home');
        await tester.pumpAndSettle();
      }
    });

    testWidgets('on a Mẫu opens the form with the template, not saved', (
      tester,
    ) async {
      await pump(tester);
      surface.tap('/transaction/new/expense?template=t1&source=widget');
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/transaction/new/expense');
      expect(routerOf(tester).state.uri.queryParameters['template'], 't1');
    });

    testWidgets('that started the app opens the form', (tester) async {
      surface.launchLocation = '/transaction/new/income?source=widget';
      await pump(tester);
      expect(pathOf(tester), '/transaction/new/income');
    });

    testWidgets('with a location outside the list goes Home', (tester) async {
      await pump(tester);
      surface.tap('//evil.example/transaction/new/expense');
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/home');
    });

    testWidgets('of a viewer goes Home', (tester) async {
      await pump(tester, role: HouseholdRole.viewer);
      surface.tap('/transaction/new/expense?source=widget');
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/home');
    });

    testWidgets('with nobody signed in goes to S1', (tester) async {
      surface.launchLocation = '/transaction/new/expense?source=widget';
      await pump(tester, auth: FakeAuthService.signedOut());
      expect(pathOf(tester), '/sign-in');
    });
  });

  group('widgetRecordLocation', () {
    test('builds the locations of the gate', () {
      expect(
        widgetRecordLocation('transfer'),
        '/transaction/new/transfer?source=widget',
      );
      expect(
        widgetRecordLocation('income', templateId: 'abc-1'),
        '/transaction/new/income?template=abc-1&source=widget',
      );
    });
  });
}
