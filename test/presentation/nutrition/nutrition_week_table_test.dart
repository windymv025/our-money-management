import 'dart:io';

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
import 'package:our_money/presentation/nutrition/nutrition_deficit_card.dart';
import 'package:our_money/presentation/nutrition/nutrition_week_table_card.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

const NutritionScope _scope = NutritionScope(
  householdId: testHouseholdId,
  uid: 'u1',
);

/// A window of the medium class.
const Size _mediumSize = Size(800, 900);

/// Monday 14 December 2026, 15:30 local: week 2 of a plan that starts on 7
/// December.
final DateTime _now = DateTime(2026, 12, 14, 15, 30);

final CalendarDay _start = CalendarDay(2026, 12, 7);

MealPlanItem _meal(
  String id,
  CalendarDay day, {
  double quantity = 1,
  ItemStatus status = ItemStatus.eaten,
}) =>
    fixtures.item(id: id, occurredOn: day, quantity: quantity, status: status);

Future<void> _pump(
  WidgetTester tester, {
  Size size = compactSize,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  String? location,
}) async {
  final backend = MemoryNutritionBackend(MemoryNutritionServer());
  await backend.writer(_scope).write([
    ProfileChange.create(
      fixtures
          .profile(planStartOn: _start)
          .copyWith(displayName: 'Người A', membershipId: 'm1'),
    ),
    FoodChange.create(fixtures.food()),
    // Week 1: a heavy day (over TDEE) and an ordinary one.
    PlanItemChange.create(_meal('a1', _start, quantity: 40)),
    PlanItemChange.create(_meal('a2', _start.addDays(1), quantity: 4)),
    PlanItemChange.create(
      _meal('a3', _start.addDays(2), status: ItemStatus.skipped),
    ),
    // Week 2, today.
    PlanItemChange.create(_meal('b1', _start.addDays(7), quantity: 3)),
    PlanItemChange.create(_meal('b2', _start.addDays(7), quantity: 2)),
    WeightChange.create(
      WeightEntry(
        id: 'w1',
        profileId: 'p1',
        occurredOn: _start.addDays(8),
        weightKg: 64.5,
        editedAt: DateTime.utc(2026, 12, 14),
      ),
    ),
  ]);
  await pumpShell(
    tester,
    location: location ?? AppRoutes.mealsMe,
    size: size,
    settle: false,
    textScale: textScale,
    brightness: brightness,
    clock: () => _now,
    households: FakeHouseholdRepository.owner(testHousehold()),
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
  expect(tester.takeException(), isNull);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  final target = finder.first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _show(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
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

  group('the Thâm hụt card', () {
    testWidgets('shows the deficit up to today and the weight it took off', (
      tester,
    ) async {
      await _pump(tester);
      await _show(tester, mealsDeficitCardKey);
      expect(find.textContaining('đạt -8.474 / cần'), findsOneWidget);
      expect(find.textContaining('Ước đã giảm'), findsOneWidget);
      expect(find.byKey(mealsDeficitBarsKey), findsOneWidget);
      expect(find.text(vi.mealsDeficitLegendDone), findsOneWidget);
      expect(find.text(vi.mealsDeficitLegendNeeded), findsOneWidget);
    });

    testWidgets('"Xem dạng bảng" lists the weeks up to the current one', (
      tester,
    ) async {
      await _pump(tester);
      await _show(tester, mealsDeficitCardKey);
      await _tap(tester, find.byKey(mealsDeficitToggleKey));
      expect(find.byKey(mealsDeficitTableKey), findsOneWidget);
      expect(find.byKey(mealsDeficitBarsKey), findsNothing);
      expect(find.byKey(const ValueKey('meals-deficit-table-1')), findsOne);
      expect(find.byKey(const ValueKey('meals-deficit-table-2')), findsOne);
      expect(find.byKey(const ValueKey('meals-deficit-table-3')), findsNothing);
      await _tap(tester, find.byKey(mealsDeficitToggleKey));
      expect(find.byKey(mealsDeficitBarsKey), findsOneWidget);
    });
  });

  group('the Bảng 7 tuần card on a compact window', () {
    testWidgets('shows seven week cards and the row for the whole plan', (
      tester,
    ) async {
      await _pump(tester);
      await _show(tester, mealsWeekTableKey);
      for (var number = 1; number <= 7; number++) {
        expect(find.byKey(mealsWeekKey(number)), findsOneWidget);
      }
      expect(find.byKey(mealsWeekKey(8)), findsNothing);
      expect(find.text('Tuần 1 · 07/12–13/12'), findsOneWidget);
      expect(find.text(vi.mealsWeeksTotal), findsOneWidget);
      expect(find.textContaining('kcal thâm hụt'), findsOneWidget);
      expect(find.byKey(mealsWeeksPrevKey), findsOneWidget);
    });

    testWidgets('the current week is open and a week opens on a tap', (
      tester,
    ) async {
      await _pump(tester);
      await _show(tester, mealsWeekTableKey);
      final label = vi.mealsWeeksField(vi.mealsWeeksColProtein, '');
      Finder field(int week) => find.descendant(
        of: find.byKey(mealsWeekKey(week)),
        matching: find.textContaining(label.replaceAll(': ', ':')),
      );
      expect(field(2), findsOneWidget);
      expect(field(1), findsNothing);
      await _tap(
        tester,
        find.descendant(
          of: find.byKey(mealsWeekKey(1)),
          matching: find.byType(InkWell),
        ),
      );
      expect(field(1), findsOneWidget);
      await _tap(
        tester,
        find.descendant(
          of: find.byKey(mealsWeekKey(1)),
          matching: find.byType(InkWell),
        ),
      );
      expect(field(1), findsNothing);
    });

    testWidgets('a week over the target says so in expense text', (
      tester,
    ) async {
      await _pump(tester);
      await _show(tester, mealsWeekTableKey);
      // Week 1 ate 44 bát × 300 kcal: far over a week target.
      final over = find.descendant(
        of: find.byKey(mealsWeekKey(1)),
        matching: find.textContaining('Vượt'),
      );
      expect(over, findsOneWidget);
      final text = tester.widget<Text>(over);
      final context = tester.element(over);
      expect(text.style!.color, context.appColors.expenseText);
      // A week that has room says what is left.
      expect(
        find.descendant(
          of: find.byKey(mealsWeekKey(2)),
          matching: find.textContaining('Còn dư'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('› and ‹ move seven weeks', (tester) async {
      await _pump(tester);
      await _show(tester, mealsWeekTableKey);
      expect(
        tester.widget<IconButton>(find.byKey(mealsWeeksPrevKey)).onPressed,
        isNull,
      );
      await _tap(tester, find.byKey(mealsWeeksNextKey));
      expect(find.byKey(mealsWeekKey(8)), findsOneWidget);
      expect(find.byKey(mealsWeekKey(10)), findsOneWidget);
      expect(find.byKey(mealsWeekKey(1)), findsNothing);
      // The plan has ten weeks: nothing after the second page.
      expect(
        tester.widget<IconButton>(find.byKey(mealsWeeksNextKey)).onPressed,
        isNull,
      );
      await _tap(tester, find.byKey(mealsWeeksPrevKey));
      expect(find.byKey(mealsWeekKey(1)), findsOneWidget);
    });
  });

  group('the Bảng 7 tuần card on a medium window', () {
    testWidgets('is a table with the first column pinned', (tester) async {
      await _pump(tester, size: _mediumSize);
      await _show(tester, mealsWeekTableKey);
      expect(find.byKey(mealsWeekKey(1)), findsOneWidget);
      expect(find.byKey(mealsWeeksTotalKey), findsOneWidget);
      expect(find.text(vi.mealsWeeksColProtein), findsOneWidget);
      final before = tester.getTopLeft(find.byKey(mealsWeekKey(1))).dx;
      await tester.drag(find.text(vi.mealsWeeksColPlan), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(mealsWeekKey(1))).dx, before);
      // The scrolled columns moved.
      expect(find.text(vi.mealsWeeksColPlan).hitTestable(), findsNothing);
    });
  });

  group('the Hôm nay tab', () {
    testWidgets('the week line is the weekly table row of the week', (
      tester,
    ) async {
      await _pump(tester, location: AppRoutes.meals);
      // Week 2: 5 bát of 300 kcal so far, against 7 times the daily target.
      expect(find.textContaining('Tuần 2: 1.500 /'), findsOneWidget);
    });
  });

  group('goldens', () {
    testWidgets('compact', (tester) async {
      await _pump(tester);
      await _show(tester, mealsWeekTableKey);
      await _expectGolden('meals_week_table_compact');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('compact dark', (tester) async {
      await _pump(tester, brightness: Brightness.dark);
      await _show(tester, mealsWeekTableKey);
      await _expectGolden('meals_week_table_compact_dark');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('compact at 200% text', (tester) async {
      await _pump(tester, textScale: 2);
      await _show(tester, mealsWeekTableKey);
      await _expectGolden('meals_week_table_compact_200');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('medium', (tester) async {
      await _pump(tester, size: _mediumSize);
      await _show(tester, mealsWeekTableKey);
      await _expectGolden('meals_week_table_medium');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('personal tab expanded', (tester) async {
      await _pump(tester, size: expandedSize);
      await _show(tester, mealsDeficitCardKey);
      await _expectGolden('meals_personal_expanded');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  });
}
