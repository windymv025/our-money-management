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
import 'package:our_money/domain/nutrition/food_rules.dart' show FoodSort;
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/nutrition_food_form_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_foods_screen.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

/// A tall window, so the whole form is on screen and nothing needs a scroll.
const Size _tall = Size(420, 3000);

const NutritionScope _scope = NutritionScope(
  householdId: testHouseholdId,
  uid: 'u1',
);

NutritionFood _food(
  String id,
  String name, {
  String unit = 'bát',
  double grams = 150,
  double kcal = 174,
  double protein = 3,
  String group = 'Tinh bột',
  bool favorite = false,
}) => fixtures
    .food(id: id, unit: unit, gramsPerUnit: grams)
    .copyWith(
      name: name,
      kcalPer100g: kcal,
      proteinPer100g: protein,
      group: group,
      favorite: favorite,
    );

void main() {
  late AppLocalizations vi;
  late MemoryNutritionBackend backend;
  late GoRouter router;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<void> pump(
    WidgetTester tester, {
    String location = '/household',
    HouseholdRole role = HouseholdRole.owner,
    bool writeLocked = false,
    Size size = _tall,
    double textScale = 1,
    List<NutritionFood> seed = const [],
  }) async {
    backend = MemoryNutritionBackend(MemoryNutritionServer());
    for (final food in seed) {
      await backend.writer(_scope).write([FoodChange.create(food)]);
    }
    router = await pumpShell(
      tester,
      location: location,
      size: size,
      textScale: textScale,
      settle: false,
      households: FakeHouseholdRepository.owner(
        testHousehold(role: role, writeLocked: writeLocked),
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

  Map<String, Map<String, Object?>> stored() =>
      backend.server.documents(nutritionFoodsCollection);

  Future<void> fill(WidgetTester tester, String name, String text) async {
    await tester.enterText(find.byKey(mealsFoodFieldKey(name)), text);
    await tester.pump();
  }

  Future<void> fillValid(
    WidgetTester tester, {
    String name = 'Cơm trắng',
    String unit = 'bát',
    String kcal = '174',
  }) async {
    await fill(tester, 'name', name);
    await fill(tester, 'unit', unit);
    if (unit != 'g') await fill(tester, 'grams', '150');
    await fill(tester, 'kcal', kcal);
    await fill(tester, 'protein', '3');
    await fill(tester, 'carb', '40');
    await fill(tester, 'fat', '0.3');
  }

  Future<void> save(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(mealsFoodSaveKey));
    await tester.tap(find.byKey(mealsFoodSaveKey));
    await tester.pumpAndSettle();
  }

  Future<void> showList(WidgetTester tester) async {
    router.go(AppRoutes.mealsFoods);
    await tester.pumpAndSettle();
  }

  group('the list', () {
    testWidgets('with no food it shows the empty state and both buttons', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsFoods);
      expect(find.byKey(mealsFoodsEmptyKey), findsOneWidget);
      expect(find.byKey(mealsFoodsEmptyAddKey), findsOneWidget);
      expect(find.byKey(mealsFoodsEmptyImportKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a viewer reads the empty state with no buttons', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        role: HouseholdRole.viewer,
      );
      expect(find.byKey(mealsFoodsEmptyKey), findsOneWidget);
      expect(find.byKey(mealsFoodsEmptyAddKey), findsNothing);
      expect(find.byKey(mealsFoodsEmptyImportKey), findsNothing);
      expect(find.byKey(mealsFoodsAddKey), findsNothing);
    });

    testWidgets('shows each food with its summary line', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        seed: [
          _food('a', 'Cơm trắng'),
          _food('b', 'Muối', unit: 'g', grams: 1, kcal: 0, protein: 0),
        ],
      );
      expect(find.byKey(mealsFoodRowKey('a')), findsOneWidget);
      expect(
        find.text(vi.mealsFoodSummary('bát', '150', '174', '3')),
        findsOneWidget,
      );
      expect(find.text(vi.mealsFoodSummaryGram('0', '0')), findsOneWidget);
    });

    testWidgets('the search ignores case and diacritics', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        seed: [_food('a', 'Cà phê sữa'), _food('b', 'Cơm trắng')],
      );
      await tester.enterText(find.byKey(mealsFoodsSearchKey), 'CA PHE');
      await tester.pumpAndSettle();
      expect(find.byKey(mealsFoodRowKey('a')), findsOneWidget);
      expect(find.byKey(mealsFoodRowKey('b')), findsNothing);

      await tester.enterText(find.byKey(mealsFoodsSearchKey), 'xyz');
      await tester.pumpAndSettle();
      expect(find.byKey(mealsFoodsNoMatchKey), findsOneWidget);
    });

    testWidgets('group chips and the favorites chip filter', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        seed: [
          _food('a', 'Cà phê sữa', group: 'Đồ uống', favorite: true),
          _food('b', 'Cơm trắng'),
          _food('c', 'Trà', group: 'Đồ uống'),
        ],
      );
      await tester.tap(find.byKey(mealsFoodsGroupKey('Đồ uống')));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsFoodRowKey('a')), findsOneWidget);
      expect(find.byKey(mealsFoodRowKey('c')), findsOneWidget);
      expect(find.byKey(mealsFoodRowKey('b')), findsNothing);

      await tester.tap(find.byKey(mealsFoodsFavoritesKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsFoodRowKey('a')), findsOneWidget);
      expect(find.byKey(mealsFoodRowKey('c')), findsNothing);

      await tester.tap(find.byKey(mealsFoodsAllGroupsKey));
      await tester.tap(find.byKey(mealsFoodsFavoritesKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsFoodRowKey('b')), findsOneWidget);
    });

    testWidgets('the group filter is dropped when its last food leaves', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        seed: [
          _food('a', 'Cà phê sữa', group: 'Đồ uống'),
          _food('b', 'Cơm trắng'),
        ],
      );
      await tester.tap(find.byKey(mealsFoodsGroupKey('Đồ uống')));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsFoodRowKey('b')), findsNothing);
      await backend.writer(_scope).write([
        FoodChange.delete(
          _food(
            'a',
            'Cà phê sữa',
            group: 'Đồ uống',
          ).copyWith(editedAt: DateTime.now()),
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.byKey(mealsFoodRowKey('b')), findsOneWidget);
      expect(find.byKey(mealsFoodsNoMatchKey), findsNothing);
    });

    testWidgets('a viewer reads the list with no add and no edit', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        role: HouseholdRole.viewer,
        seed: [_food('a', 'Cơm trắng')],
      );
      expect(find.byKey(mealsFoodRowKey('a')), findsOneWidget);
      expect(find.byKey(mealsFoodsAddKey), findsNothing);
      await tester.tap(find.byKey(mealsFoodRowKey('a')));
      await tester.pumpAndSettle();
      expect(currentPath(router), AppRoutes.mealsFoods);
    });

    testWidgets('a locked recorder has no add, edit or restore', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        role: HouseholdRole.editor,
        writeLocked: true,
        seed: [_food('a', 'Cơm trắng')],
      );
      expect(find.byKey(mealsFoodsAddKey), findsNothing);
      await tester.tap(find.byKey(mealsFoodRowKey('a')));
      await tester.pumpAndSettle();
      expect(currentPath(router), AppRoutes.mealsFoods);
    });

    testWidgets('a tap on a row opens the form of that food', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        seed: [_food('a', 'Cơm trắng')],
      );
      await tester.tap(find.byKey(mealsFoodRowKey('a')));
      await tester.pumpAndSettle();
      expect(currentPath(router), mealsFoodRoute('a'));
      expect(find.byType(NutritionFoodFormScreen), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(mealsFoodFieldKey('name')))
            .controller!
            .text,
        'Cơm trắng',
      );
    });

    testWidgets('the expanded window shows a table with sortable columns', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        size: expandedSize,
        seed: [
          _food('a', 'An', kcal: 300),
          _food('b', 'Bình', kcal: 100),
          _food('c', 'Cúc', kcal: 200),
        ],
      );
      expect(find.byKey(mealsFoodsTableKey), findsOneWidget);
      double top(String id) =>
          tester.getTopLeft(find.byKey(mealsFoodRowKey(id))).dy;
      expect(top('a') < top('b') && top('b') < top('c'), isTrue);

      await tester.tap(find.byKey(mealsFoodsSortKey(FoodSort.kcal)));
      await tester.pumpAndSettle();
      expect(top('b') < top('c') && top('c') < top('a'), isTrue);

      await tester.tap(find.byKey(mealsFoodsSortKey(FoodSort.kcal)));
      await tester.pumpAndSettle();
      expect(top('a') < top('c') && top('c') < top('b'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('nothing overflows at 200% text on a narrow window', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        size: const Size(320, 800),
        textScale: 2,
        seed: [
          _food('a', 'Cà phê sữa đá với rất nhiều đường', favorite: true),
          _food('b', 'Cơm trắng', group: ''),
        ],
      );
      expect(find.byKey(mealsFoodRowKey('a')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the form', () {
    testWidgets('creating a food shows it in the list at once', (tester) async {
      await pump(tester, location: AppRoutes.mealsNewFood);
      await fillValid(tester);
      expect(find.byKey(mealsFoodPortionPreviewKey), findsOneWidget);
      await save(tester);

      expect(stored(), hasLength(1));
      expect(stored().values.single['name'], 'Cơm trắng');
      expect(find.byType(NutritionFoodFormScreen), findsNothing);
      await showList(tester);
      expect(
        find.text(vi.mealsFoodSummary('bát', '150', '174', '3')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the unit g hides the grams and stores 1', (tester) async {
      await pump(tester, location: AppRoutes.mealsNewFood);
      expect(find.byKey(mealsFoodFieldKey('grams')), findsOneWidget);
      await fillValid(tester, name: 'Muối', unit: 'g');
      expect(find.byKey(mealsFoodFieldKey('grams')), findsNothing);
      await save(tester);
      expect(stored().values.single['grams_per_unit'], 1);
      await showList(tester);
      expect(find.text(vi.mealsFoodSummaryGram('174', '3')), findsOneWidget);
    });

    testWidgets('a duplicate name shows an error and writes nothing', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsNewFood,
        seed: [_food('a', 'Cơm trắng')],
      );
      await fillValid(tester, name: ' cơm  TRẮNG ');
      expect(find.byKey(mealsFoodErrorKey('name')), findsOneWidget);
      expect(find.text(vi.mealsFoodErrorNameTaken), findsOneWidget);
      await save(tester);
      expect(stored(), hasLength(1));
      expect(currentPath(router), AppRoutes.mealsNewFood);
    });

    testWidgets('a number out of range shows an error and writes nothing', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewFood);
      await fillValid(tester, kcal: '1000');
      expect(find.byKey(mealsFoodErrorKey('kcal')), findsOneWidget);
      await save(tester);
      expect(find.byKey(mealsFoodErrorKey('kcal')), findsOneWidget);
      expect(stored(), isEmpty);
    });

    testWidgets('empty fields are reported once a save is tried', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewFood);
      expect(find.byKey(mealsFoodErrorKey('name')), findsNothing);
      await save(tester);
      expect(find.byKey(mealsFoodErrorKey('name')), findsOneWidget);
      expect(find.byKey(mealsFoodErrorKey('unit')), findsOneWidget);
      expect(find.byKey(mealsFoodErrorKey('kcal')), findsOneWidget);
      expect(stored(), isEmpty);
    });

    testWidgets('a unit chip fills the unit field', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsNewFood,
        seed: [_food('a', 'Cơm trắng')],
      );
      await tester.tap(find.byKey(mealsFoodUnitChipKey('bát')));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(mealsFoodFieldKey('unit')))
            .controller!
            .text,
        'bát',
      );
    });

    testWidgets('every optional field is saved and read back on edit', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewFood);
      await fillValid(tester);
      await fill(tester, 'short-name', 'Cơm');
      await fill(tester, 'group', 'Tinh bột');
      await fill(tester, 'portion', '200');
      await fill(tester, 'note', 'Gạo ST25');
      await tester.ensureVisible(find.byKey(mealsFoodFavoriteKey));
      await tester.tap(find.byKey(mealsFoodFavoriteKey));
      await tester.tap(find.byKey(mealsFoodShoppingKey('ready_made')));
      await tester.pump();
      await save(tester);
      final doc = stored().values.single;
      expect(doc['short_name'], 'Cơm');
      expect(doc['group'], 'Tinh bột');
      expect(doc['portion_g'], 200);
      expect(doc['note'], 'Gạo ST25');
      expect(doc['favorite'], true);
      expect(doc['shopping'], 'ready_made');

      // Editing one number leaves the others as they were.
      final id = stored().keys.single;
      router.go(mealsFoodRoute(id));
      await tester.pumpAndSettle();
      await fill(tester, 'kcal', '130');
      await save(tester);
      final edited = stored()[id]!;
      expect(edited['kcal_per_100g'], 130);
      expect(edited['short_name'], 'Cơm');
      expect(edited['portion_g'], 200);
      expect(edited['note'], 'Gạo ST25');
      expect(edited['favorite'], true);
      expect(edited['shopping'], 'ready_made');
    });

    testWidgets('editing saves the change', (tester) async {
      await pump(
        tester,
        location: mealsFoodRoute('a'),
        seed: [_food('a', 'Cơm trắng')],
      );
      await fill(tester, 'kcal', '130');
      await save(tester);
      expect(stored()['a']!['kcal_per_100g'], 130);
      expect(find.byType(NutritionFoodFormScreen), findsNothing);
    });

    testWidgets('offline the new food shows at once with a pending pill', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewFood);
      backend.setOnline(online: false);
      await fillValid(tester);
      await save(tester);
      await showList(tester);
      expect(find.text(vi.bookPendingSync), findsOneWidget);
      expect(stored(), isEmpty);
      backend.setOnline(online: true);
      await tester.pumpAndSettle();
      expect(stored(), hasLength(1));
      expect(find.text(vi.bookPendingSync), findsNothing);
    });

    testWidgets('back with a change asks first', (tester) async {
      await pump(tester, location: AppRoutes.mealsNewFood);
      await fill(tester, 'name', 'Cơm');
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).last,
      );
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(find.text(vi.discardChangesTitle), findsOneWidget);
      await tester.tap(find.text(vi.discardChangesKeepEditing));
      await tester.pumpAndSettle();
      expect(currentPath(router), AppRoutes.mealsNewFood);
    });

    testWidgets('a food that is gone says so', (tester) async {
      await pump(tester, location: mealsFoodRoute('nope'));
      expect(find.byKey(mealsFoodGoneKey), findsOneWidget);
    });

    testWidgets('a viewer cannot save or delete', (tester) async {
      await pump(
        tester,
        location: mealsFoodRoute('a'),
        role: HouseholdRole.viewer,
        seed: [_food('a', 'Cơm trắng')],
      );
      expect(
        tester.widget<FilledButton>(find.byKey(mealsFoodSaveKey)).onPressed,
        isNull,
      );
      expect(find.byKey(mealsFoodDeleteKey), findsNothing);
      expect(
        tester.widget<TextField>(find.byKey(mealsFoodFieldKey('name'))).enabled,
        isFalse,
      );
    });

    testWidgets('the form does not overflow at 200% on a narrow window', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsNewFood,
        size: const Size(320, 4000),
        textScale: 2,
      );
      await fillValid(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('delete and restore', () {
    testWidgets('delete asks first, then Undo brings the food back', (
      tester,
    ) async {
      await pump(
        tester,
        location: mealsFoodRoute('a'),
        seed: [_food('a', 'Cơm trắng')],
      );
      await tester.ensureVisible(find.byKey(mealsFoodDeleteKey));
      await tester.tap(find.byKey(mealsFoodDeleteKey));
      await tester.pumpAndSettle();
      expect(stored()['a']!['deleted_at'], isNull);

      await tester.tap(find.byKey(mealsFoodDeleteConfirmKey));
      await tester.pumpAndSettle();
      expect(stored()['a']!['deleted_at'], isNotNull);
      expect(find.text(vi.mealsFoodDeleted), findsOneWidget);

      await tester.tap(find.text(vi.mealsFoodUndo));
      await tester.pumpAndSettle();
      expect(stored()['a']!['deleted_at'], isNull);
    });

    testWidgets('a deleted food is listed to restore, with the days left', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        seed: [_food('a', 'Cơm trắng'), _food('b', 'Phở')],
      );
      expect(find.byKey(mealsFoodsDeletedKey), findsNothing);
      await backend.writer(_scope).write([
        FoodChange.delete(_food('b', 'Phở').copyWith(editedAt: DateTime.now())),
      ]);
      await tester.pumpAndSettle();
      expect(find.byKey(mealsFoodsDeletedKey), findsOneWidget);
      expect(find.byKey(mealsFoodRowKey('b')), findsNothing);

      await tester.tap(find.byKey(mealsFoodRestoreKey('b')));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsFoodsDeletedKey), findsNothing);
      expect(stored()['b']!['deleted_at'], isNull);
      expect(find.byKey(mealsFoodRowKey('b')), findsOneWidget);
    });

    testWidgets('a restore is refused while a live food has the name', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        seed: [_food('a', 'Cơm trắng'), _food('b', 'Phở')],
      );
      await backend.writer(_scope).write([
        FoodChange.delete(_food('b', 'Phở').copyWith(editedAt: DateTime.now())),
        FoodChange.create(_food('c', ' phở ')),
      ]);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(mealsFoodRestoreKey('b')));
      await tester.pumpAndSettle();
      expect(stored()['b']!['deleted_at'], isNotNull);
      expect(find.byKey(mealsFoodsDeletedKey), findsOneWidget);
    });

    testWidgets('a viewer does not see the deleted foods', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsFoods,
        role: HouseholdRole.viewer,
        seed: [_food('a', 'Cơm trắng'), _food('b', 'Phở')],
      );
      await backend.writer(_scope).write([
        FoodChange.delete(_food('b', 'Phở').copyWith(editedAt: DateTime.now())),
      ]);
      await tester.pumpAndSettle();
      expect(find.byKey(mealsFoodsDeletedKey), findsNothing);
    });
  });
}
