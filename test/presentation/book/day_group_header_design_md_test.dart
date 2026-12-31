import 'dart:io';

import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show appLocalizationsDelegates;
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/contrast.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';
import '../../support/theme_harness.dart';

final CalendarDay _today = CalendarDay(2026, 11, 28); // a Saturday
final CalendarDay _sunday = CalendarDay(2026, 11, 29);
final CalendarDay _monday = CalendarDay(2026, 11, 23);

Widget _header(
  CalendarDay day, {
  bool record = false,
  bool account = false,
  bool showMonth = false,
  bool wide = false,
  int? closing,
  int income = 5000000,
  int expense = 392000,
  void Function(FocusNode)? onRecord,
}) => Scaffold(
  body: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: DayGroupHeader(
      day: day,
      today: _today,
      income: income,
      expense: expense,
      currency: 'VND',
      language: AppLanguage.vi,
      account: account,
      showMonth: showMonth,
      wide: wide,
      closingBalance: closing,
      onRecord: record ? (onRecord ?? (_) {}) : null,
    ),
  ),
);

/// Compares the constants of `day-group-header` with the DESIGN.md
/// frontmatter, and checks the band: the weekday, today, the balance, who may
/// record, the colours in every theme.
void main() {
  final frontmatter = readDesignFrontmatter();
  final components = frontmatter['components'] as YamlMap;
  final header = components['day-group-header'] as YamlMap;

  test('day-group-header constants match the frontmatter', () {
    expect(parsePx(header['minHeight']), DayGroupHeaderTokens.minHeight);
    expect(header['padding'], '{spacing.space-sm} {spacing.space-md}');
    expect(header['gap'], '{spacing.space-sm-md}');
    expect(header['background'], '{colors.primary-fixed}');
    expect(header['backgroundOpacity'], DayGroupHeaderTokens.backgroundOpacity);
    expect(header['backgroundDark'], '{colors.primary}');
    expect(
      header['backgroundOpacityDark'],
      DayGroupHeaderTokens.backgroundOpacityDark,
    );
    expect(header['hairline'], '{colors.primary}');
    expect(header['hairlineOpacity'], DayGroupHeaderTokens.hairlineOpacity);
    expect(
      header['hairlineOpacityDark'],
      DayGroupHeaderTokens.hairlineOpacityDark,
    );
    expect(parsePx(header['tileSize']), DayGroupHeaderTokens.tileSize);
    expect(parsePx(header['tileRadius']), DayGroupHeaderTokens.tileRadius);
    expect(header['tileBackground'], '{colors.primary}');
    expect(header['tileForeground'], '{colors.on-primary}');
    expect(header['closingBalancePositive'], '{colors.income-text}');
    expect(header['closingBalanceNegative'], '{colors.expense-text}');
    expect(header['subtotalIncome'], '{colors.income-text}');
    expect(header['subtotalExpense'], '{colors.expense-text}');
    expect(header['stateLayer'], '{colors.primary}');
    expect(header['stateLayerOpacity'], DayGroupHeaderTokens.stateLayerOpacity);
    expect(header['focus'], '{components.focus-ring}');
    expect(header['numerals'], 'tabular-nums');
  });

  testWidgets('the weekday with its number, today, the month when asked', (
    tester,
  ) async {
    setUpTestView(tester);
    String weekday() => tester
        .widget<Text>(find.byKey(const ValueKey('day-heading-weekday')))
        .data!;
    await tester.pumpWidget(themedApp(home: _header(_monday)));
    expect(weekday(), 'Thứ 2');
    expect(find.text('23'), findsOneWidget);
    await tester.pumpWidget(themedApp(home: _header(_sunday)));
    expect(weekday(), 'Chủ nhật');
    await tester.pumpWidget(themedApp(home: _header(_today)));
    expect(weekday(), 'Thứ 7 · Hôm nay');
    await tester.pumpWidget(themedApp(home: _header(_monday, showMonth: true)));
    expect(weekday(), 'Thứ 2 · 11/2026');
    await tester.pumpWidget(
      themedApp(home: _header(_monday), locale: const Locale('en')),
    );
    expect(weekday(), 'Monday');
  });

  testWidgets('who may record: the button and the hint; otherwise '
      'a heading only', (tester) async {
    setUpTestView(tester);
    final semantics = tester.ensureSemantics();
    final opened = <FocusNode>[];
    await tester.pumpWidget(
      themedApp(home: _header(_today, record: true, onRecord: opened.add)),
    );
    expect(
      tester.getSize(find.byType(DayGroupHeader)).height,
      greaterThanOrEqualTo(DayGroupHeaderTokens.minHeight),
    );
    final node = tester.getSemantics(
      find.bySemanticsLabel(
        'Thứ Bảy, 28/11/2026, hôm nay. Thu 5.000.000 đồng, Chi 392.000 đồng',
      ),
    );
    expect(
      node,
      isSemantics(isHeader: true, isButton: true, hasTapAction: true),
    );
    await tester.tap(find.byType(DayGroupHeader));
    expect(opened, hasLength(1));

    await tester.pumpWidget(themedApp(home: _header(_today)));
    expect(find.byType(InkWell), findsNothing);
    expect(
      tester.getSemantics(
        find.bySemanticsLabel(
          'Thứ Bảy, 28/11/2026, hôm nay. Thu 5.000.000 đồng, Chi 392.000 đồng',
        ),
      ),
      isSemantics(isHeader: true, isButton: false),
    );
    semantics.dispose();
  });

  testWidgets('Enter on the focused heading records, like a tap', (
    tester,
  ) async {
    setUpTestView(tester);
    final opened = <FocusNode>[];
    await tester.pumpWidget(
      themedApp(home: _header(_monday, record: true, onRecord: opened.add)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, hasLength(1));
    expect(opened.single.hasFocus, isTrue);
  });

  testWidgets('money account details: in, out and the closing balance, read '
      'as one sentence', (tester) async {
    setUpTestView(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      themedApp(home: _header(_monday, account: true, closing: -1500)),
    );
    expect(
      find.byKey(ValueKey('account-detail-day-closing-${_monday.iso}')),
      findsOneWidget,
    );
    // Only the number, red below 0; the words are for screen readers.
    expect(find.textContaining('Số dư'), findsNothing);
    final balance = tester.widget<Text>(
      find.byKey(ValueKey('account-detail-day-closing-${_monday.iso}')),
    );
    expect(balance.data, '−1.500\u00a0₫');
    final colors = AppColors.light.withColorScheme(
      colorSchemeFor(defaultColorScheme, Brightness.light),
    );
    expect(balance.style!.color, colors.expenseText);
    expect(
      find.bySemanticsLabel(
        'Thứ Hai, 23/11/2026. Tiền vào 5.000.000 đồng, '
        'Tiền ra 392.000 đồng, Số dư cuối âm 1.500 đồng',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the book: the balance in income-text, read after the totals; '
      'beside the weekday when wide, under it otherwise', (tester) async {
    setUpTestView(tester, size: const Size(900, 600));
    final semantics = tester.ensureSemantics();
    final balance = find.byKey(
      ValueKey('account-detail-day-closing-${_monday.iso}'),
    );
    final weekday = find.byKey(const ValueKey('day-heading-weekday'));
    await tester.pumpWidget(themedApp(home: _header(_monday, closing: 1500)));
    final colors = AppColors.light.withColorScheme(
      colorSchemeFor(defaultColorScheme, Brightness.light),
    );
    expect(tester.widget<Text>(balance).style!.color, colors.incomeText);
    expect(
      tester.getTopLeft(balance).dy,
      greaterThan(tester.getTopLeft(weekday).dy + 10),
    );
    expect(
      find.bySemanticsLabel(
        'Thứ Hai, 23/11/2026. Thu 5.000.000 đồng, Chi 392.000 đồng. '
        'Số dư cuối ngày: 1.500 đồng',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(
      themedApp(home: _header(_monday, closing: 1500, wide: true)),
    );
    expect(
      tester.getCenter(balance).dy,
      moreOrLessEquals(tester.getCenter(weekday).dy, epsilon: 3),
    );
    semantics.dispose();
  });

  testWidgets('a total at 0 is left out', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(
      themedApp(home: _header(_monday, income: 0, expense: 0)),
    );
    expect(find.byKey(const ValueKey('day-heading-income')), findsNothing);
    expect(find.byKey(const ValueKey('day-heading-expense')), findsNothing);
  });

  testWidgets('the totals end at the right edge of the content, on one line '
      'and under the day side when they do not fit', (tester) async {
    setUpTestView(tester, size: const Size(800, 600));
    await tester.pumpWidget(themedApp(home: _header(_monday)));
    final box = tester.getRect(find.byType(DayGroupHeader));
    final expense = tester.getRect(
      find.byKey(const ValueKey('day-heading-expense')),
    );
    // 16 of content padding at each side of the heading.
    expect(expense.right, moreOrLessEquals(box.right - 16, epsilon: 0.5));
    final income = tester.getRect(
      find.byKey(const ValueKey('day-heading-income')),
    );
    final number = tester.getRect(
      find.byKey(const ValueKey('day-heading-number')),
    );
    expect(income.center.dy, moreOrLessEquals(number.center.dy, epsilon: 20));

    setUpTestView(tester, size: const Size(320, 600), textScale: 2);
    await tester.pumpWidget(themedApp(home: _header(_today, record: true)));
    final narrow = tester.getRect(find.byType(DayGroupHeader));
    final narrowExpense = tester.getRect(
      find.byKey(const ValueKey('day-heading-expense')),
    );
    expect(
      narrowExpense.right,
      moreOrLessEquals(narrow.right - 16, epsilon: 0.5),
    );
    expect(
      narrowExpense.top,
      greaterThan(
        tester.getRect(find.byKey(const ValueKey('day-heading-number'))).top,
      ),
    );
  });

  for (final width in [320.0, 360.0, 600.0, 1024.0, 1600.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('width $width at ${scale * 100}% text: nothing overflows, '
          'every part is shown', (tester) async {
        setUpTestView(tester, size: Size(width, 800), textScale: scale);
        for (final account in [false, true]) {
          await tester.pumpWidget(
            themedApp(
              home: _header(
                _today,
                record: true,
                account: account,
                closing: account ? -123456789 : null,
                income: 123456789000,
                expense: 987654321,
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          for (final key in const [
            'day-heading-number',
            'day-heading-income',
            'day-heading-expense',
          ]) {
            final rect = tester.getRect(find.byKey(ValueKey(key)));
            expect(rect.left, greaterThanOrEqualTo(0), reason: key);
            expect(rect.right, lessThanOrEqualTo(width), reason: key);
          }
        }
      });
    }
  }

  // The figures and the weekday on the band, the number on the tile, in every
  // theme and pair of income and expense colours, light and dark.
  for (final theme in colorThemes) {
    for (final brightness in Brightness.values) {
      test('${theme.name} ${brightness.name}: the heading contrast', () {
        final base = brightness == Brightness.light
            ? AppColors.light
            : AppColors.dark;
        final colors = base.withColorScheme(
          colorSchemeFor(theme.scheme, brightness),
        );
        final dark = brightness == Brightness.dark;
        final band = Color.alphaBlend(
          dark
              ? colors.primary.withValues(
                  alpha: DayGroupHeaderTokens.backgroundOpacityDark,
                )
              : colors.primaryFixed.withValues(
                  alpha: DayGroupHeaderTokens.backgroundOpacity,
                ),
          colors.surfaceContainerLowest,
        );
        for (final (name, foreground, background) in [
          ('weekday', colors.onSurface, band),
          ('tile', colors.onPrimary, colors.primary),
          for (final pair in incomeExpensePairs) ...[
            (
              'income ${pair.id}',
              (dark ? pair.dark : pair.light).incomeText,
              band,
            ),
            (
              'expense ${pair.id}',
              (dark ? pair.dark : pair.light).expenseText,
              band,
            ),
          ],
        ]) {
          expect(
            contrastRatio(foreground, background),
            greaterThanOrEqualTo(4.5),
            reason: '$name in ${theme.name} ${brightness.name}',
          );
        }
      });
    }
  }

  // Sunday, Saturday, a weekday and today, in a theme that is not the
  // default.
  testWidgets('golden: the headings in the sakura theme', (tester) async {
    setUpTestView(tester, size: const Size(360, 360));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light, colorTheme: FlexScheme.sakura),
        locale: const Locale('vi'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Column(
            children: [
              for (final day in [_sunday, _today, _monday])
                DayGroupHeader(
                  day: day,
                  today: _today,
                  income: day == _today ? 5000000 : 0,
                  expense: 392000,
                  currency: 'VND',
                  language: AppLanguage.vi,
                  onRecord: (_) {},
                ),
              DayGroupHeader(
                day: CalendarDay(2026, 11, 24),
                today: CalendarDay(2026, 11, 24),
                income: 0,
                expense: 0,
                currency: 'VND',
                language: AppLanguage.vi,
              ),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/day_group_header_sakura.png',
      ),
    );
  }, skip: !{'linux', 'windows'}.contains(Platform.operatingSystem));
}
