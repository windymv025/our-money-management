import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/household_settings_screen.dart';

import '../../support/fake_household_repository.dart';
import '../../support/fake_household_settings_repository.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/household-settings';

final Finder _row = find.byKey(
  const ValueKey('household-settings-subcategories'),
);

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Future<(FakeHouseholdRepository, FakeHouseholdSettingsRepository)> pump(
    WidgetTester tester, {
    HouseholdRole role = HouseholdRole.owner,
    bool enabled = true,
    Locale locale = fallbackLocale,
    double textScale = 1,
  }) async {
    final households = FakeHouseholdRepository.owner(
      testHousehold(role: role, subcategoriesEnabled: enabled),
    );
    final settings = FakeHouseholdSettingsRepository(households);
    await pumpShell(
      tester,
      location: _path,
      locale: locale,
      textScale: textScale,
      households: households,
      householdSettings: settings,
    );
    return (households, settings);
  }

  testWidgets('the owner turns "Danh mục con" off and on; the switch '
      'follows the household at once', (tester) async {
    final (households, settings) = await pump(tester);
    expect(find.byType(HouseholdSettingsBody), findsOneWidget);
    expect(find.text(vi.householdSettingsSubcategories), findsOneWidget);
    expect(find.text(vi.householdSettingsSubcategoriesHelper), findsOneWidget);
    expect(tester.widget<SwitchListTile>(_row).value, isTrue);

    await tester.tap(_row);
    await tester.pumpAndSettle();
    expect(settings.calls, [(householdId: testHouseholdId, enabled: false)]);
    expect(households.households!.single.subcategoriesEnabled, isFalse);
    expect(tester.widget<SwitchListTile>(_row).value, isFalse);

    await tester.tap(_row);
    await tester.pumpAndSettle();
    expect(settings.calls.last.enabled, isTrue);
    expect(tester.widget<SwitchListTile>(_row).value, isTrue);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a refused write shows the failure, and the switch goes back', (
    tester,
  ) async {
    final (_, settings) = await pump(tester);
    settings.result = const Err(SyncRejectedFailure());
    await tester.tap(_row);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text(vi.failureSyncRejected), findsOneWidget);
    expect(tester.widget<SwitchListTile>(_row).value, isTrue);
  });

  for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
    testWidgets('${role.name}: reads "Bật" or "Tắt", no switch', (
      tester,
    ) async {
      final (_, settings) = await pump(tester, role: role);
      expect(find.byType(Switch), findsNothing);
      expect(find.text(vi.settingOn), findsOneWidget);
      await tester.tap(_row);
      await tester.pumpAndSettle();
      expect(settings.calls, isEmpty);

      await pump(tester, role: role, enabled: false);
      expect(find.text(vi.settingOff), findsOneWidget);
    });
  }

  testWidgets('in English, and 200% text at 360 without overflow', (
    tester,
  ) async {
    await pump(tester, locale: const Locale('en'));
    expect(find.text(en.householdSettingsSubcategories), findsOneWidget);
    for (final locale in AppLocalizations.supportedLocales) {
      for (final role in [HouseholdRole.owner, HouseholdRole.viewer]) {
        await pump(tester, role: role, locale: locale, textScale: 2);
        expect(tester.takeException(), isNull);
      }
    }
  });
}
