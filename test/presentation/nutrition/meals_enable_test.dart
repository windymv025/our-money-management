import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionScope;
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/nutrition/meals_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_consent_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_settings_screen.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/shell/destination_page.dart';

import '../../support/fake_ai_connections_repository.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

NutritionSettings _settings({
  bool enabled = false,
  String? consentId,
  bool aiEnabled = false,
}) => NutritionSettings(
  editedAt: DateTime.utc(2026, 12, 14),
  enabled: enabled,
  consentId: consentId,
  aiEnabled: aiEnabled,
);

void main() {
  _aiGroup();
  late AppLocalizations vi;
  late MemoryNutritionBackend backend;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<GoRouter> pump(
    WidgetTester tester, {
    String location = '/household',
    HouseholdRole role = HouseholdRole.owner,
    NutritionSettings? settings,
    FakeConnectivityService? connectivity,
    Size size = compactSize,
    bool readSettings = true,
    bool aiConnections = true,
  }) async {
    backend = MemoryNutritionBackend(MemoryNutritionServer());
    final router = await pumpShell(
      tester,
      location: location,
      size: size,
      households: FakeHouseholdRepository.owner(testHousehold(role: role)),
      connectivity: connectivity,
      overrides: [
        nutritionBackendProvider.overrideWithValue(backend),
        aiConnectionsRepositoryProvider.overrideWithValue(
          FakeAiConnectionsRepository(enabled: aiConnections),
        ),
        ledgerScopeProvider.overrideWithValue(
          const LedgerScope(
            householdId: testHouseholdId,
            uid: 'u1',
            membershipId: 'm1',
          ),
        ),
        consentStateProvider.overrideWith(
          (ref) => Stream.value(acceptedConsent()),
        ),
      ],
    );
    // The settings are read before anything is tapped, as on a real device.
    if (readSettings) {
      backend.setSettings(settings ?? _settings());
      await tester.pumpAndSettle();
    }
    return router;
  }

  List<String> hubRows(WidgetTester tester) => [
    for (final row in tester.widgetList<HubLinkRow>(find.byType(HubLinkRow)))
      row.destination.label(vi),
  ];

  group('the hub row', () {
    testWidgets('the owner sees "Ăn uống" after "Đám tiệc" while it is off', (
      tester,
    ) async {
      await pump(tester);
      final labels = hubRows(tester);
      expect(labels.indexOf(vi.navMeals), labels.indexOf(vi.navEvents) + 1);
    });

    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      testWidgets('a ${role.name} sees no row while it is off', (tester) async {
        await pump(tester, role: role);
        expect(hubRows(tester), isNot(contains(vi.navMeals)));
      });

      testWidgets('a ${role.name} sees the row once it is on', (tester) async {
        await pump(tester, role: role, settings: _settings(enabled: true));
        expect(hubRows(tester), contains(vi.navMeals));
      });
    }

    testWidgets('turning it off hides the row from a member at once', (
      tester,
    ) async {
      await pump(
        tester,
        role: HouseholdRole.editor,
        settings: _settings(enabled: true),
      );
      backend.setSettings(_settings(consentId: 'c1'));
      await tester.pumpAndSettle();
      expect(hubRows(tester), isNot(contains(vi.navMeals)));
    });
  });

  group('turning it on', () {
    testWidgets('the first time the consent screen comes first', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.meals);
      expect(find.byType(NutritionSettingsBody), findsOneWidget);

      await tester.tap(find.byKey(mealsSwitchKey));
      await tester.pumpAndSettle();
      expect(find.byType(NutritionConsentBody), findsOneWidget);
      expect(find.text(vi.mealsConsentTitle), findsOneWidget);
      expect(backend.consents, isEmpty);

      await tester.tap(find.byKey(mealsConsentAcceptKey));
      await tester.pumpAndSettle();
      expect(backend.consents, [
        (policyVersion: acceptedConsent().policy.version, locale: 'vi'),
      ]);
      // The module opens on Hôm nay, empty.
      expect(find.byType(NutritionConsentBody), findsNothing);
      expect(find.byType(MealsFrame), findsOneWidget);
      expect(find.byKey(mealsEmptyKey), findsOneWidget);
      expect(find.text(vi.mealsEmptyTitle), findsOneWidget);
    });

    testWidgets('"Để sau" goes back with the module off', (tester) async {
      await pump(tester, location: AppRoutes.meals);
      await tester.tap(find.byKey(mealsSwitchKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(mealsConsentLaterKey));
      await tester.pumpAndSettle();
      expect(find.byType(NutritionSettingsBody), findsOneWidget);
      expect(backend.consents, isEmpty);
      expect(find.byType(MealsFrame), findsNothing);
    });

    testWidgets('no consent screen again once a consent is kept', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.meals,
        settings: _settings(consentId: 'c1'),
      );
      await tester.tap(find.byKey(mealsSwitchKey));
      await tester.pumpAndSettle();
      expect(find.byType(NutritionConsentBody), findsNothing);
      expect(backend.consents, isEmpty);
      expect(find.byType(MealsFrame), findsOneWidget);
    });

    testWidgets('offline the button is off and says a connection is needed', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.meals,
        connectivity: FakeConnectivityService.offline(),
      );
      await tester.tap(find.byKey(mealsSwitchKey));
      await tester.pumpAndSettle();
      expect(find.text(vi.mealsNeedsNetwork), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.byKey(mealsConsentAcceptKey),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('nothing happens until the settings are read', (tester) async {
      await pump(tester, location: AppRoutes.meals, readSettings: false);
      await tester.tap(find.byKey(mealsSwitchKey));
      await tester.pumpAndSettle();
      expect(find.byType(NutritionConsentBody), findsNothing);
      expect(backend.consents, isEmpty);
    });

    testWidgets(
      'offline, a kept consent is not enough: the network is needed',
      (tester) async {
        await pump(
          tester,
          location: AppRoutes.meals,
          settings: _settings(consentId: 'c1'),
        );
        backend.setOnline(online: false);
        await tester.tap(find.byKey(mealsSwitchKey));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.byType(MealsFrame), findsNothing);
      },
    );

    testWidgets('a refused write is said in a snackbar and stays off', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.meals);
      backend.failure = const SyncRejectedFailure();
      await tester.tap(find.byKey(mealsSwitchKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(mealsConsentAcceptKey));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.byType(MealsFrame), findsNothing);
    });

    testWidgets('a member who is not the owner can only read S70', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsSettings,
        role: HouseholdRole.editor,
      );
      final row = tester.widget<SettingsRow>(find.byKey(mealsSwitchKey));
      expect(row.onSwitchChanged, isNull);
      expect(find.text(vi.mealsOffMessage), findsOneWidget);
    });
  });

  group('turning it off', () {
    testWidgets('the owner hides the module and the consent is kept', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsSettings,
        settings: _settings(enabled: true, consentId: 'c1'),
      );
      final seen = <NutritionSettings>[];
      backend
          .watchSettings(const NutritionScope(householdId: 'h', uid: 'u'))
          .listen(seen.add);
      await tester.tap(find.byKey(mealsSwitchKey));
      await tester.pumpAndSettle();
      expect(seen.single.enabled, isFalse);
      expect(seen.single.consentId, 'c1');
    });

    testWidgets('a refused write is said in a snackbar', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsSettings,
        settings: _settings(enabled: true, consentId: 'c1'),
      );
      backend.failure = const PermissionDeniedFailure();
      await tester.tap(find.byKey(mealsSwitchKey));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });

  group('the module frame', () {
    testWidgets('has the three tabs, the menu, and no bottom bar', (
      tester,
    ) async {
      final router = await pump(
        tester,
        location: AppRoutes.meals,
        settings: _settings(enabled: true, consentId: 'c1'),
      );
      expect(find.byKey(const ValueKey('meals-tab-today')), findsOneWidget);
      expect(find.byKey(const ValueKey('meals-tab-shopping')), findsOneWidget);
      expect(find.byKey(const ValueKey('meals-tab-me')), findsOneWidget);
      expect(find.byKey(mealsMoreKey), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('meals-tab-shopping')));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/household/meals/shopping');
      await tester.tap(find.byKey(const ValueKey('meals-tab-me')));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/household/meals/me');
      expect(find.byKey(mealsEmptyKey), findsOneWidget);
    });

    testWidgets('the hub opens the tab the member had last', (tester) async {
      final router = await pump(
        tester,
        location: AppRoutes.mealsShopping,
        settings: _settings(enabled: true, consentId: 'c1'),
      );
      await tester.tap(find.byKey(const ValueKey('meals-tab-me')));
      await tester.pumpAndSettle();
      router.go('/household');
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.navMeals));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/household/meals/me');
    });

    testWidgets('the owner has Thực phẩm, Nhập từ Excel, Cài đặt Ăn uống', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.meals,
        settings: _settings(enabled: true, consentId: 'c1'),
      );
      await tester.tap(find.byKey(mealsMoreKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsMenuKey('foods')), findsOneWidget);
      expect(find.byKey(mealsMenuKey('import')), findsOneWidget);
      expect(find.byKey(mealsMenuKey('settings')), findsOneWidget);
      expect(find.byKey(mealsEmptyImportKey), findsOneWidget);
      expect(find.byKey(mealsEmptyAddPersonKey), findsOneWidget);
    });

    testWidgets('a viewer has no import and no add-person button', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.meals,
        role: HouseholdRole.viewer,
        settings: _settings(enabled: true, consentId: 'c1'),
      );
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.byKey(mealsEmptyImportKey), findsNothing);
      expect(find.byKey(mealsEmptyAddPersonKey), findsNothing);
      await tester.tap(find.byKey(mealsMoreKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsMenuKey('foods')), findsOneWidget);
      expect(find.byKey(mealsMenuKey('import')), findsNothing);
      expect(find.byKey(mealsMenuKey('settings')), findsOneWidget);
    });

    testWidgets('a recorder whose writes are locked has no import either', (
      tester,
    ) async {
      backend = MemoryNutritionBackend(MemoryNutritionServer());
      await pumpShell(
        tester,
        location: AppRoutes.meals,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor, writeLocked: true),
        ),
        overrides: [
          nutritionBackendProvider.overrideWithValue(backend),
          ledgerScopeProvider.overrideWithValue(
            const LedgerScope(
              householdId: testHouseholdId,
              uid: 'u1',
              membershipId: 'm1',
            ),
          ),
        ],
      );
      backend.setSettings(_settings(enabled: true, consentId: 'c1'));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsEmptyKey), findsOneWidget);
      expect(find.byKey(mealsEmptyImportKey), findsNothing);
    });

    testWidgets('the expanded window shows the frame under the sidebar', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.meals,
        size: expandedSize,
        settings: _settings(enabled: true, consentId: 'c1'),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(DestinationPage), findsOneWidget);
      expect(find.byKey(mealsEmptyKey), findsOneWidget);
    });
  });
}

