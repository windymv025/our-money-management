import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/settings/income_expense_colors_sheet.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_user_settings_repository.dart';

final String _income = formatSignedMoney(
  incomeExpensePreviewIncome,
  AmountTone.income,
  AppLanguage.vi,
);
final String _expense = formatSignedMoney(
  incomeExpensePreviewExpense,
  AmountTone.expense,
  AppLanguage.vi,
);

const Key _rowKey = ValueKey('settings-income-expense-colors');
const Key _resetKey = ValueKey('income-expense-colors-reset');

Future<void> _pump(
  WidgetTester tester, {
  required FakeUserSettingsRepository settings,
  Size size = const Size(360, 800),
  Brightness brightness = Brightness.light,
  double textScale = 1,
  Locale locale = const Locale('vi'),
}) => pumpAuthApp(
  tester,
  auth: FakeAuthService.signedIn(),
  settings: settings,
  location: '/household/settings',
  size: size,
  brightness: brightness,
  textScale: textScale,
  locale: locale,
);

Future<void> _openSheet(WidgetTester tester) async {
  final row = find.byKey(_rowKey);
  await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Finder _pair(String id) => find.byKey(ValueKey('income-expense-pair-$id'));

AppColors _colors(WidgetTester tester) =>
    Theme.of(tester.element(find.byKey(_rowKey))).extension<AppColors>()!;

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('the row sits under Hiển thị after the colour theme and shows '
      'the default pair', (tester) async {
    await _pump(tester, settings: FakeUserSettingsRepository());
    final row = find.byKey(_rowKey);
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
    await tester.pumpAndSettle();

    expect(find.text(vi.settingsIncomeExpenseColorsRow), findsOneWidget);
    expect(
      find.descendant(
        of: row,
        matching: find.text(vi.incomeExpenseColorsPairGreenRed),
      ),
      findsOneWidget,
    );
    final colorThemeY = tester
        .getTopLeft(find.byKey(const ValueKey('settings-color-theme')))
        .dy;
    final textSizeY = tester
        .getTopLeft(find.byKey(const ValueKey('settings-text-size')))
        .dy;
    final rowY = tester.getTopLeft(row).dy;
    expect(rowY, greaterThan(colorThemeY));
    expect(rowY, lessThan(textSizeY));
  });

  testWidgets('the sheet lists every pair with a preview in light and dark, '
      'no free picker', (tester) async {
    await _pump(tester, settings: FakeUserSettingsRepository());
    await _openSheet(tester);

    expect(find.text(vi.incomeExpenseColorsTitle), findsNWidgets(2));
    for (final pair in incomeExpensePairs) {
      expect(_pair(pair.id), findsOneWidget);
      expect(
        find.descendant(
          of: _pair(pair.id),
          matching: find.text(incomeExpensePairNameOf(vi, pair)),
        ),
        findsOneWidget,
      );
      for (final mode in ['light', 'dark']) {
        final preview = find.byKey(
          ValueKey('income-expense-preview-$mode-${pair.id}'),
        );
        expect(preview, findsOneWidget);
        expect(
          find.descendant(of: preview, matching: find.text(_income)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: preview, matching: find.text(_expense)),
          findsOneWidget,
        );
      }
    }
    // The default one is marked, the one in use has the check mark.
    expect(find.text(vi.incomeExpenseColorsDefaultLabel), findsOneWidget);
    expect(
      find.descendant(
        of: _pair('green_red'),
        matching: find.byIcon(Symbols.check_rounded),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget);
    // The preview shows the colours of each pair, light and dark.
    final blueRedPreview = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('income-expense-preview-dark-blue_red')),
        matching: find.text(_income),
      ),
    );
    expect(
      blueRedPreview.style?.color,
      incomeExpensePairNamed('blue_red')!.dark.incomeText,
    );
    // Reset has nothing to do while the default pair is in use.
    expect(tester.widget<TextButton>(find.byKey(_resetKey)).onPressed, isNull);
  });

  testWidgets('picking a pair saves it, changes the theme at once and keeps '
      'the signs', (tester) async {
    final settings = FakeUserSettingsRepository();
    await _pump(tester, settings: settings);
    expect(
      _colors(tester).incomeText,
      defaultIncomeExpensePair.light.incomeText,
    );

    await _openSheet(tester);
    await tester.tap(_pair('red_green'));
    await tester.pumpAndSettle();

    expect(settings.calls.single, (
      method: FakeSettingsMethod.incomeExpenseColors,
      uid: testUser.uid,
      value: 'red_green',
    ));
    expect(settings.settings?.incomeExpenseColors, 'red_green');
    final pair = incomeExpensePairNamed('red_green')!;
    expect(_colors(tester).incomeText, pair.light.incomeText);
    expect(_colors(tester).expenseText, pair.light.expenseText);
    expect(_colors(tester).income, pair.light.income);
    expect(_colors(tester).expense, pair.light.expense);
    expect(find.byType(BottomSheet), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(_rowKey),
        matching: find.text(vi.incomeExpenseColorsPairRedGreen),
      ),
      findsOneWidget,
    );
  });

  testWidgets('dark mode uses the dark tones of the chosen pair', (
    tester,
  ) async {
    final settings = FakeUserSettingsRepository(
      const UserSettings(incomeExpenseColors: 'teal_orange'),
    );
    await _pump(tester, settings: settings, brightness: Brightness.dark);
    final pair = incomeExpensePairNamed('teal_orange')!;
    expect(_colors(tester).incomeText, pair.dark.incomeText);
    expect(_colors(tester).expense, pair.dark.expense);
  });

  testWidgets('tapping the pair in use saves nothing', (tester) async {
    final settings = FakeUserSettingsRepository(
      const UserSettings(incomeExpenseColors: 'blue_red'),
    );
    await _pump(tester, settings: settings);
    await _openSheet(tester);
    await tester.tap(_pair('blue_red'));
    await tester.pumpAndSettle();

    expect(settings.calls, isEmpty);
  });

  testWidgets('"Khôi phục mặc định" applies and saves the default id', (
    tester,
  ) async {
    final settings = FakeUserSettingsRepository(
      const UserSettings(incomeExpenseColors: 'blue_orange'),
    );
    await _pump(tester, settings: settings);
    expect(
      _colors(tester).expenseText,
      incomeExpensePairNamed('blue_orange')!.light.expenseText,
    );

    await _openSheet(tester);
    expect(find.text(vi.incomeExpenseColorsReset), findsOneWidget);
    await tester.tap(find.byKey(_resetKey));
    await tester.pumpAndSettle();

    expect(settings.calls.single.value, defaultIncomeExpensePairId);
    expect(settings.settings?.incomeExpenseColors, 'green_red');
    expect(
      _colors(tester).incomeText,
      defaultIncomeExpensePair.light.incomeText,
    );
  });

  testWidgets('an unknown stored id shows the default pair and keeps the '
      'value', (tester) async {
    final settings = FakeUserSettingsRepository(
      const UserSettings(incomeExpenseColors: 'zzz'),
    );
    await _pump(tester, settings: settings);

    expect(
      _colors(tester).incomeText,
      defaultIncomeExpensePair.light.incomeText,
    );
    expect(settings.settings?.incomeExpenseColors, 'zzz');
    expect(settings.calls, isEmpty);
  });

  testWidgets('a refused save shows the snackbar', (tester) async {
    final settings = FakeUserSettingsRepository()
      ..resultFor = (_) => const Err(SyncRejectedFailure());
    await _pump(tester, settings: settings);
    await _openSheet(tester);
    await tester.tap(_pair('blue_red'));
    await tester.pumpAndSettle();

    expect(find.text(vi.settingsSaveFailed), findsOneWidget);
  });

  testWidgets('the English row and sheet use the English strings', (
    tester,
  ) async {
    await _pump(
      tester,
      settings: FakeUserSettingsRepository(),
      locale: const Locale('en'),
    );
    await _openSheet(tester);

    expect(find.text(en.incomeExpenseColorsTitle), findsNWidgets(2));
    expect(find.text(en.incomeExpenseColorsReset), findsOneWidget);
    expect(find.text(en.incomeExpenseColorsPairBlueOrange), findsOneWidget);
  });

  testWidgets('the sheet holds at 200% text size on a phone', (tester) async {
    await _pump(tester, settings: FakeUserSettingsRepository(), textScale: 2);
    await _openSheet(tester);

    expect(tester.takeException(), isNull);
    expect(_pair('blue_orange'), findsOneWidget);
  });

  testWidgets('on an expanded window the picker is a dialog: pick, reset '
      'and close', (tester) async {
    final settings = FakeUserSettingsRepository();
    await _pump(tester, settings: settings, size: const Size(1280, 800));
    await _openSheet(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(_pair('red_green'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(settings.calls.single.value, 'red_green');

    await _openSheet(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.byKey(_resetKey));
    await tester.pumpAndSettle();
    expect(settings.calls, hasLength(2));
    expect(settings.calls.last.value, defaultIncomeExpensePairId);

    await _openSheet(tester);
    await tester.tap(find.text(vi.commonClose));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(settings.calls, hasLength(2));
  });

  testWidgets('the sheet golden, light', (tester) async {
    await _pump(tester, settings: FakeUserSettingsRepository());
    await _openSheet(tester);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/income_expense_colors_sheet.png',
      ),
    );
  }, skip: Platform.operatingSystem != 'windows');
}
