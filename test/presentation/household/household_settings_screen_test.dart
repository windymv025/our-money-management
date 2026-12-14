import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/household_settings_screen.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';

import '../../support/fake_household_repository.dart';
import '../../support/fake_household_settings_repository.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/household-settings';

final Finder _row = find.byKey(
  const ValueKey('household-settings-subcategories'),
);

final Finder _periodRow = find.byKey(
  const ValueKey('household-settings-period-start'),
);

final Finder _weekRow = find.byKey(
  const ValueKey('household-settings-week-start'),
);

final Finder _periodValue = find.byKey(
  const ValueKey('household-settings-period-start-value'),
);

final Finder _weekValue = find.byKey(
  const ValueKey('household-settings-week-start-value'),
);

/// Whether the switch in [row] is on.
bool _switchOf(WidgetTester tester, Finder row) => tester
    .widget<Switch>(find.descendant(of: row, matching: find.byType(Switch)))
    .value;

final Finder _dialog = find.byKey(householdSettingsConfirmKey);

/// Scrolls the sheet to choice [value] and taps it.
Future<void> _tapChoice(WidgetTester tester, int value) async {
  final choice = find.byKey(householdSettingsChoiceKey(value));
  await tester.ensureVisible(choice);
  await tester.pumpAndSettle();
  await tester.tap(choice);
}

String _textOf(WidgetTester tester, Finder finder) =>
    tester.widget<Text>(finder).data!;

