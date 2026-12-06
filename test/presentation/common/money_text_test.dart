import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/theme_harness.dart';

const String nbsp = ' ';

final AppLocalizations vi = lookupAppLocalizations(const Locale('vi'));
final AppLocalizations en = lookupAppLocalizations(const Locale('en'));

/// [child] in the light theme, in [language].
Widget _app(Widget child, {AppLanguage language = AppLanguage.vi}) =>
    MaterialApp(
      theme: buildAppTheme(Brightness.light),
      locale: Locale(language.code),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('formatSignedMoney', () {
    test('income +, expense −, refund +, transfer and neutral plain', () {
      String signed(int minor, AmountTone tone) =>
          formatSignedMoney(Money(minor, 'VND'), tone, AppLanguage.vi);
      expect(signed(392000, AmountTone.expense), '−392.000$nbsp₫');
      expect(signed(5000000, AmountTone.income), '+5.000.000$nbsp₫');
      expect(signed(-25000, AmountTone.expense), '+25.000$nbsp₫');
      expect(signed(-25000, AmountTone.income), '−25.000$nbsp₫');
      expect(signed(1000, AmountTone.transfer), '1.000$nbsp₫');
      expect(signed(-1000, AmountTone.transfer), '−1.000$nbsp₫');
      expect(signed(-200000, AmountTone.neutral), '−200.000$nbsp₫');
      expect(signed(200000, AmountTone.neutral), '200.000$nbsp₫');
      for (final tone in AmountTone.values) {
        expect(signed(0, tone), '0$nbsp₫');
      }
    });

    test('English keeps the symbol after the sign', () {
      expect(
        formatSignedMoney(
          const Money(150050, 'USD'),
          AmountTone.income,
          AppLanguage.en,
        ),
        r'+US$1,500.50',
      );
      expect(
        formatSignedMoney(
          const Money(392000, 'VND'),
          AmountTone.expense,
          AppLanguage.en,
        ),
        '−₫392,000',
      );
    });
  });

  group('spokenMoney', () {
    test('number and currency name; a negative amount says âm / minus', () {
      expect(
        spokenMoney(vi, AppLanguage.vi, const Money(392000, 'VND')),
        '392.000 đồng',
      );
      expect(
        spokenMoney(en, AppLanguage.en, const Money(392000, 'VND')),
        '392,000 dong',
      );
      expect(
        spokenMoney(vi, AppLanguage.vi, const Money(-200000, 'VND')),
        'âm 200.000 đồng',
      );
      expect(
        spokenMoney(en, AppLanguage.en, const Money(-200000, 'VND')),
        'minus 200,000 dong',
      );
      expect(
        spokenMoney(vi, AppLanguage.vi, const Money(150050, 'USD')),
        '1.500,50 đô la Mỹ',
      );
      expect(
        spokenMoney(en, AppLanguage.en, const Money(150000, 'USD')),
        '1,500 US dollars',
      );
      expect(
        spokenMoney(vi, AppLanguage.vi, const Money(1000, 'EUR')),
        '10 euro',
      );
      expect(
        spokenMoney(en, AppLanguage.en, const Money(1000, 'EUR')),
        '10 euros',
      );
      expect(
        spokenMoney(en, AppLanguage.en, const Money(1000, 'THB')),
        '10 THB',
      );
    });
  });

  group('amountSpokenLabel', () {
    const cases = <(int, AmountTone, String, String)>[
      (392000, AmountTone.expense, 'Chi 392.000 đồng', 'Expense 392,000 dong'),
      (
        5000000,
        AmountTone.income,
        'Thu 5.000.000 đồng',
        'Income 5,000,000 dong',
      ),
      (
        -25000,
        AmountTone.expense,
        'Hoàn tiền 25.000 đồng',
        'Refund 25,000 dong',
      ),
      (
        -25000,
        AmountTone.income,
        'Giảm thu 25.000 đồng',
        'Income reversal 25,000 dong',
      ),
      (
        1000000,
        AmountTone.transfer,
        'Chuyển khoản 1.000.000 đồng',
        'Transfer 1,000,000 dong',
      ),
      (-200000, AmountTone.neutral, 'âm 200.000 đồng', 'minus 200,000 dong'),
      (0, AmountTone.income, 'Thu 0 đồng', 'Income 0 dong'),
    ];
    for (final (minor, tone, inVietnamese, inEnglish) in cases) {
      test('$minor $tone', () {
        final money = Money(minor, 'VND');
        expect(
          amountSpokenLabel(vi, AppLanguage.vi, money, tone),
          inVietnamese,
        );
        expect(amountSpokenLabel(en, AppLanguage.en, money, tone), inEnglish);
      });
    }
  });

  group('MoneyText', () {
    Text shown(WidgetTester tester) => tester.widget<Text>(
      find.descendant(of: find.byType(MoneyText), matching: find.byType(Text)),
    );

    final colors = AppColors.defaultLight;

    const table = <(int, AmountTone, String, String)>[
      (392000, AmountTone.expense, '−392.000$nbsp₫', 'expense-text'),
      (5000000, AmountTone.income, '+5.000.000$nbsp₫', 'income-text'),
      (-25000, AmountTone.expense, '+25.000$nbsp₫', 'income-text'),
      (-25000, AmountTone.income, '−25.000$nbsp₫', 'expense-text'),
      (1000000, AmountTone.transfer, '1.000.000$nbsp₫', 'transfer'),
      (-200000, AmountTone.neutral, '−200.000$nbsp₫', 'expense-text'),
      (200000, AmountTone.neutral, '200.000$nbsp₫', 'on-surface'),
    ];
    for (final (minor, tone, text, color) in table) {
      testWidgets('$minor $tone: "$text" in $color, tabular', (tester) async {
        await tester.pumpWidget(
          _app(
            MoneyText(
              Money(minor, 'VND'),
              language: AppLanguage.vi,
              tone: tone,
            ),
          ),
        );
        final widget = shown(tester);
        expect(widget.data, text);
        expect(widget.style?.color, colors[color]);
        expect(
          widget.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
      });
    }

    testWidgets('a neutral amount takes the colour of its style', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          MoneyText(
            const Money(3600000, 'VND'),
            language: AppLanguage.vi,
            style: TextStyle(color: colors.primary),
          ),
        ),
      );
      expect(shown(tester).style?.color, colors.primary);
    });

    testWidgets('reads the label built from the value, in its language', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final language in AppLanguage.values) {
        await tester.pumpWidget(
          _app(
            MoneyText(
              const Money(392000, 'VND'),
              language: language,
              tone: AmountTone.expense,
            ),
            language: language,
          ),
        );
        final label = language == AppLanguage.vi
            ? 'Chi 392.000 đồng'
            : 'Expense 392,000 dong';
        final data = tester
            .getSemantics(find.byType(MoneyText))
            .getSemanticsData();
        expect(data.label, label);
        expect(data.attributedLabel.attributes, [
          isA<LocaleStringAttribute>()
              .having((a) => a.locale, 'locale', Locale(language.code))
              .having(
                (a) => a.range,
                'range',
                TextRange(start: 0, end: label.length),
              ),
        ]);
        // The characters − and ₫ are not read.
        expect(find.bySemanticsLabel(RegExp('₫')), findsNothing);
      }
      handle.dispose();
    });

    testWidgets('semanticsLabel replaces the built label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const MoneyText(
            Money(392000, 'VND'),
            language: AppLanguage.vi,
            tone: AmountTone.expense,
            semanticsLabel: '392.000 đồng',
          ),
        ),
      );
      expect(find.bySemanticsLabel('392.000 đồng'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('dark theme uses the dark text colours', (tester) async {
      setUpTestView(tester, brightness: Brightness.dark);
      await tester.pumpWidget(
        themedApp(
          home: const Scaffold(
            body: MoneyText(
              Money(392000, 'VND'),
              language: AppLanguage.vi,
              tone: AmountTone.expense,
            ),
          ),
        ),
      );
      final context = tester.element(find.byType(MoneyText));
      expect(shown(tester).style?.color, context.appColors.expenseText);
      expect(shown(tester).style?.color, AppColors.defaultDark.expenseText);
    });
  });
}
