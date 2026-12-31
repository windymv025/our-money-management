import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionScope;
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/meal_sheet_common.dart'
    show MealStatusButton;
import 'package:our_money/presentation/nutrition/nutrition_personal_tab.dart'
    show mealsPersonRoute;
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_shopping_tab.dart'
    show mealsShoppingRangeKey;
import 'package:our_money/presentation/nutrition/nutrition_today_tab.dart';
import 'package:our_money/presentation/nutrition/nutrition_week_table_card.dart'
    show mealsWeekKey;
import 'package:our_money/presentation/nutrition/weight_chart.dart'
    show mealsWeightTableKey, mealsWeightToggleKey;
import 'package:our_money/presentation/shell/window_class.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart' show testHouseholdId;
import '../../support/shell_harness.dart';

const NutritionScope _scope = NutritionScope(
  householdId: testHouseholdId,
  uid: 'u1',
);

/// Monday 14 December 2026, 15:30 local.
final DateTime _now = DateTime(2026, 12, 14, 15, 30);
final CalendarDay _today = CalendarDay(2026, 12, 14);

/// The sizes of Story 23.5: a narrow phone at 200% text, the folded and the
/// open Galaxy Fold, an iPad both ways, a desktop window, and a phone turned
/// on its side.
const List<({String name, Size size, double scale, WindowClass window})>
_sizes = [
  (
    name: '320 px, text 200%',
    size: Size(320, 640),
    scale: 2,
    window: WindowClass.compact,
  ),
  (
    name: '280 dp (Fold folded)',
    size: Size(280, 653),
    scale: 1,
    window: WindowClass.compact,
  ),
  (
    name: '673 dp (Fold open)',
    size: Size(673, 841),
    scale: 1,
    window: WindowClass.medium,
  ),
  (
    name: '768 x 1024 (iPad portrait)',
    size: Size(768, 1024),
    scale: 1,
    window: WindowClass.medium,
  ),
  (
    name: '1024 x 768 (iPad landscape)',
    size: Size(1024, 768),
    scale: 1,
    window: WindowClass.expanded,
  ),
  (
    name: '1280 x 800',
    size: Size(1280, 800),
    scale: 1,
    window: WindowClass.expanded,
  ),
  (
    name: '800 x 360 (phone on its side)',
    size: Size(800, 360),
    scale: 1,
    window: WindowClass.medium,
  ),
];