void main() {
  for (final (name, brightness, scale) in [
    ('', Brightness.light, 1.0),
    ('_dark', Brightness.dark, 1.0),
    ('_200', Brightness.light, 2.0),
  ]) {
    testWidgets('S23 compact golden$name', (tester) async {
      final households = FakeHouseholdRepository.owner(testHousehold());
      await pumpShell(
        tester,
        location: _path,
        brightness: brightness,
        textScale: scale,
        households: households,
        householdSettings: FakeHouseholdSettingsRepository(households),
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/'
          'household_settings_compact$name.png',
        ),
      );
    }, skip: !{'linux', 'windows'}.contains(Platform.operatingSystem));
  }

  testWidgets('S23 expanded golden', (tester) async {
    final households = FakeHouseholdRepository.owner(testHousehold());
    await pumpShell(
      tester,
      location: _path,
      size: expandedSize,
      households: households,
      householdSettings: FakeHouseholdSettingsRepository(households),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/household_settings_expanded.png',
      ),
    );
  }, skip: !{'linux', 'windows'}.contains(Platform.operatingSystem));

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
    int periodStartDay = 5,
    int weekStartDay = DateTime.monday,
    Locale locale = fallbackLocale,
    double textScale = 1,
  }) async {
    final households = FakeHouseholdRepository.owner(
      testHousehold(
        role: role,
        subcategoriesEnabled: enabled,
        periodStartDay: periodStartDay,
        weekStartDay: weekStartDay,
      ),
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

  testWidgets('S23 shows three groups, their titles are headings, and the '
      'add-currency button is inside the Tiền tệ card', (tester) async {
    await pump(tester);
    for (final title in [
      vi.householdSettingsPeriodGroup,
      vi.householdSettingsBookGroup,
      vi.householdSettingsCurrencyGroup,
    ]) {
      expect(find.text(title), findsOneWidget);
      expect(
        tester.getSemantics(find.text(title)),
        matchesSemantics(label: title, isHeader: true),
      );
    }
    final add = find.byKey(const ValueKey('household-settings-currency-add'));
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    expect(add, findsOneWidget);
    expect(
      tester.getTopLeft(find.text(vi.householdSettingsCurrencyGroup)).dy,
      lessThan(tester.getTopLeft(add).dy),
    );
  });

  testWidgets('the owner turns "Danh mục con" off and on; the switch '
      'follows the household at once', (tester) async {
    final (households, settings) = await pump(tester);
    expect(find.byType(HouseholdSettingsBody), findsOneWidget);
    expect(find.text(vi.householdSettingsSubcategories), findsOneWidget);
    expect(find.text(vi.householdSettingsSubcategoriesHelper), findsOneWidget);
    expect(_switchOf(tester, _row), isTrue);

    await tester.tap(_row);
    await tester.pumpAndSettle();
    expect(settings.calls, [(householdId: testHouseholdId, enabled: false)]);
    expect(households.households!.single.subcategoriesEnabled, isFalse);
    expect(_switchOf(tester, _row), isFalse);

    await tester.tap(_row);
    await tester.pumpAndSettle();
    expect(settings.calls.last.enabled, isTrue);
    expect(_switchOf(tester, _row), isTrue);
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
    expect(_switchOf(tester, _row), isTrue);
  });

  for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
    testWidgets('${role.name}: reads "Bật" or "Tắt", no switch', (
      tester,
    ) async {
      final (_, settings) = await pump(tester, role: role);
      expect(find.byType(Switch), findsNothing);
      final value = find.byKey(
        const ValueKey('household-settings-subcategories-value'),
      );
      expect(_textOf(tester, value), vi.settingOn);
      await tester.tap(_row);
      await tester.pumpAndSettle();
      expect(settings.calls, isEmpty);

      await pump(tester, role: role, enabled: false);
      expect(_textOf(tester, value), vi.settingOff);
    });
  }

  group('carry-over (Story 8.4)', () {
    final carryRow = find.byKey(
      const ValueKey('household-settings-carry-over'),
    );
    final confirm = find.byKey(householdSettingsCarryOverConfirmKey);

    testWidgets('off by default; the owner turns it on after a dialog that '
        'says the views are worked out again, and off again', (tester) async {
      final (households, settings) = await pump(tester);
      expect(find.text(vi.householdSettingsCarryOver), findsOneWidget);
      expect(find.text(vi.householdSettingsCarryOverHelper), findsOneWidget);
      expect(_switchOf(tester, carryRow), isFalse);

      await tester.tap(carryRow);
      await tester.pumpAndSettle();
      expect(confirm, findsOneWidget);
      expect(find.text(vi.householdSettingsCarryOverOnTitle), findsOneWidget);
      expect(
        find.text(vi.householdSettingsCarryOverConfirmBody),
        findsOneWidget,
      );
      // Nothing is written until the owner confirms.
      expect(settings.carryOverCalls, isEmpty);
      await tester.tap(find.text(vi.householdSettingsChange));
      await tester.pumpAndSettle();
      expect(settings.carryOverCalls, [
        (householdId: testHouseholdId, enabled: true),
      ]);
      expect(households.households!.single.carryOverEnabled, isTrue);
      expect(_switchOf(tester, carryRow), isTrue);

      await tester.tap(carryRow);
      await tester.pumpAndSettle();
      expect(find.text(vi.householdSettingsCarryOverOffTitle), findsOneWidget);
      await tester.tap(find.text(vi.householdSettingsChange));
      await tester.pumpAndSettle();
      expect(settings.carryOverCalls.last.enabled, isFalse);
      expect(_switchOf(tester, carryRow), isFalse);
      // No other setting was touched.
      expect(settings.calls, isEmpty);
    });

    testWidgets('cancelling the dialog changes nothing', (tester) async {
      final (_, settings) = await pump(tester);
      await tester.tap(carryRow);
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.commonCancel));
      await tester.pumpAndSettle();
      expect(settings.carryOverCalls, isEmpty);
      expect(_switchOf(tester, carryRow), isFalse);
    });

    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      testWidgets('${role.name}: reads "Tắt", no switch', (tester) async {
        final (_, settings) = await pump(tester, role: role);
        expect(find.byType(Switch), findsNothing);
        expect(
          find.byKey(const ValueKey('household-settings-carry-over-value')),
          findsOneWidget,
        );
        await tester.tap(carryRow);
        await tester.pumpAndSettle();
        expect(confirm, findsNothing);
        expect(settings.carryOverCalls, isEmpty);
      });
    }
  });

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

  group('period start day and first day of the week (Story 4.1)', () {
    testWidgets('the rows come before "Danh mục con", with the values read', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text(vi.householdSettingsPeriodStart), findsOneWidget);
      expect(find.text(vi.householdSettingsWeekStart), findsOneWidget);
      expect(_textOf(tester, _periodValue), vi.createHouseholdPeriodDay(5));
      expect(_textOf(tester, _weekValue), vi.bookWeekday('1'));
      expect(
        tester.getTopLeft(_periodRow).dy,
        lessThan(tester.getTopLeft(_weekRow).dy),
      );
      expect(
        tester.getTopLeft(_weekRow).dy,
        lessThan(tester.getTopLeft(_row).dy),
      );
    });

    testWidgets('the owner changes the period start day: sheet, dialog, '
        'then the value at once', (tester) async {
      final (households, settings) = await pump(tester);

      await tester.tap(_periodRow);
      await tester.pumpAndSettle();
      expect(find.text(vi.householdSettingsPeriodStartTitle), findsOneWidget);
      for (final day in [1, 5, 28]) {
        expect(find.byKey(householdSettingsChoiceKey(day)), findsOneWidget);
      }
      final chosen = tester.widget<SettingsChoiceRow>(
        find.byKey(householdSettingsChoiceKey(5)),
      );
      expect(chosen.selected, isTrue);

      await _tapChoice(tester, 25);
      await tester.pumpAndSettle();
      expect(_dialog, findsOneWidget);
      expect(find.text(vi.householdSettingsPeriodConfirmTitle), findsOneWidget);
      expect(
        find.text(vi.householdSettingsPeriodConfirmBody(25)),
        findsOneWidget,
      );
      expect(settings.periodStartDayCalls, isEmpty);

      await tester.tap(find.text(vi.householdSettingsChange));
      await tester.pumpAndSettle();
      expect(_dialog, findsNothing);
      expect(settings.periodStartDayCalls, [
        (householdId: testHouseholdId, day: 25),
      ]);
      expect(households.households!.single.periodStartDay, 25);
      expect(_textOf(tester, _periodValue), vi.createHouseholdPeriodDay(25));
      expect(settings.weekStartDayCalls, isEmpty);
      expect(settings.calls, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('the sheet opens with the chosen day in view', (tester) async {
      await pump(tester, periodStartDay: 25);
      await tester.tap(_periodRow);
      await tester.pumpAndSettle();
      final chosen = find.byKey(householdSettingsChoiceKey(25));
      final screen = tester.getRect(find.byType(Scaffold).first);
      expect(screen.contains(tester.getCenter(chosen)), isTrue);
    });

    testWidgets('"Huỷ" in the dialog writes nothing and keeps the day', (
      tester,
    ) async {
      final (households, settings) = await pump(tester);
      await tester.tap(_periodRow);
      await tester.pumpAndSettle();
      await _tapChoice(tester, 25);
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.commonCancel));
      await tester.pumpAndSettle();

      expect(_dialog, findsNothing);
      expect(settings.periodStartDayCalls, isEmpty);
      expect(households.households!.single.periodStartDay, 5);
      expect(_textOf(tester, _periodValue), vi.createHouseholdPeriodDay(5));
    });

    testWidgets('choosing the day already set asks nothing and writes '
        'nothing', (tester) async {
      final (_, settings) = await pump(tester);
      await tester.tap(_periodRow);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(householdSettingsChoiceKey(5)));
      await tester.pumpAndSettle();
      expect(_dialog, findsNothing);
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      expect(find.text(vi.householdSettingsPeriodStartTitle), findsNothing);
      expect(_dialog, findsNothing);
      expect(settings.periodStartDayCalls, isEmpty);
    });

    testWidgets('the owner makes weeks start on Sunday', (tester) async {
      final (households, settings) = await pump(tester);

      await tester.tap(_weekRow);
      await tester.pumpAndSettle();
      expect(find.text(vi.householdSettingsWeekStartTitle), findsOneWidget);
      // Monday to Sunday, in order.
      final tops = [
        for (var day = DateTime.monday; day <= DateTime.sunday; day++)
          tester.getTopLeft(find.byKey(householdSettingsChoiceKey(day))).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(
        find.descendant(
          of: find.byKey(householdSettingsChoiceKey(DateTime.sunday)),
          matching: find.text(vi.bookWeekday('7')),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(householdSettingsChoiceKey(DateTime.sunday)));
      await tester.pumpAndSettle();
      expect(find.text(vi.householdSettingsWeekConfirmTitle), findsOneWidget);
      expect(
        find.text(vi.householdSettingsWeekConfirmBody(vi.bookWeekday('7'))),
        findsOneWidget,
      );
      await tester.tap(find.text(vi.householdSettingsChange));
      await tester.pumpAndSettle();

      expect(settings.weekStartDayCalls, [
        (householdId: testHouseholdId, day: DateTime.sunday),
      ]);
      expect(households.households!.single.weekStartDay, DateTime.sunday);
      expect(_textOf(tester, _weekValue), vi.bookWeekday('7'));
      expect(settings.periodStartDayCalls, isEmpty);
    });

    testWidgets('a household without week_start_day reads Monday', (
      tester,
    ) async {
      // testHousehold() leaves weekStartDay at its default, as
      // currentHouseholdFrom does for a period without week_start_day.
      await pump(tester);
      expect(_textOf(tester, _weekValue), vi.bookWeekday('1'));
    });

    testWidgets('a refused write shows the failure, and the day goes back', (
      tester,
    ) async {
      final (households, settings) = await pump(tester);
      settings.result = const Err(SyncRejectedFailure());
      await tester.tap(_periodRow);
      await tester.pumpAndSettle();
      await _tapChoice(tester, 25);
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.householdSettingsChange));
      await tester.pumpAndSettle();

      expect(settings.periodStartDayCalls, hasLength(1));
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text(vi.failureSyncRejected), findsOneWidget);
      expect(households.households!.single.periodStartDay, 5);
      expect(_textOf(tester, _periodValue), vi.createHouseholdPeriodDay(5));
    });

    testWidgets('each row reads as one item: a button for the owner', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      final period = tester.getSemantics(_periodRow);
      expect(period.label, contains(vi.householdSettingsPeriodStart));
      expect(period.label, contains(vi.createHouseholdPeriodDay(5)));
      expect(period.flagsCollection.isButton, isTrue);
      final week = tester.getSemantics(_weekRow);
      expect(week.label, contains(vi.householdSettingsWeekStart));
      expect(week.label, contains(vi.bookWeekday('1')));
      handle.dispose();
    });

    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      testWidgets('${role.name}: sees both values, a tap opens nothing', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final (_, settings) = await pump(
          tester,
          role: role,
          periodStartDay: 25,
          weekStartDay: DateTime.sunday,
        );
        expect(_textOf(tester, _periodValue), vi.createHouseholdPeriodDay(25));
        expect(_textOf(tester, _weekValue), vi.bookWeekday('7'));
        expect(find.byIcon(Symbols.chevron_right_rounded), findsNothing);
        final period = tester.getSemantics(_periodRow);
        expect(period.label, contains(vi.householdSettingsPeriodStart));
        expect(period.label, contains(vi.createHouseholdPeriodDay(25)));
        expect(period.flagsCollection.isButton, isFalse);

        await tester.tap(_periodRow);
        await tester.tap(_weekRow);
        await tester.pumpAndSettle();
        expect(find.text(vi.householdSettingsPeriodStartTitle), findsNothing);
        expect(find.text(vi.householdSettingsWeekStartTitle), findsNothing);
        expect(_dialog, findsNothing);
        expect(settings.periodStartDayCalls, isEmpty);
        expect(settings.weekStartDayCalls, isEmpty);
        handle.dispose();
      });
    }

    testWidgets('in English', (tester) async {
      await pump(
        tester,
        locale: const Locale('en'),
        weekStartDay: DateTime.sunday,
      );
      expect(find.text(en.householdSettingsPeriodStart), findsOneWidget);
      expect(find.text(en.householdSettingsWeekStart), findsOneWidget);
      expect(_textOf(tester, _periodValue), 'Day 5');
      expect(_textOf(tester, _weekValue), 'Sunday');
      await tester.tap(_weekRow);
      await tester.pumpAndSettle();
      expect(find.text(en.householdSettingsWeekStartTitle), findsOneWidget);
      await tester.tap(find.byKey(householdSettingsChoiceKey(DateTime.monday)));
      await tester.pumpAndSettle();
      expect(find.text(en.householdSettingsWeekConfirmTitle), findsOneWidget);
      expect(
        find.text(en.householdSettingsWeekConfirmBody('Monday')),
        findsOneWidget,
      );
      expect(find.text(en.householdSettingsChange), findsOneWidget);
    });

    testWidgets('200% text at 360: rows, sheet and dialog without overflow', (
      tester,
    ) async {
      for (final locale in AppLocalizations.supportedLocales) {
        final l10n = await AppLocalizations.delegate.load(locale);
        await pump(tester, locale: locale, textScale: 2);
        expect(tester.takeException(), isNull);
        await tester.tap(_periodRow);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _tapChoice(tester, 28);
        await tester.pumpAndSettle();
        expect(_dialog, findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(l10n.commonCancel));
        await tester.pumpAndSettle();
        await tester.tap(_weekRow);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _tapChoice(tester, DateTime.sunday);
        await tester.pumpAndSettle();
        expect(_dialog, findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(l10n.commonCancel));
        await tester.pumpAndSettle();
        expect(_dialog, findsNothing);
      }
    });
  });
}
