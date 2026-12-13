import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionScope;
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/presentation/nutrition/nutrition_profile_form_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_settings_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_targets_card.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart' show testHouseholdId;
import '../../support/shell_harness.dart';

/// Operating systems with their own goldens: run `flutter test
/// --update-goldens` on both (Linux in WSL on Windows) after an intended UI
/// change.
const Set<String> _goldenPlatforms = {'linux', 'windows'};

Future<void> _pump(
  WidgetTester tester,
  String location, {
  Size size = compactSize,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool enabled = false,
  bool withProfile = false,
}) async {
  final backend = MemoryNutritionBackend(MemoryNutritionServer());
  if (withProfile) {
    await backend
        .writer(const NutritionScope(householdId: testHouseholdId, uid: 'u1'))
        .write([
          ProfileChange.create(fixtures.profile().copyWith(membershipId: 'm1')),
        ]);
  }
  await pumpShell(
    tester,
    location: location,
    size: size,
    settle: false,
    textScale: textScale,
    brightness: brightness,
    overrides: [
      nutritionBackendProvider.overrideWithValue(backend),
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
  backend.setSettings(
    NutritionSettings(
      editedAt: DateTime.utc(2026, 12, 14),
      enabled: enabled || withProfile,
      consentId: enabled || withProfile ? 'c1' : null,
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _expectGolden(String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
);

void main() {
  const variants = <({String suffix, Brightness brightness, double scale})>[
    (suffix: '', brightness: Brightness.light, scale: 1),
    (suffix: '_dark', brightness: Brightness.dark, scale: 1),
    (suffix: '_200', brightness: Brightness.light, scale: 2),
  ];

  for (final variant in variants) {
    testWidgets('S70 compact${variant.suffix}', (tester) async {
      await _pump(
        tester,
        AppRoutes.meals,
        textScale: variant.scale,
        brightness: variant.brightness,
      );
      expect(find.byKey(mealsSwitchKey), findsOneWidget);
      await _expectGolden('nutrition_settings_compact${variant.suffix}');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('consent compact${variant.suffix}', (tester) async {
      await _pump(
        tester,
        AppRoutes.mealsConsent,
        textScale: variant.scale,
        brightness: variant.brightness,
      );
      await _expectGolden('nutrition_consent_compact${variant.suffix}');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  }

  const profileVariants =
      <({String suffix, Brightness brightness, double scale})>[
        (suffix: '', brightness: Brightness.light, scale: 1),
        (suffix: '_200', brightness: Brightness.light, scale: 2),
      ];

  for (final variant in profileVariants) {
    testWidgets('S66 compact${variant.suffix}', (tester) async {
      await _pump(
        tester,
        AppRoutes.mealsNewPerson,
        textScale: variant.scale,
        brightness: variant.brightness,
        withProfile: true,
      );
      expect(find.byKey(mealsProfileFieldKey('name')), findsOneWidget);
      await _expectGolden('nutrition_profile_form_compact${variant.suffix}');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  }

  for (final suffix in ['', '_dark']) {
    testWidgets('Cá nhân compact$suffix', (tester) async {
      await _pump(
        tester,
        AppRoutes.mealsMe,
        brightness: suffix.isEmpty ? Brightness.light : Brightness.dark,
        withProfile: true,
      );
      expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
      await _expectGolden('nutrition_targets_compact$suffix');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  }

  testWidgets('Cá nhân expanded', (tester) async {
    await _pump(
      tester,
      AppRoutes.mealsMe,
      size: expandedSize,
      withProfile: true,
    );
    expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
    await _expectGolden('nutrition_targets_expanded');
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('the module frame expanded', (tester) async {
    await _pump(tester, AppRoutes.meals, size: expandedSize, enabled: true);
    await _expectGolden('nutrition_shell_expanded');
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
}