// The AI switch of S70 (Story 23.1, FR-79).
void _aiGroup() {
  late AppLocalizations vi;
  late MemoryNutritionBackend backend;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<GoRouter> pump(
    WidgetTester tester, {
    HouseholdRole role = HouseholdRole.owner,
    NutritionSettings? settings,
    bool aiConnections = true,
  }) async {
    backend = MemoryNutritionBackend(MemoryNutritionServer());
    final router = await pumpShell(
      tester,
      location: AppRoutes.mealsSettings,
      households: FakeHouseholdRepository.owner(testHousehold(role: role)),
      overrides: [
        nutritionBackendProvider.overrideWithValue(backend),
        aiConnectionsRepositoryProvider.overrideWithValue(
          FakeAiConnectionsRepository(enabled: aiConnections),
        ),
        ledgerScopeProvider.overrideWithValue(
          const LedgerScope(
            householdId: testHouseholdId,
            uid: 'u1',
            membershipId: 'm1',
          ),
        ),
        consentStateProvider.overrideWith(
          (ref) => Stream.value(acceptedConsent()),
        ),
      ],
    );
    backend.setSettings(settings ?? _settings(enabled: true, consentId: 'c1'));
    await tester.pumpAndSettle();
    return router;
  }

  group('the AI switch', () {
    testWidgets('is hidden while the module is off', (tester) async {
      await pump(tester, settings: _settings(consentId: 'c1'));
      expect(find.byKey(mealsAiSwitchKey), findsNothing);
    });

    testWidgets('the owner turns it on and off', (tester) async {
      await pump(tester);
      final seen = <NutritionSettings>[];
      backend
          .watchSettings(
            const NutritionScope(householdId: testHouseholdId, uid: 'u1'),
          )
          .listen(seen.add);
      expect(find.text(vi.mealsAiLabel), findsOneWidget);

      await tester.tap(find.byKey(mealsAiSwitchKey));
      await tester.pumpAndSettle();
      expect(seen.last.aiEnabled, isTrue);
      expect(seen.last.enabled, isTrue);

      await tester.tap(find.byKey(mealsAiSwitchKey));
      await tester.pumpAndSettle();
      expect(seen.last.aiEnabled, isFalse);
    });

    testWidgets('is off and links to S41 while AI connections are off', (
      tester,
    ) async {
      await pump(
        tester,
        aiConnections: false,
        settings: _settings(enabled: true, consentId: 'c1', aiEnabled: true),
      );
      final row = tester.widget<SettingsRow>(find.byKey(mealsAiSwitchKey));
      expect(row.switchValue, isFalse);
      expect(row.onSwitchChanged, isNull);
      expect(find.text(vi.mealsAiConnectionsOff), findsOneWidget);

      await tester.tap(find.byKey(mealsAiConnectionsLinkKey));
      await tester.pumpAndSettle();
      expect(find.text(vi.aiConnectionsTitle), findsWidgets);
    });

    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      testWidgets('a ${role.name} reads it only', (tester) async {
        await pump(
          tester,
          role: role,
          settings: _settings(enabled: true, consentId: 'c1', aiEnabled: true),
        );
        final row = tester.widget<SettingsRow>(find.byKey(mealsAiSwitchKey));
        expect(row.onSwitchChanged, isNull);
        expect(row.switchValue, isNull);
        expect(row.value, vi.settingOn);
        expect(find.byKey(mealsAiConnectionsLinkKey), findsNothing);
      });
    }
  });
}