Future<void> _seed(MemoryNutritionBackend backend) async {
  final start = CalendarDay(2026, 12, 7);
  MealPlanItem item(String id, String profile, MealType meal, String food) =>
      fixtures
          .item(
            id: id,
            profileId: profile,
            occurredOn: _today,
            foodId: food,
            quantity: 1.5,
          )
          .copyWith(meal: meal);
  await backend.writer(_scope).write([
    ProfileChange.create(
      fixtures
          .profile(planStartOn: start)
          .copyWith(displayName: 'Người A', membershipId: 'm1'),
    ),
    ProfileChange.create(
      fixtures
          .profile(id: 'p2', planStartOn: start)
          .copyWith(displayName: 'Người B'),
    ),
    FoodChange.create(
      fixtures.food().copyWith(name: 'Cơm trắng', shortName: 'Cơm'),
    ),
    FoodChange.create(
      fixtures
          .food(id: 'f2', unit: 'quả', gramsPerUnit: 60)
          .copyWith(name: 'Trứng gà luộc', kcalPer100g: 155),
    ),
    for (final meal in MealType.values) ...[
      PlanItemChange.create(item('a-${meal.name}', 'p1', meal, 'f1')),
      PlanItemChange.create(item('b-${meal.name}', 'p2', meal, 'f2')),
    ],
    for (var n = 0; n < 4; n++) ...[
      WeightChange.create(
        WeightEntry(
          id: 'w$n',
          profileId: 'p1',
          occurredOn: start.addDays(n * 7),
          weightKg: 65 - n * 0.7,
          editedAt: DateTime.utc(2026, 12, 14),
        ),
      ),
    ],
  ]);
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  String location, {
  required Size size,
  double textScale = 1,
  String? reason,
}) async {
  final backend = MemoryNutritionBackend(MemoryNutritionServer());
  await _seed(backend);
  await pumpShell(
    tester,
    location: location,
    size: size,
    settle: false,
    textScale: textScale,
    clock: () => _now,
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
  await tester.pump();
  backend.setSettings(
    NutritionSettings(
      editedAt: DateTime.utc(2026, 12, 14),
      enabled: true,
      consentId: 'c1',
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: reason);
  return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
}

void main() {
  final routes = <String, String>{
    'hub card': AppRoutes.household,
    'S61 Hôm nay': AppRoutes.meals,
    'S65 Đi chợ': AppRoutes.mealsShopping,
    'Cá nhân': AppRoutes.mealsMe,
    'S64 Thực phẩm': AppRoutes.mealsFoods,
    'S63 món mới': AppRoutes.mealsNewFood,
    'S66 hồ sơ': mealsPersonRoute('p1'),
    'S66 người mới': AppRoutes.mealsNewPerson,
    'S67 nhập file': AppRoutes.mealsImport,
    'S70 cài đặt': AppRoutes.mealsSettings,
    'đồng ý': AppRoutes.mealsConsent,
  };

  group('every screen fits every size', () {
    for (final entry in routes.entries) {
      testWidgets('${entry.key}: nothing overflows or is cut', (tester) async {
        for (final variant in _sizes) {
          await _pump(
            tester,
            entry.value,
            size: variant.size,
            textScale: variant.scale,
            reason: '${entry.key} at ${variant.name}',
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '${entry.key} at ${variant.name}',
          );
          final context = tester.element(find.byType(Scaffold).first);
          expect(windowClassOf(context), variant.window);
        }
      });
    }
  });

  group('the window class follows the width', () {
    test('compact below 600, medium to 839, expanded from 840', () {
      expect(WindowClass.fromWidth(599.9), WindowClass.compact);
      expect(WindowClass.fromWidth(600), WindowClass.medium);
      expect(WindowClass.fromWidth(839.9), WindowClass.medium);
      expect(WindowClass.fromWidth(840), WindowClass.expanded);
    });
  });

  group('a resize or a turn keeps the place', () {
    testWidgets('the day, the person and the tab on Hôm nay', (tester) async {
      final container = await _pump(
        tester,
        AppRoutes.meals,
        size: const Size(360, 800),
      );
      await tester.tap(find.byKey(const ValueKey('meals-view-p2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(mealsDayNextKey));
      await tester.pumpAndSettle();
      final day = container.read(shownMealsDayProvider);
      expect(day, _today.addDays(1));

      for (final variant in _sizes) {
        await resizeView(tester, variant.size);
        expect(tester.takeException(), isNull, reason: variant.name);
        expect(
          container.read(shownMealsDayProvider),
          day,
          reason: variant.name,
        );
        expect(
          container.read(shownMealsViewProvider),
          'p2',
          reason: variant.name,
        );
        expect(
          container.read(mealsTabSelectionProvider),
          MealsTab.today,
          reason: variant.name,
        );
        expect(find.byKey(mealsIntakeKey('p1')), findsNothing);
      }
    });

    testWidgets('the shopping range and the tab on Đi chợ', (tester) async {
      final container = await _pump(
        tester,
        AppRoutes.mealsShopping,
        size: const Size(360, 800),
      );
      final choice = container.read(shoppingRangeChoiceProvider);
      final range = container.read(shoppingRangeProvider);
      for (final variant in _sizes) {
        await resizeView(tester, variant.size);
        expect(tester.takeException(), isNull, reason: variant.name);
        expect(
          container.read(shoppingRangeChoiceProvider),
          choice,
          reason: variant.name,
        );
        expect(
          container.read(shoppingRangeProvider),
          range,
          reason: variant.name,
        );
        expect(
          find.byKey(mealsShoppingRangeKey),
          findsOneWidget,
          reason: variant.name,
        );
      }
    });

    testWidgets('turning the phone back and forth', (tester) async {
      await _pump(tester, AppRoutes.mealsMe, size: const Size(360, 800));
      for (var n = 0; n < 3; n++) {
        await resizeView(tester, const Size(800, 360));
        expect(tester.takeException(), isNull);
        await resizeView(tester, const Size(360, 800));
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('a screen reader and a thumb can use it', () {
    late AppLocalizations vi;

    setUpAll(() async {
      vi = await AppLocalizations.delegate.load(fallbackLocale);
    });

    /// Every target of [finder] is at least 48 dp both ways.
    void expectTouchTargets(WidgetTester tester, Finder finder) {
      expect(finder, findsWidgets);
      for (final element in finder.evaluate()) {
        final size = tester.getSize(
          find.byElementPredicate((e) => e == element),
        );
        expect(size.width, greaterThanOrEqualTo(48), reason: '$element');
        expect(size.height, greaterThanOrEqualTo(48), reason: '$element');
      }
    }

    testWidgets('Hôm nay: the status icons say it in words and are 48 dp', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, AppRoutes.meals, size: const Size(360, 1600));
      expect(find.bySemanticsLabel(RegExp('Chưa đánh dấu')), findsWidgets);
      expectTouchTargets(tester, find.byType(MealStatusButton));
      handle.dispose();
    });

    testWidgets('Đi chợ: each "Đã mua" box has a name and is 48 dp', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, AppRoutes.mealsShopping, size: const Size(360, 1600));
      expect(find.bySemanticsLabel(RegExp('Đã mua')), findsWidgets);
      expect(find.byType(Checkbox), findsWidgets);
      for (final box in find.byType(Checkbox).evaluate()) {
        // The box sits in the square that is its touch target.
        final target = find
            .ancestor(
              of: find.byElementPredicate((e) => e == box),
              matching: find.byType(SizedBox),
            )
            .first;
        expectTouchTargets(tester, target);
      }
      handle.dispose();
    });

    testWidgets('Cá nhân: the weight chart is read, and has a table', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, AppRoutes.mealsMe, size: const Size(360, 2400));
      await tester.ensureVisible(find.byKey(mealsWeightToggleKey));
      expect(find.bySemanticsLabel(RegExp('Biểu đồ cân nặng')), findsOneWidget);
      await tester.tap(find.byKey(mealsWeightToggleKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsWeightTableKey), findsOneWidget);
      expect(find.text(vi.mealsWeightTableDay), findsOneWidget);
      handle.dispose();
    });

    testWidgets('Cá nhân: a week of the 7-week table is a button of 48 dp', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, AppRoutes.mealsMe, size: const Size(360, 2400));
      final weeks = find.byWidgetPredicate((widget) {
        final key = widget.key;
        return key is ValueKey<String> &&
            RegExp(r'^meals-week-\d+$').hasMatch(key.value);
      });
      expect(weeks, findsWidgets);
      await tester.ensureVisible(find.byKey(mealsWeekKey(1)));
      expect(find.bySemanticsLabel(RegExp('^Tuần 1')), findsOneWidget);
      for (final week in weeks.evaluate()) {
        expectTouchTargets(
          tester,
          find
              .descendant(
                of: find.byElementPredicate((e) => e == week),
                matching: find.byType(InkWell),
              )
              .first,
        );
      }
      handle.dispose();
    });
  });
}
