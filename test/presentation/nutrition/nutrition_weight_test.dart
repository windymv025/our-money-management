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
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionScope;
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/nutrition_weight_card.dart';
import 'package:our_money/presentation/nutrition/weight_chart.dart';
import 'package:our_money/presentation/nutrition/weight_sheet.dart';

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

late MemoryNutritionServer _server;

Map<String, Map<String, Object?>> _weights() =>
    _server.documents(nutritionWeightsCollection);

WeightEntry _weight(String id, String profileId, CalendarDay day, double kg) =>
    WeightEntry(
      id: id,
      profileId: profileId,
      occurredOn: day,
      weightKg: kg,
      editedAt: DateTime.utc(2026, 12, 14),
    );

Future<void> _pump(
  WidgetTester tester, {
  Size size = compactSize,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  HouseholdRole role = HouseholdRole.owner,
  String membershipId = 'm1',
  bool withWeights = true,
  List<WeightEntry> extra = const [],
}) async {
  _server = MemoryNutritionServer();
  var clock = DateTime.utc(2026, 12, 14, 10);
  final backend = MemoryNutritionBackend(
    _server,
    clock: () => clock = clock.add(const Duration(minutes: 1)),
  );
  final start = CalendarDay(2026, 11, 16);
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
    if (withWeights) ...[
      WeightChange.create(_weight('w1', 'p1', start, 65)),
      WeightChange.create(_weight('w2', 'p1', start.addDays(14), 64.9)),
      WeightChange.create(_weight('w3', 'p1', start.addDays(28), 63.6)),
      WeightChange.create(_weight('w4', 'p2', start.addDays(7), 70)),
    ],
    for (final entry in extra) WeightChange.create(entry),
  ]);
  await pumpShell(
    tester,
    location: AppRoutes.mealsMe,
    size: size,
    settle: false,
    textScale: textScale,
    brightness: brightness,
    clock: () => _now,
    households: FakeHouseholdRepository.owner(testHousehold(role: role)),
    overrides: [
      nutritionBackendProvider.overrideWithValue(backend),
      ledgerScopeProvider.overrideWithValue(
        LedgerScope(
          householdId: testHouseholdId,
          uid: 'u1',
          membershipId: membershipId,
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

Future<void> _scrollToWeight(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(mealsWeightCardKey));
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

  test('a typed weight reads a comma or a point', () {
    expect(parseWeightText('64,5'), 64.5);
    expect(parseWeightText('64.5'), 64.5);
    expect(parseWeightText(' 70 '), 70);
    expect(parseWeightText('abc'), isNull);
    expect(parseWeightText(''), isNull);
  });

  group('the Cân nặng card', () {
    testWidgets('lists the weigh-ins newest first with the plan label', (
      tester,
    ) async {
      await _pump(tester);
      await _scrollToWeight(tester);
      expect(find.byKey(mealsWeightChartKey), findsOneWidget);
      expect(find.byKey(mealsWeightLinesKey), findsOneWidget);
      expect(find.byKey(mealsWeightRowKey('w1')), findsOneWidget);
      expect(find.byKey(mealsWeightRowKey('w4')), findsNothing);
      final newer = tester.getTopLeft(find.byKey(mealsWeightRowKey('w3'))).dy;
      final older = tester.getTopLeft(find.byKey(mealsWeightRowKey('w1'))).dy;
      expect(newer, lessThan(older));
      // 63.6 kg is ahead of the plan; 64.9 kg is behind it.
      expect(find.textContaining('đúng hoặc đi trước kế hoạch'), findsWidgets);
      expect(find.textContaining('chậm hơn kế hoạch'), findsWidgets);
      expect(find.text(vi.mealsWeightLegendActual), findsOneWidget);
      expect(find.text(vi.mealsWeightLegendPlan), findsOneWidget);
    });

    testWidgets('"Xem dạng bảng" swaps the lines for a table', (tester) async {
      await _pump(tester);
      await _scrollToWeight(tester);
      await _tap(tester, find.byKey(mealsWeightToggleKey));
      expect(find.byKey(mealsWeightTableKey), findsOneWidget);
      expect(find.byKey(mealsWeightLinesKey), findsNothing);
      expect(find.text(vi.mealsWeightTableDiff), findsOneWidget);
      await _tap(tester, find.byKey(mealsWeightToggleKey));
      expect(find.byKey(mealsWeightLinesKey), findsOneWidget);
    });

    testWidgets('shows an empty state with the button when there is none', (
      tester,
    ) async {
      await _pump(tester, withWeights: false);
      await _scrollToWeight(tester);
      expect(find.text(vi.mealsWeightEmpty), findsOneWidget);
      expect(find.byKey(mealsWeightAddKey), findsOneWidget);
      expect(find.byKey(mealsWeightChartKey), findsNothing);
    });

    testWidgets('"Ghi cân nặng" saves one weigh-in on today', (tester) async {
      await _pump(tester, withWeights: false);
      await _scrollToWeight(tester);
      await _tap(tester, find.byKey(mealsWeightAddKey));
      expect(find.byKey(mealsWeightSheetKey), findsOneWidget);
      await tester.enterText(find.byKey(mealsWeightKgKey), '64,26');
      await tester.enterText(find.byKey(mealsWeightNoteKey), 'sau tập');
      await tester.pump();
      await _tap(tester, find.byKey(mealsWeightSaveKey));
      expect(find.byKey(mealsWeightSheetKey), findsNothing);
      expect(_weights(), hasLength(1));
      final saved = _weights().values.single;
      expect(saved['weight_kg'], 64.3);
      expect(saved['note'], 'sau tập');
      expect(saved['profile_id'], 'p1');
      expect(saved['occurred_on'], '2026-12-14');
      expect(find.byKey(mealsWeightChartKey), findsOneWidget);
    });

    testWidgets('a weight out of range shows an error and saves nothing', (
      tester,
    ) async {
      await _pump(tester, withWeights: false);
      await _scrollToWeight(tester);
      await _tap(tester, find.byKey(mealsWeightAddKey));
      await tester.enterText(find.byKey(mealsWeightKgKey), '12');
      await tester.pump();
      await _tap(tester, find.byKey(mealsWeightSaveKey));
      expect(find.byKey(mealsWeightErrorKey), findsOneWidget);
      expect(find.byKey(mealsWeightSheetKey), findsOneWidget);
      expect(_weights(), isEmpty);
    });

    testWidgets('a row opens the sheet; saving changes the weight', (
      tester,
    ) async {
      await _pump(tester);
      await _scrollToWeight(tester);
      await _tap(tester, find.byKey(mealsWeightRowKey('w2')));
      expect(find.byKey(mealsWeightDeleteKey), findsOneWidget);
      await tester.enterText(find.byKey(mealsWeightKgKey), '64.1');
      await tester.pump();
      await _tap(tester, find.byKey(mealsWeightSaveKey));
      expect(_weights()['w2']!['weight_kg'], 64.1);
    });

    testWidgets('the table shows signed differences and "–" before the plan', (
      tester,
    ) async {
      final start = CalendarDay(2026, 11, 16);
      await _pump(
        tester,
        extra: [
          _weight('ahead', 'p1', start.addDays(21), 60),
          _weight('old', 'p1', start.addDays(-3), 66),
        ],
      );
      await _scrollToWeight(tester);
      // 65 kg on 30/11 is 0.9 kg above the 64.1 kg of the plan.
      await _tap(tester, find.byKey(mealsWeightToggleKey));
      Finder cell(String id, String text) => find.descendant(
        of: find.byKey(ValueKey('meals-weight-table-$id')),
        matching: find.text(text),
      );
      expect(cell('w2', '+0,9'), findsOneWidget);
      expect(cell('w2', '64,9'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('meals-weight-table-ahead')),
          matching: find.textContaining('−'),
        ),
        findsOneWidget,
      );
      expect(cell('old', '–'), findsNWidgets(2));
      await _tap(tester, find.byKey(mealsWeightToggleKey));
      // The behind label holds the amount; the older stretch has no label.
      expect(find.textContaining('chậm hơn kế hoạch 0,9 kg'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(mealsWeightRowKey('old')),
          matching: find.textContaining('KH'),
        ),
        findsNothing,
      );
    });

    testWidgets('the sheet saves the day picked with the date picker', (
      tester,
    ) async {
      await _pump(tester, withWeights: false);
      await _scrollToWeight(tester);
      await _tap(tester, find.byKey(mealsWeightAddKey));
      await _tap(tester, find.byKey(mealsWeightDayKey));
      await tester.tap(find.text('10').last);
      await tester.pumpAndSettle();
      final ok = MaterialLocalizations.of(
        tester.element(find.byType(DatePickerDialog)),
      ).okButtonLabel;
      await tester.tap(find.text(ok));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(mealsWeightKgKey), '70');
      await tester.pump();
      await _tap(tester, find.byKey(mealsWeightSaveKey));
      expect(_weights().values.single['occurred_on'], '2026-12-10');
    });

    testWidgets('delete is soft and "Hoàn tác" restores it', (tester) async {
      await _pump(tester);
      await _scrollToWeight(tester);
      await _tap(tester, find.byKey(mealsWeightRowKey('w2')));
      await _tap(tester, find.byKey(mealsWeightDeleteKey));
      expect(_weights()['w2']!['deleted_at'], isNotNull);
      expect(find.byKey(mealsWeightRowKey('w2')), findsNothing);
      expect(find.text(vi.mealsWeightDeleted), findsOneWidget);
      await tester.tap(find.text(vi.mealsFoodUndo));
      await tester.pumpAndSettle();
      expect(_weights()['w2']!['deleted_at'], isNull);
      expect(find.byKey(mealsWeightRowKey('w2')), findsOneWidget);
    });
  });

  group('rights', () {
    testWidgets('a viewer sees no buttons on another profile', (tester) async {
      await _pump(tester, role: HouseholdRole.viewer, membershipId: 'nobody');
      await _scrollToWeight(tester);
      expect(find.byKey(mealsWeightRowKey('w1')), findsOneWidget);
      expect(find.byKey(mealsWeightAddKey), findsNothing);
      // A row of a profile the viewer may not change is no button.
      expect(
        find.descendant(
          of: find.byKey(mealsWeightRowKey('w1')),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );
    });

    testWidgets('a viewer may log weight for the profile linked to them', (
      tester,
    ) async {
      await _pump(tester, role: HouseholdRole.viewer);
      await _scrollToWeight(tester);
      expect(find.byKey(mealsWeightAddKey), findsOneWidget);
      await _tap(tester, find.byKey(mealsWeightRowKey('w1')));
      expect(find.byKey(mealsWeightSheetKey), findsOneWidget);
    });
  });

  group('goldens', () {
    testWidgets('compact', (tester) async {
      await _pump(tester);
      await _scrollToWeight(tester);
      await _expectGolden('meals_weight_compact');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('compact dark', (tester) async {
      await _pump(tester, brightness: Brightness.dark);
      await _scrollToWeight(tester);
      await _expectGolden('meals_weight_compact_dark');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('compact at 200% text', (tester) async {
      await _pump(tester, textScale: 2);
      await _scrollToWeight(tester);
      await _expectGolden('meals_weight_compact_200');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('medium', (tester) async {
      await _pump(tester, size: const Size(768, 1024));
      await _scrollToWeight(tester);
      await _expectGolden('meals_weight_medium');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('expanded', (tester) async {
      await _pump(tester, size: expandedSize);
      await _scrollToWeight(tester);
      await _expectGolden('meals_weight_expanded');
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  });
}
