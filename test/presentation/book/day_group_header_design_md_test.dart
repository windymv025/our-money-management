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
import 'package:our_money/presentation/theme/app_typography.dart';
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
      closingBalance: closing,
      onRecord: record ? (onRecord ?? (_) {}) : null,
    ),
  ),
);

Color _chipColor(WidgetTester tester, CalendarDay day) =>
    ((tester
                .widget<DecoratedBox>(
                  find.byKey(ValueKey('day-heading-chip-${day.iso}')),
                )
                .decoration)
            as BoxDecoration)
        .color!;

Color _chipTextColor(WidgetTester tester, CalendarDay day, String label) =>
    tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(ValueKey('day-heading-chip-${day.iso}')),
            matching: find.text(label),
          ),
        )
        .style!
        .color!;

/// Compares the constants of `day-group-header` with the DESIGN.md
/// frontmatter, and checks the heading: the chip by weekday, today, who may
/// record, the colours in every theme.
void main() {
  final frontmatter = readDesignFrontmatter();
  final components = frontmatter['components'] as YamlMap;
  final header = components['day-group-header'] as YamlMap;

  test('day-group-header constants match the frontmatter', () {
    expect(parsePx(header['minHeight']), DayGroupHeaderTokens.minHeight);
    expect(header['padding'], '{spacing.space-sm} {spacing.space-md}');
    expect(header['gap'], '{spacing.space-sm}');
    expect(header['dayNumberTypography'], '{typography.headline-lg}');
    expect(header['dayNumberColor'], '{colors.on-surface}');
    expect(header['todayDayNumberColor'], '{colors.primary}');
    expect(header['weekdayChipTypography'], '{typography.label-sm}');
    expect(header['weekdayChipRadius'], '{rounded.sm}');
    expect(
      header['weekdayChipPadding'],
      '{spacing.space-2xs} {spacing.space-xs}',
    );
    expect(
      header['weekdayChipBackground'],
      '{colors.surface-container-highest}',
    );
    expect(header['weekdayChipForeground'], '{colors.on-surface-variant}');
    expect(header['sundayChipBackground'], '{colors.error-container}');
    expect(header['sundayChipForeground'], '{colors.on-error-container}');
    expect(header['saturdayChipBackground'], '{colors.primary-fixed}');
    expect(
      header['saturdayChipForeground'],
      '{colors.on-primary-fixed-variant}',
    );
    expect(header['monthYearTypography'], '{typography.body-sm}');
    expect(header['monthYearColor'], '{colors.on-surface-variant}');
    expect(header['todayLabelTypography'], '{typography.label-md}');
    expect(header['todayLabelColor'], '{colors.primary}');
    expect(header['subtotalTypography'], '{typography.label-md}');
    expect(header['subtotalIncome'], '{colors.income-text}');
    expect(header['subtotalExpense'], '{colors.expense-text}');
    expect(header['closingBalanceTypography'], '{typography.body-sm}');
    expect(header['closingBalanceColor'], '{colors.on-surface-variant}');
    expect(header['addIcon'], 'add_circle');
    expect(parsePx(header['addIconSize']), DayGroupHeaderTokens.addIconSize);
    expect(header['addIconColor'], '{colors.primary}');
    expect(header['hoverBackground'], '{colors.surface-container-low}');
    expect(header['pressedBackground'], '{colors.surface-container-low}');
    expect(header['radius'], '{rounded.md}');
    expect(header['focus'], '{components.focus-ring}');
    expect(header['numerals'], 'tabular-nums');
  });

  test('the typography the heading uses has the sizes of the frontmatter', () {
    final typography = frontmatter['typography'] as YamlMap;
    for (final (token, style) in [
      ('headline-lg', AppTypography.headlineLg),
      ('label-sm', AppTypography.labelSm),
      ('body-sm', AppTypography.bodySm),
      ('label-md', AppTypography.labelMd),
    ]) {
      expect(
        parsePx((typography[token] as YamlMap)['fontSize']),
        style.fontSize,
        reason: token,
      );
    }
  });

  testWidgets('the chip: Sunday error-container, Saturday primary-fixed, '
      'the other days neutral; the number of today is primary', (tester) async {
    setUpTestView(tester);
    final colors = AppColors.light.withColorScheme(
      colorSchemeFor(defaultColorScheme, Brightness.light),
    );
    for (final (day, label, background, foreground) in [
      (_sunday, 'CN', colors.errorContainer, colors.onErrorContainer),
      (_today, 'T7', colors.primaryFixed, colors.onPrimaryFixedVariant),
      (_monday, 'T2', colors.surfaceContainerHighest, colors.onSurfaceVariant),
    ]) {
      await tester.pumpWidget(themedApp(home: _header(day)));
      expect(_chipColor(tester, day), background, reason: label);
      expect(_chipTextColor(tester, day, label), foreground, reason: label);
    }

    Color numberColor() => tester
        .widget<Text>(find.byKey(const ValueKey('day-heading-number')))
        .style!
        .color!;
    await tester.pumpWidget(themedApp(home: _header(_today)));
    expect(numberColor(), colors.primary);
    expect(find.text('Hôm nay'), findsOneWidget);
    expect(find.text('11.2026'), findsOneWidget);
    await tester.pumpWidget(themedApp(home: _header(_monday)));
    expect(numberColor(), colors.onSurface);
    expect(find.text('Hôm nay'), findsNothing);
  });

  testWidgets('English: the chip reads Sun … Sat', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(
      themedApp(home: _header(_sunday), locale: const Locale('en')),
    );
    expect(find.text('Sun'), findsOneWidget);
    await tester.pumpWidget(
      themedApp(home: _header(_monday), locale: const Locale('en')),
    );
    expect(find.text('Mon'), findsOneWidget);
  });

  testWidgets('who may record: the icon, the button and the hint; otherwise '
      'a heading only', (tester) async {
    setUpTestView(tester);
    final semantics = tester.ensureSemantics();
    final opened = <FocusNode>[];
    await tester.pumpWidget(
      themedApp(home: _header(_today, record: true, onRecord: opened.add)),
    );
    expect(find.byKey(const ValueKey('day-heading-add')), findsOneWidget);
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
    expect(find.byKey(const ValueKey('day-heading-add')), findsNothing);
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
    expect(find.textContaining('Số dư cuối ngày'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Thứ Hai, 23/11/2026. Tiền vào 5.000.000 đồng, '
        'Tiền ra 392.000 đồng, Số dư cuối âm 1.500 đồng',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the totals keep their place at 0, signed', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(
      themedApp(home: _header(_monday, income: 0, expense: 0)),
    );
    expect(find.textContaining('+0'), findsOneWidget);
    expect(find.textContaining('−0'), findsOneWidget);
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
            'day-heading-add',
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

  // Chip text on chip, month.year on the screen and the icon on the screen,
  // in every theme the user can choose, light and dark.
  for (final theme in colorThemes) {
    for (final brightness in Brightness.values) {
      test('${theme.name} ${brightness.name}: the heading contrast', () {
        final base = brightness == Brightness.light
            ? AppColors.light
            : AppColors.dark;
        final colors = base.withColorScheme(
          colorSchemeFor(theme.scheme, brightness),
        );
        for (final (name, foreground, background, minimum) in [
          ('Sunday chip', colors.onErrorContainer, colors.errorContainer, 4.5),
          (
            'Saturday chip',
            colors.onPrimaryFixedVariant,
            colors.primaryFixed,
            4.5,
          ),
          (
            'weekday chip',
            colors.onSurfaceVariant,
            colors.surfaceContainerHighest,
            4.5,
          ),
          ('month.year', colors.onSurfaceVariant, colors.surface, 4.5),
          ('Hôm nay', colors.primary, colors.surface, 4.5),
          ('add icon', colors.primary, colors.surface, 3.0),
        ]) {
          expect(
            contrastRatio(foreground, background),
            greaterThanOrEqualTo(minimum),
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
