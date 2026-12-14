import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionScope;
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/meal_add_sheet.dart';
import 'package:our_money/presentation/nutrition/meal_food_picker.dart';
import 'package:our_money/presentation/nutrition/meal_item_sheet.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_today_tab.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

const NutritionScope _scope = NutritionScope(
  householdId: testHouseholdId,
  uid: 'u1',
);

/// Monday 14 December 2026, 15:30 local.
final DateTime _now = DateTime(2026, 12, 14, 15, 30);
final CalendarDay _today = CalendarDay(2026, 12, 14);

NutritionProfile _person(String id, String name, {String? membershipId}) =>
    fixtures
        .profile(id: id, planStartOn: CalendarDay(2026, 12, 7))
        .copyWith(displayName: name, membershipId: membershipId);

List<NutritionFood> _foods() => [
  fixtures.food().copyWith(name: 'Cơm trắng', shortName: 'Cơm'),
  fixtures
      .food(id: 'f2', unit: 'quả', gramsPerUnit: 60)
      .copyWith(
        name: 'Trứng gà luộc',
        kcalPer100g: 155,
        proteinPer100g: 13,
        group: 'Đạm',
        favorite: true,
      ),
  fixtures
      .food(id: 'f3', unit: 'g', gramsPerUnit: 1)
      .copyWith(name: 'Rau muống xào tỏi', group: 'Rau'),
];

MealPlanItem _item(
  String id,
  String profileId,
  MealType meal,
  String foodId,
  double quantity, {
  ItemStatus status = ItemStatus.open,
  bool unplanned = false,
  CalendarDay? day,
}) => fixtures
    .item(
      id: id,
      profileId: profileId,
      occurredOn: day ?? _today,
      foodId: foodId,
      quantity: quantity,
      status: status,
      unplanned: unplanned,
    )
    .copyWith(meal: meal);

late MemoryNutritionServer _server;
late MemoryNutritionBackend _backend;

Map<String, Map<String, Object?>> _items() =>
    _server.documents(nutritionPlanItemsCollection);

