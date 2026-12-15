import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/meals_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_import_controller.dart';
import 'package:our_money/presentation/nutrition/nutrition_import_screen.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_import_file_picker.dart';
import '../../support/shell_harness.dart';

/// A tall window, so the whole flow is on screen and nothing needs a scroll.
const Size _tall = Size(420, 4000);

const Set<String> _goldenPlatforms = {'linux', 'windows'};

const NutritionScope _scope = NutritionScope(
  householdId: testHouseholdId,
  uid: 'u1',
);

Uint8List _file(String name) =>
    File('test/fixtures/nutrition/$name').readAsBytesSync();

void main() {
  late AppLocalizations vi;
  late MemoryNutritionBackend backend;
  late GoRouter router;
  late FakeImportFilePicker picker;
  late Uint8List sample;
  late Uint8List errors;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    sample = _file('nutrition_family_sample.xlsx');
    errors = _file('nutrition_family_errors.xlsx');
  });

  Future<void> pump(
    WidgetTester tester, {
    String location = '',
    HouseholdRole role = HouseholdRole.owner,
    bool writeLocked = false,
    Size size = _tall,
    double textScale = 1,
    Brightness brightness = Brightness.light,
    bool offline = false,
    List<NutritionFood> foods = const [],
  }) async {
    backend = MemoryNutritionBackend(MemoryNutritionServer());
    picker = FakeImportFilePicker();
    for (final food in foods) {
      await backend.writer(_scope).write([FoodChange.create(food)]);
    }
    router = await pumpShell(
      tester,
      location: location.isEmpty ? AppRoutes.mealsImport : location,
      size: size,
      textScale: textScale,
      brightness: brightness,
      settle: false,
      connectivity: offline ? FakeConnectivityService.offline() : null,
      households: FakeHouseholdRepository.owner(
        testHousehold(role: role, writeLocked: writeLocked),
      ),
      overrides: [
        nutritionBackendProvider.overrideWithValue(backend),
        importFilePickerProvider.overrideWithValue(picker),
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
        enabled: true,
        consentId: 'c1',
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, Uint8List bytes) async {
    picker.pick(bytes);
    await tap(tester, find.byKey(mealsImportPickKey));
  }

  Future<void> agreeBoth(WidgetTester tester) async {
    await tap(tester, find.byKey(mealsImportConsentKey('nguoi a')));
    await tap(tester, find.byKey(mealsImportConsentKey('nguoi b')));
  }

  Future<void> importSample(WidgetTester tester) async {
    await pick(tester, sample);
    await agreeBoth(tester);
    await tap(tester, find.byKey(mealsImportNextKey));
    await tap(tester, find.byKey(mealsImportRunKey));
  }

  Map<String, Map<String, Object?>> docs(String collection) =>
      backend.server.documents(collection);

  bool live(Map<String, Object?> doc) => doc['deleted_at'] == null;

  group('who sees it', () {
    testWidgets('a viewer gets no import and the route says so', (
      tester,
    ) async {
      await pump(tester, role: HouseholdRole.viewer);
      expect(find.byKey(mealsImportNoAccessKey), findsOneWidget);
      expect(find.byKey(mealsImportPickKey), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a locked recorder gets no import', (tester) async {
      await pump(tester, role: HouseholdRole.editor, writeLocked: true);
      expect(find.byKey(mealsImportNoAccessKey), findsOneWidget);
    });

    testWidgets('the viewer has no menu entry', (tester) async {
      await pump(tester, location: AppRoutes.meals, role: HouseholdRole.viewer);
      await tester.tap(find.byKey(mealsMoreKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsMenuKey('foods')), findsOneWidget);
      expect(find.byKey(mealsMenuKey('import')), findsNothing);
    });

    testWidgets('the owner sees the entry', (tester) async {
      await pump(tester, location: AppRoutes.meals);
      await tester.tap(find.byKey(mealsMoreKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsMenuKey('import')), findsOneWidget);
    });
  });

  group('the flow', () {
    testWidgets('a file that is not a workbook is refused', (tester) async {
      await pump(tester);
      await pick(tester, Uint8List.fromList([1, 2, 3]));
      expect(find.byKey(mealsImportRejectedKey), findsOneWidget);
      expect(find.text(vi.mealsImportUnreadable), findsOneWidget);
      expect(find.byKey(mealsImportPickKey), findsOneWidget);
    });

    testWidgets('a cancelled pick changes nothing', (tester) async {
      await pump(tester);
      await tap(tester, find.byKey(mealsImportPickKey));
      expect(picker.opened, 1);
      expect(find.byKey(mealsImportPickKey), findsOneWidget);
    });

    testWidgets('mapping: new profiles need an agreement before Next', (
      tester,
    ) async {
      await pump(tester);
      await pick(tester, sample);
      expect(find.byKey(mealsImportPersonKey('nguoi a')), findsOneWidget);
      expect(find.byKey(mealsImportPersonKey('nguoi b')), findsOneWidget);
      final next = find.byKey(mealsImportNextKey);
      expect(tester.widget<FilledButton>(next).onPressed, isNull);
      expect(find.text(vi.mealsProfileConsentRequired), findsOneWidget);
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi a')));
      expect(tester.widget<FilledButton>(next).onPressed, isNull);
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi b')));
      expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mapping: "Bỏ qua người này" needs no agreement', (
      tester,
    ) async {
      await pump(tester);
      await pick(tester, sample);
      for (final key in ['nguoi a', 'nguoi b']) {
        await tap(tester, find.byKey(mealsImportPersonKey(key)));
        await tap(tester, find.text(vi.mealsImportPersonSkip).last);
      }
      expect(find.byKey(mealsImportConsentKey('nguoi a')), findsNothing);
      expect(
        tester.widget<FilledButton>(find.byKey(mealsImportNextKey)).onPressed,
        isNotNull,
      );
    });

    testWidgets('mapping: offline turns Next off and says why', (tester) async {
      await pump(tester, offline: true);
      await pick(tester, sample);
      await agreeBoth(tester);
      expect(find.byKey(mealsImportOfflineKey), findsOneWidget);
      expect(find.text(vi.mealsImportOffline), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(mealsImportNextKey)).onPressed,
        isNull,
      );
    });

    testWidgets('a person maps to the profile of the same name', (
      tester,
    ) async {
      await pump(tester);
      await backend.writer(_scope).write([
        ProfileChange.create(fixtures.profile(id: 'own')),
      ]);
      await tester.pumpAndSettle();
      await pick(tester, sample);
      // "Người A" is the existing profile: no agreement is asked for it.
      expect(find.byKey(mealsImportConsentKey('nguoi a')), findsNothing);
      expect(find.byKey(mealsImportConsentKey('nguoi b')), findsOneWidget);
    });

    testWidgets('the preview counts what will be written', (tester) async {
      await pump(tester);
      await pick(tester, sample);
      await agreeBoth(tester);
      await tap(tester, find.byKey(mealsImportNextKey));
      expect(find.text(vi.mealsImportPreviewFoods(30)), findsOneWidget);
      expect(find.text(vi.mealsImportPreviewProfiles(2)), findsOneWidget);
      expect(find.text(vi.mealsImportPreviewWeights(12)), findsOneWidget);
      expect(find.byKey(mealsImportExistingKey), findsNothing);
      expect(find.byKey(mealsImportRunKey), findsOneWidget);
    });

    testWidgets('offline the import is off with its reason', (tester) async {
      await pump(tester, offline: true);
      await pick(tester, sample);
      // Next is off while offline; reach the preview by skipping nobody:
      // use the skip choice, which needs no network.
      for (final key in ['nguoi a', 'nguoi b']) {
        await tap(tester, find.byKey(mealsImportPersonKey(key)));
        await tap(tester, find.text(vi.mealsImportPersonSkip).last);
      }
      expect(find.byKey(mealsImportOfflineKey), findsOneWidget);
    });

    testWidgets('imports the sample, then undoes it', (tester) async {
      await pump(tester);
      await importSample(tester);
      expect(find.byKey(mealsImportDoneKey), findsOneWidget);
      expect(docs(nutritionFoodsCollection), hasLength(30));
      expect(docs(nutritionProfilesCollection), hasLength(2));
      expect(docs(nutritionWeightsCollection), hasLength(12));
      final items = docs(nutritionPlanItemsCollection);
      expect(items, isNotEmpty);
      expect(items.values.every((doc) => doc['origin'] == 'import'), isTrue);
      expect({
        for (final doc in items.values) doc['import_batch_id'],
      }, hasLength(1));
      expect(backend.profileConsents, hasLength(2));

      await tap(tester, find.byKey(mealsImportUndoKey).hitTestable());
      await tap(tester, find.byKey(mealsImportUndoConfirmKey));
      await tester.pumpAndSettle();
      expect(docs(nutritionPlanItemsCollection).values.where(live), isEmpty);
      expect(docs(nutritionFoodsCollection).values.where(live), isEmpty);
      expect(docs(nutritionProfilesCollection).values.where(live), isEmpty);
      expect(docs(nutritionWeightsCollection).values.where(live), isEmpty);
      expect(find.text(vi.mealsImportUndone), findsOneWidget);
      expect(find.byKey(mealsImportPickKey), findsOneWidget);
    });

    testWidgets('importing the same file again writes nothing', (tester) async {
      await pump(tester);
      await importSample(tester);
      final items = docs(nutritionPlanItemsCollection).length;
      final foods = docs(nutritionFoodsCollection).length;
      await tap(tester, find.byKey(mealsImportFinishKey));
      router.go(AppRoutes.mealsImport);
      await tester.pumpAndSettle();
      await pick(tester, sample);
      // The people are the profiles made the first time: nothing to agree.
      expect(find.byKey(mealsImportConsentKey('nguoi a')), findsNothing);
      await tap(tester, find.byKey(mealsImportNextKey));
      expect(find.byKey(mealsImportExistingKey), findsOneWidget);
      expect(find.byKey(mealsImportNothingKey), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(mealsImportRunKey)).onPressed,
        isNull,
      );
      expect(docs(nutritionPlanItemsCollection), hasLength(items));
      expect(docs(nutritionFoodsCollection), hasLength(foods));
      expect(backend.profileConsents, hasLength(2));
    });

    testWidgets('the list of imports undoes one import', (tester) async {
      await pump(tester);
      await importSample(tester);
      await tap(tester, find.byKey(mealsImportFinishKey));
      router.go(AppRoutes.mealsImport);
      await tester.pumpAndSettle();
      final undo = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith(
              'meals-import-batch-undo-',
            ),
      );
      expect(undo, findsOneWidget);
      expect(find.text(vi.mealsImportHistoryHeading), findsOneWidget);
      await tap(tester, undo);
      await tap(tester, find.byKey(mealsImportUndoConfirmKey));
      expect(docs(nutritionPlanItemsCollection).values.where(live), isEmpty);
      expect(find.text(vi.mealsImportHistoryHeading), findsNothing);
    });
  });

  group('re-import and conflicts', () {
    testWidgets('a food that differs offers keep or update', (tester) async {
      final app = fixtures
          .food(id: 'f-app')
          .copyWith(
            name: 'Cơm trắng',
            unit: 'bát',
            gramsPerUnit: 160,
            kcalPer100g: 500,
            proteinPer100g: 2.7,
            carbPer100g: 28,
            fatPer100g: 0.3,
          );
      await pump(tester, foods: [app]);
      await pick(tester, sample);
      await agreeBoth(tester);
      await tap(tester, find.byKey(mealsImportNextKey));
      expect(find.text(vi.mealsImportConflictsHeading), findsOneWidget);
      final choice = find.byKey(mealsImportFoodChoiceKey('com trang'));
      expect(choice, findsOneWidget);
      expect(find.text(vi.mealsImportConflictKeep), findsOneWidget);
      expect(find.text(vi.mealsImportPreviewUpdates(1)), findsNothing);

      await tap(tester, choice);
      await tap(tester, find.text(vi.mealsImportConflictUpdate).last);
      expect(find.text(vi.mealsImportPreviewUpdates(1)), findsOneWidget);
      await tap(tester, find.byKey(mealsImportRunKey));
      final stored = docs(nutritionFoodsCollection)['f-app']!;
      expect(stored['kcal_per_100g'], 130);
      expect(stored['import_batch_id'], isNull);
    });

    testWidgets('keeping the app version leaves the food as it is', (
      tester,
    ) async {
      final app = fixtures
          .food(id: 'f-app')
          .copyWith(name: 'Cơm trắng', unit: 'bát', kcalPer100g: 500);
      await pump(tester, foods: [app]);
      await pick(tester, sample);
      await agreeBoth(tester);
      await tap(tester, find.byKey(mealsImportNextKey));
      await tap(tester, find.byKey(mealsImportRunKey));
      expect(docs(nutritionFoodsCollection)['f-app']!['kcal_per_100g'], 500);
      expect(docs(nutritionFoodsCollection), hasLength(30));
    });
  });

  group('the errors file', () {
    testWidgets('lists each bad row with sheet, row and reason', (
      tester,
    ) async {
      await pump(tester);
      await pick(tester, errors);
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi a')));
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi c')));
      await tap(tester, find.byKey(mealsImportNextKey));
      expect(find.byKey(mealsImportIssueKey(0)), findsOneWidget);
      expect(
        find.textContaining(vi.mealsImportReasonBadQuantity),
        findsWidgets,
      );
      expect(
        find.textContaining(vi.mealsImportReasonUnknownMeal),
        findsWidgets,
      );
      expect(find.textContaining(vi.mealsImportReasonBadDate), findsWidgets);
      expect(
        find.textContaining(vi.mealsImportReasonUnknownDish),
        findsWidgets,
      );
      expect(find.textContaining('Thực đơn Người C'), findsWidgets);
      expect(find.byKey(mealsImportRunKey), findsOneWidget);
    });

    testWidgets('imports only the good rows', (tester) async {
      await pump(tester);
      await pick(tester, errors);
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi a')));
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi c')));
      await tap(tester, find.byKey(mealsImportNextKey));
      await tap(tester, find.byKey(mealsImportRunKey));
      expect(find.byKey(mealsImportDoneKey), findsOneWidget);
      // 218 plan rows pass the reader; 2 name a dish that is in no list.
      final items = docs(nutritionPlanItemsCollection);
      expect(items, hasLength(216));
      final foodIds = docs(nutritionFoodsCollection).keys.toSet();
      expect(
        items.values.every((doc) => foodIds.contains(doc['food_id'])),
        isTrue,
      );
      final foodNames = {
        for (final doc in docs(nutritionFoodsCollection).values) doc['name'],
      };
      expect(foodNames, isNot(contains('Món không có trong danh sách')));
    });

    testWidgets('start does nothing outside the preview', (tester) async {
      await pump(tester);
      await pick(tester, sample);
      // Mapping step, nothing agreed to: a direct call must not write.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(NutritionImportBody)),
      );
      final controller = container.read(
        nutritionImportControllerProvider.notifier,
      );
      await controller.start(locale: 'vi', policyVersion: 1);
      await tester.pumpAndSettle();
      expect(
        container.read(nutritionImportControllerProvider).phase,
        NutritionImportPhase.mapping,
      );
      expect(docs(nutritionFoodsCollection), isEmpty);
      expect(docs(nutritionProfilesCollection), isEmpty);
      expect(backend.profileConsents, isEmpty);
    });
  });

  group('layout', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('mapping and preview fit at 320 px, scale $scale', (
        tester,
      ) async {
        await pump(tester, size: const Size(320, 900), textScale: scale);
        await pick(tester, errors);
        expect(tester.takeException(), isNull);
        await tap(tester, find.byKey(mealsImportConsentKey('nguoi a')));
        await tap(tester, find.byKey(mealsImportConsentKey('nguoi c')));
        await tap(tester, find.byKey(mealsImportNextKey));
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.byKey(mealsImportRunKey),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byKey(mealsImportRunKey), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the expanded window shows the flow', (tester) async {
      await pump(tester, size: expandedSize);
      await pick(tester, sample);
      expect(find.byKey(mealsImportNextKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('goldens', () {
    Future<void> golden(String name) => expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
    );

    testWidgets('mapping compact', (tester) async {
      await pump(tester, size: compactSize);
      await pick(tester, sample);
      await golden('nutrition_import_mapping_compact');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('preview compact', (tester) async {
      await pump(tester, size: compactSize);
      await pick(tester, errors);
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi a')));
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi c')));
      await tap(tester, find.byKey(mealsImportNextKey));
      await golden('nutrition_import_preview_compact');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('preview compact 200%', (tester) async {
      await pump(tester, size: compactSize, textScale: 2);
      await pick(tester, errors);
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi a')));
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi c')));
      await tap(tester, find.byKey(mealsImportNextKey));
      await golden('nutrition_import_preview_compact_200');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('preview medium', (tester) async {
      await pump(tester, size: const Size(768, 1024));
      await pick(tester, errors);
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi a')));
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi c')));
      await tap(tester, find.byKey(mealsImportNextKey));
      await golden('nutrition_import_preview_medium');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('preview expanded', (tester) async {
      await pump(tester, size: expandedSize);
      await pick(tester, errors);
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi a')));
      await tap(tester, find.byKey(mealsImportConsentKey('nguoi c')));
      await tap(tester, find.byKey(mealsImportNextKey));
      await golden('nutrition_import_preview_expanded');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  });
}