Future<void> _pump(
  WidgetTester tester, {
  Size size = compactSize,
  double textScale = 1,
  HouseholdRole role = HouseholdRole.owner,
  String? membershipId = 'm1',
  List<MealPlanItem> extra = const [],
  String? view,
}) async {
  _server = MemoryNutritionServer();
  // Each write is a minute after the one before, so an update is later than
  // the document it changes.
  var clock = DateTime.utc(2026, 12, 14, 10);
  final backend = _backend = MemoryNutritionBackend(
    _server,
    clock: () => clock = clock.add(const Duration(minutes: 1)),
  );
  await backend.writer(_scope).write([
    ProfileChange.create(_person('p1', 'Người A', membershipId: 'm1')),
    ProfileChange.create(_person('p2', 'Người B')),
    for (final food in _foods()) FoodChange.create(food),
    PlanItemChange.create(
      _item(
        'i1',
        'p1',
        MealType.lunch,
        'f1',
        1.5,
        status: ItemStatus.eaten,
      ).copyWith(cooking: 'nấu', note: 'ít muối'),
    ),
    PlanItemChange.create(
      _item('i2', 'p2', MealType.lunch, 'f1', 1).copyWith(cooking: 'nấu'),
    ),
    PlanItemChange.create(
      _item('i3', 'p1', MealType.lunch, 'f2', 0.5, status: ItemStatus.skipped),
    ),
    PlanItemChange.create(
      _item(
        'i4',
        'p2',
        MealType.breakfast,
        'f2',
        2,
        status: ItemStatus.eaten,
        unplanned: true,
      ),
    ),
    PlanItemChange.create(
      _item(
        'i5',
        'p1',
        MealType.snack,
        'f2',
        1,
        day: CalendarDay(2026, 12, 15),
      ),
    ),
    for (final item in extra) PlanItemChange.create(item),
  ]);
  await pumpShell(
    tester,
    location: AppRoutes.meals,
    size: size,
    settle: false,
    textScale: textScale,
    clock: () => _now,
    households: FakeHouseholdRepository.owner(testHousehold(role: role)),
    overrides: [
      nutritionBackendProvider.overrideWithValue(backend),
      ledgerScopeProvider.overrideWithValue(
        LedgerScope(
          householdId: testHouseholdId,
          uid: 'u1',
          membershipId: membershipId ?? 'none',
        ),
      ),
      consentStateProvider.overrideWith(
        (ref) => Stream.value(acceptedConsent()),
      ),
    ],
  );
  await tester.pumpAndSettle();
  backend.setSettings(
    NutritionSettings(
      editedAt: DateTime.utc(2026, 12, 14),
      enabled: true,
      consentId: 'c1',
    ),
  );
  await tester.pumpAndSettle();
  if (view != null) {
    await tester.tap(find.byKey(ValueKey('meals-view-$view')));
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  final target = finder.first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Makes the window [size] again after a tall one built the lazy list.
Future<void> _shrink(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size * tester.view.devicePixelRatio;
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester, AppLocalizations l10n) async {
  await tester.tap(find.byTooltip(l10n.mealsItemSheetClose).last);
  await tester.pumpAndSettle();
}

Future<void> _expectGolden(String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  test('a typed quantity reads a thousands separator', () {
    expect(parseQuantityText('1.000'), 1000);
    expect(parseQuantityText('1,000'), 1000);
    expect(parseQuantityText('1,5'), 1.5);
    expect(parseQuantityText('0.500'), 0.5);
    expect(parseQuantityText('1.5'), 1.5);
    expect(parseQuantityText('0.250'), 0.25);
    expect(parseQuantityText('.500'), 0.5);
    expect(parseQuantityText('1.000.5'), isNull);
    expect(parseQuantityText('abc'), isNull);
  });

  group('status icon', () {
    testWidgets('cycles open, eaten, skipped, open and writes each', (
      tester,
    ) async {
      await _pump(tester, view: 'p1');
      // i3 starts skipped: skipped, open, eaten, skipped.
      await _tap(tester, find.byKey(mealsStatusKey('i3')));
      expect(_items()['i3']!['status'], 'open');
      await _tap(tester, find.byKey(mealsStatusKey('i3')));
      expect(_items()['i3']!['status'], 'eaten');
      await _tap(tester, find.byKey(mealsStatusKey('i3')));
      expect(_items()['i3']!['status'], 'skipped');
    });

    testWidgets('an unplanned item has no status button', (tester) async {
      await _pump(tester, view: 'p2');
      await _tap(tester, find.byKey(mealsStatusKey('i4')));
      expect(_items()['i4']!['status'], 'eaten');
    });

    testWidgets('a joined row opens the list of people', (tester) async {
      await _pump(tester, size: const Size(360, 2400));
      await _tap(tester, find.byKey(mealsStatusKey('i1')));
      expect(find.byKey(mealsPartsSheetKey), findsOneWidget);
      // Nothing changed yet.
      expect(_items()['i1']!['status'], 'eaten');
      expect(_items()['i2']!['status'], 'open');
      final icon = find.descendant(
        of: find.byKey(mealsPartKey('i2')),
        matching: find.byKey(mealsStatusKey('i2')),
      );
      await _tap(tester, icon);
      expect(_items()['i2']!['status'], 'eaten');
      expect(_items()['i1']!['status'], 'eaten');
    });
  });

  group('rights', () {
    testWidgets('a viewer changes only the items of the linked profile', (
      tester,
    ) async {
      await _pump(tester, role: HouseholdRole.viewer, view: 'p1');
      await _tap(tester, find.byKey(mealsStatusKey('i3')));
      expect(_items()['i3']!['status'], 'open');
      expect(find.text(vi.mealsItemOnlyOwn), findsNothing);
    });

    testWidgets('an item of another person is off with a note', (tester) async {
      await _pump(tester, role: HouseholdRole.viewer, view: 'p2');
      expect(find.text(vi.mealsItemOnlyOwn), findsWidgets);
      await _tap(tester, find.byKey(mealsStatusKey('i2')));
      expect(_items()['i2']!['status'], 'open');
      // A tap on the row opens nothing.
      await _tap(tester, find.byKey(mealsRowKey('i2')));
      expect(find.byKey(mealsItemSheetKey), findsNothing);
    });

    testWidgets('a viewer with no profile reads "Chỉ xem" and cannot add', (
      tester,
    ) async {
      await _pump(
        tester,
        role: HouseholdRole.viewer,
        membershipId: 'nobody',
        view: 'p1',
      );
      expect(find.text(vi.mealsItemViewOnly), findsWidgets);
      expect(find.text(vi.mealsItemOnlyOwn), findsNothing);
      expect(find.byKey(mealsAddButtonKey), findsNothing);
    });

    testWidgets('a viewer with a profile adds only an extra item for it', (
      tester,
    ) async {
      await _pump(tester, role: HouseholdRole.viewer);
      await _tap(tester, find.byKey(mealsAddButtonKey));
      expect(find.byKey(mealsAddSheetKey), findsOneWidget);
      // No mode control and no person to pick.
      expect(find.byKey(const ValueKey('meals-add-mode-plan')), findsNothing);
      expect(find.byKey(mealsAddPersonKey('p2')), findsNothing);
      await _tap(tester, find.byKey(mealsAddFoodKey));
      await _tap(tester, find.byKey(mealsPickerFoodKey('f1')));
      await _tap(tester, find.byKey(mealsAddSubmitKey));
      final created = _items().entries.where((e) => e.key.length > 2);
      expect(created, hasLength(1));
      expect(created.single.value['profile_id'], 'p1');
      expect(created.single.value['unplanned'], true);
    });

    testWidgets('a viewer opens S62 of an own item without text fields', (
      tester,
    ) async {
      await _pump(tester, role: HouseholdRole.viewer, view: 'p1');
      await _tap(tester, find.byKey(mealsRowKey('i3')));
      expect(find.byKey(mealsItemSheetKey), findsOneWidget);
      expect(find.byKey(mealsItemCookingKey), findsNothing);
      expect(find.byKey(mealsItemChangeFoodKey), findsNothing);
      expect(find.byKey(mealsItemDeleteKey), findsNothing);
    });
  });

  group('S62', () {
    testWidgets('status and quantity are saved when the sheet closes', (
      tester,
    ) async {
      await _pump(tester, view: 'p1');
      await _tap(tester, find.byKey(mealsRowKey('i3')));
      await _tap(tester, find.byKey(mealsItemStatusKey(ItemStatus.eaten)));
      await _tap(
        tester,
        find.byKey(const ValueKey('meals-item-quantity-more')),
      );
      // Nothing is written while the sheet is open.
      expect(_items()['i3']!['quantity'], 0.5);
      await _close(tester, vi);
      expect(_items()['i3']!['status'], 'eaten');
      expect(_items()['i3']!['quantity'], 1);
    });

    testWidgets('the quantity stops at both ends', (tester) async {
      await _pump(
        tester,
        size: const Size(360, 2400),
        view: 'p1',
        extra: [
          _item('big', 'p1', MealType.dinner, 'f1', 10000),
          _item('small', 'p1', MealType.dinner, 'f2', 0.5),
        ],
      );
      await _tap(tester, find.byKey(mealsRowKey('big')));
      await _tap(
        tester,
        find.byKey(const ValueKey('meals-item-quantity-more')),
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('meals-item-quantity-field')),
            )
            .controller!
            .text,
        '10000',
      );
      await _close(tester, vi);
      await _tap(tester, find.byKey(mealsRowKey('small')));
      await _tap(
        tester,
        find.byKey(const ValueKey('meals-item-quantity-less')),
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('meals-item-quantity-field')),
            )
            .controller!
            .text,
        '0.5'.replaceAll('.', ','),
      );
      await _close(tester, vi);
      expect(_items()['big']!['quantity'], 10000);
      expect(_items()['small']!['quantity'], 0.5);
    });

    testWidgets('a typed quantity out of range shows an error', (tester) async {
      await _pump(tester, view: 'p1');
      await _tap(tester, find.byKey(mealsRowKey('i3')));
      await tester.enterText(
        find.byKey(const ValueKey('meals-item-quantity-field')),
        '20000',
      );
      await tester.pumpAndSettle();
      expect(find.text(vi.mealsItemQuantityError), findsOneWidget);
      await _close(tester, vi);
      expect(_items()['i3']!['quantity'], 0.5);
    });

    testWidgets('the sheet says what the quantity comes to', (tester) async {
      await _pump(tester, view: 'p1');
      await _tap(tester, find.byKey(mealsRowKey('i1')));
      // 1.5 bát of 150 g at 200 kcal and 10 g protein per 100 g.
      expect(find.text('≈ 225 g · 450 kcal · 23 g protein'), findsOneWidget);
    });

    testWidgets('cooking and note are saved; an unplanned item has no status', (
      tester,
    ) async {
      await _pump(tester, view: 'p2');
      await _tap(tester, find.byKey(mealsRowKey('i4')));
      expect(find.byKey(mealsItemStatusKey(ItemStatus.eaten)), findsNothing);
      await tester.enterText(find.byKey(mealsItemCookingKey), 'chiên');
      await tester.enterText(find.byKey(mealsItemNoteKey), 'ít dầu');
      await _close(tester, vi);
      expect(_items()['i4']!['cooking'], 'chiên');
      expect(_items()['i4']!['note'], 'ít dầu');
      expect(_items()['i4']!['status'], 'eaten');
    });

    testWidgets('another food is chosen from the picker', (tester) async {
      await _pump(tester, view: 'p1');
      await _tap(tester, find.byKey(mealsRowKey('i3')));
      await _tap(tester, find.byKey(mealsItemChangeFoodKey));
      await _tap(tester, find.byKey(mealsPickerFoodKey('f1')));
      await _close(tester, vi);
      expect(_items()['i3']!['food_id'], 'f1');
    });

    testWidgets('clearing cooking and note removes them', (tester) async {
      await _pump(tester, view: 'p1');
      expect(_items()['i1']!['cooking'], 'nấu');
      expect(_items()['i1']!['note'], 'ít muối');
      await _tap(tester, find.byKey(mealsRowKey('i1')));
      await tester.enterText(find.byKey(mealsItemCookingKey), '');
      await tester.enterText(find.byKey(mealsItemNoteKey), '');
      await _close(tester, vi);
      expect(_items()['i1']!['cooking'], isNull);
      expect(_items()['i1']!['note'], isNull);
    });

    testWidgets('a food with another unit starts at its own quantity', (
      tester,
    ) async {
      await _pump(tester, view: 'p1');
      // i3 is 0.5 quả; Rau muống is in grams.
      await _tap(tester, find.byKey(mealsRowKey('i3')));
      await _tap(tester, find.byKey(mealsItemChangeFoodKey));
      await _tap(tester, find.byKey(mealsPickerFoodKey('f3')));
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('meals-item-quantity-field')),
            )
            .controller!
            .text,
        '1',
      );
      await _close(tester, vi);
      expect(_items()['i3']!['food_id'], 'f3');
      expect(_items()['i3']!['quantity'], 1);
    });

    testWidgets(
      'a write made offline shows the pending pill on the row and S62',
      (tester) async {
        await _pump(tester, view: 'p1');
        expect(find.text(vi.bookPendingSync), findsNothing);
        _backend.setOnline(online: false);
        await tester.pumpAndSettle();
        await _tap(tester, find.byKey(mealsStatusKey('i3')));
        expect(_items()['i3']!['status'], 'skipped');
        expect(find.text(vi.bookPendingSync), findsOneWidget);
        await _tap(tester, find.byKey(mealsRowKey('i3')));
        expect(
          find.descendant(
            of: find.byKey(mealsItemSheetKey),
            matching: find.text(vi.bookPendingSync),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('delete has a 5 second undo', (tester) async {
      await _pump(tester, view: 'p1');
      await _tap(tester, find.byKey(mealsRowKey('i3')));
      await _tap(tester, find.byKey(mealsItemDeleteKey));
      expect(_items()['i3']!['deleted_at'], isNotNull);
      expect(find.text(vi.mealsItemDeleted), findsOneWidget);
      final bar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(bar.duration, const Duration(seconds: 5));
      await tester.tap(find.text(vi.mealsFoodUndo));
      await tester.pumpAndSettle();
      expect(_items()['i3']!['deleted_at'], isNull);
    });

    testWidgets('a viewer deletes only an unplanned item of their own', (
      tester,
    ) async {
      await _pump(
        tester,
        role: HouseholdRole.viewer,
        view: 'p1',
        extra: [
          _item(
            'mine',
            'p1',
            MealType.snack,
            'f1',
            1,
            status: ItemStatus.eaten,
            unplanned: true,
          ),
        ],
      );
      await _tap(tester, find.byKey(mealsRowKey('mine')));
      expect(find.byKey(mealsItemDeleteKey), findsOneWidget);
    });
  });

  group('S63', () {
    testWidgets('Thêm writes an unplanned, eaten, manual item', (tester) async {
      await _pump(tester, view: 'p1');
      await _tap(tester, find.byKey(mealsAddButtonKey));
      await _tap(tester, find.byKey(mealsAddMealKey(MealType.dinner)));
      await _tap(tester, find.byKey(mealsAddFoodKey));
      await _tap(tester, find.byKey(mealsPickerFoodKey('f1')));
      await _tap(tester, find.byKey(const ValueKey('meals-add-quantity-more')));
      await _tap(tester, find.byKey(mealsAddSubmitKey));
      expect(find.byKey(mealsAddSheetKey), findsNothing);
      final created = _items().entries.where((e) => e.key.length > 2);
      expect(created, hasLength(1));
      final doc = created.single.value;
      expect(doc['profile_id'], 'p1');
      expect(doc['unplanned'], true);
      expect(doc['status'], 'eaten');
      expect(doc['origin'], 'manual');
      expect(doc['meal'], 'dinner');
      expect(doc['occurred_on'], '2026-12-14');
      // One bát is the default; one step up.
      expect(doc['quantity'], 1.5);
    });

    testWidgets('Thêm stays off until a food is chosen', (tester) async {
      await _pump(tester, view: 'p1');
      await _tap(tester, find.byKey(mealsAddButtonKey));
      expect(
        tester.widget<FilledButton>(find.byKey(mealsAddSubmitKey)).onPressed,
        isNull,
      );
    });

    testWidgets('in Cả nhà the person is picked', (tester) async {
      await _pump(tester);
      await _tap(tester, find.byKey(mealsAddButtonKey));
      await _tap(tester, find.byKey(mealsAddPersonKey('p2')));
      await _tap(tester, find.byKey(mealsAddFoodKey));
      await _tap(tester, find.byKey(mealsPickerFoodKey('f2')));
      await _tap(tester, find.byKey(mealsAddSubmitKey));
      final created = _items().entries.where((e) => e.key.length > 2);
      expect(created.single.value['profile_id'], 'p2');
    });

    testWidgets('Thêm vào thực đơn writes people times foods open items', (
      tester,
    ) async {
      await _pump(tester);
      await _tap(tester, find.byKey(mealsAddButtonKey));
      await _tap(tester, find.byKey(const ValueKey('meals-add-mode-plan')));
      await _tap(tester, find.byKey(mealsAddMealKey(MealType.breakfast)));
      await _tap(tester, find.byKey(mealsAddLineFoodKey(0)));
      await _tap(tester, find.byKey(mealsPickerFoodKey('f1')));
      await _tap(tester, find.byKey(mealsAddMoreKey));
      await _tap(tester, find.byKey(mealsAddLineFoodKey(1)));
      await _tap(tester, find.byKey(mealsPickerFoodKey('f2')));
      await _tap(tester, find.byKey(mealsAddPlanSubmitKey));
      expect(find.byKey(mealsAddSheetKey), findsNothing);
      final created = [
        for (final entry in _items().entries)
          if (entry.key.length > 2) entry.value,
      ];
      expect(created, hasLength(4));
      for (final doc in created) {
        expect(doc['status'], 'open');
        expect(doc['unplanned'], false);
        expect(doc['meal'], 'breakfast');
        expect(doc['occurred_on'], '2026-12-14');
      }
      expect({for (final doc in created) doc['profile_id']}, {'p1', 'p2'});
      expect({for (final doc in created) doc['food_id']}, {'f1', 'f2'});
    });

    testWidgets('the plan needs a person and a food', (tester) async {
      await _pump(tester);
      await _tap(tester, find.byKey(mealsAddButtonKey));
      await _tap(tester, find.byKey(const ValueKey('meals-add-mode-plan')));
      FilledButton submit() =>
          tester.widget<FilledButton>(find.byKey(mealsAddPlanSubmitKey));
      expect(submit().onPressed, isNull);
      await _tap(tester, find.byKey(mealsAddLineFoodKey(0)));
      await _tap(tester, find.byKey(mealsPickerFoodKey('f1')));
      expect(submit().onPressed, isNotNull);
      await _tap(tester, find.byKey(mealsAddPlanPersonKey('p1')));
      await _tap(tester, find.byKey(mealsAddPlanPersonKey('p2')));
      expect(submit().onPressed, isNull);
    });

    testWidgets('the picker finds without diacritics, favorites first', (
      tester,
    ) async {
      await _pump(tester, view: 'p1');
      await _tap(tester, find.byKey(mealsAddButtonKey));
      await _tap(tester, find.byKey(mealsAddFoodKey));
      expect(find.text('★ ${vi.mealsPickerFavorites}'), findsOneWidget);
      await tester.enterText(find.byKey(mealsPickerSearchKey), 'rau muong');
      await tester.pumpAndSettle();
      expect(find.byKey(mealsPickerFoodKey('f3')), findsOneWidget);
      expect(find.byKey(mealsPickerFoodKey('f1')), findsNothing);
      await tester.enterText(find.byKey(mealsPickerSearchKey), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text(vi.mealsPickerEmpty), findsOneWidget);
      expect(find.byKey(mealsPickerNewKey), findsOneWidget);
    });

    testWidgets('"Chép từ ngày khác" copies the day before, as open items', (
      tester,
    ) async {
      await _pump(tester);
      await _tap(tester, find.byKey(mealsDayNextKey));
      await _tap(tester, find.byKey(mealsAddButtonKey));
      await _tap(tester, find.byKey(const ValueKey('meals-add-mode-plan')));
      await _tap(tester, find.byKey(mealsAddCopyKey));
      expect(find.byKey(mealsCopySheetKey), findsOneWidget);
      await _tap(tester, find.byKey(mealsCopySubmitKey));
      // i1, i2 and i3 are planned; the unplanned i4 is not copied.
      expect(find.byKey(mealsAddSheetKey), findsNothing);
      expect(find.text(vi.mealsCopyDone(3)), findsOneWidget);
      final copies = [
        for (final entry in _items().entries)
          if (entry.key.length > 2) entry.value,
      ];
      expect(copies, hasLength(3));
      for (final doc in copies) {
        expect(doc['status'], 'open');
        expect(doc['occurred_on'], '2026-12-15');
      }
    });

    testWidgets('a day with nothing to copy says so and writes nothing', (
      tester,
    ) async {
      await _pump(tester);
      await _tap(tester, find.byKey(mealsAddButtonKey));
      await _tap(tester, find.byKey(const ValueKey('meals-add-mode-plan')));
      await _tap(tester, find.byKey(mealsAddCopyKey));
      await _tap(tester, find.byKey(mealsCopySubmitKey));
      expect(find.text(vi.mealsCopyNothing), findsOneWidget);
      expect(_items(), hasLength(5));
    });
  });

  group('layout', () {
    for (final scale in [1.0, 2.0]) {
      for (final width in [320.0, 360.0]) {
        testWidgets('S62, S63 and the people list at $width px, text $scale', (
          tester,
        ) async {
          await _pump(
            tester,
            size: Size(width, 3000),
            textScale: scale,
            view: 'p1',
          );
          await _tap(tester, find.byKey(mealsRowKey('i1')));
          await _shrink(tester, Size(width, 800));
          expect(tester.takeException(), isNull);
          await _close(tester, vi);
          await _tap(tester, find.byKey(mealsAddButtonKey));
          expect(tester.takeException(), isNull);
          await _tap(tester, find.byKey(const ValueKey('meals-add-mode-plan')));
          expect(tester.takeException(), isNull);
          await _tap(tester, find.byKey(mealsAddMoreKey));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('goldens', () {
    for (final scale in [1.0, 2.0]) {
      final suffix = scale == 1 ? '' : '_200';
      testWidgets('item sheet compact$suffix', (tester) async {
        await _pump(
          tester,
          size: const Size(360, 3000),
          textScale: scale,
          view: 'p1',
        );
        await _tap(tester, find.byKey(mealsRowKey('i1')));
        await _shrink(tester, compactSize);
        await _expectGolden('meals_item_sheet_compact$suffix');
      }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
    }

    testWidgets('add sheet compact', (tester) async {
      await _pump(tester, view: 'p1');
      await _tap(tester, find.byKey(mealsAddButtonKey));
      await _tap(tester, find.byKey(const ValueKey('meals-add-mode-plan')));
      await _expectGolden('meals_add_sheet_compact');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('add dialog expanded', (tester) async {
      await _pump(tester, size: expandedSize, view: 'p1');
      await _tap(tester, find.byKey(mealsAddButtonKey));
      await _expectGolden('meals_add_dialog_expanded');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  });
}
