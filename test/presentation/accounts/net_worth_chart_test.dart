import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/reports/net_worth.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/net_worth_chart.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

final AppLocalizations vi = lookupAppLocalizations(const Locale('vi'));

String _money(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

NetWorthPoint _point(int month, int assets, int debt) => NetWorthPoint(
  period: periodOf(CalendarDay(2026, month, 15), startDay: 1),
  assets: assets,
  debt: debt,
);

Future<void> _pump(
  WidgetTester tester,
  List<NetWorthPoint> points, {
  double textScale = 1,
}) => tester.pumpWidget(
  MaterialApp(
    theme: buildAppTheme(Brightness.light),
    locale: const Locale('vi'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: appLocalizationsDelegates,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: SingleChildScrollView(
          child: NetWorthChart(
            points: points,
            currency: 'VND',
            language: AppLanguage.vi,
          ),
        ),
      ),
    ),
  ),
);

Text _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key)));

void main() {
  testWidgets('the summary says today and the rise from the last period', (
    tester,
  ) async {
    await _pump(tester, [_point(10, 8000000, 1000000), _point(11, 9000000, 0)]);
    expect(
      _text(tester, 'net-worth-summary').data,
      vi.netWorthSummary('up', _money(9000000), _money(2000000)),
    );
    // The title and the legend of the net worth line.
    expect(find.text(vi.netWorthTitle), findsNWidgets(2));
    expect(find.byKey(const ValueKey('net-worth-lines')), findsOneWidget);
    expect(find.text(vi.netWorthScopeNote), findsOneWidget);
  });

  testWidgets('a fall, no change and a single period', (tester) async {
    await _pump(tester, [_point(10, 9000000, 0), _point(11, 5000000, 0)]);
    expect(
      _text(tester, 'net-worth-summary').data,
      vi.netWorthSummary('down', _money(5000000), _money(4000000)),
    );
    await _pump(tester, [_point(10, 5000000, 0), _point(11, 5000000, 0)]);
    expect(
      _text(tester, 'net-worth-summary').data,
      vi.netWorthSummary('same', _money(5000000), _money(0)),
    );
    await _pump(tester, [_point(11, 5000000, 0)]);
    expect(
      _text(tester, 'net-worth-summary').data,
      vi.netWorthSummary('none', _money(5000000), _money(0)),
    );
  });

  testWidgets('the legend has the three values of today', (tester) async {
    await _pump(tester, [_point(11, 10000000, 50000000)]);
    for (final (key, value) in [
      ('net', -40000000),
      ('assets', 10000000),
      ('debt', 50000000),
    ]) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('net-worth-legend-$key')),
          matching: find.text(_money(value)),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('"Xem dạng bảng" shows a row per period, newest first', (
    tester,
  ) async {
    await _pump(tester, [
      _point(9, 100, 0),
      _point(10, 200, 50),
      _point(11, 300, 0),
    ]);
    expect(find.byKey(const ValueKey('net-worth-table')), findsNothing);
    await tester.tap(find.text(vi.reportsShowTable));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('net-worth-table')), findsOneWidget);
    expect(find.byKey(const ValueKey('net-worth-lines')), findsNothing);
    for (final index in [0, 1, 2]) {
      expect(find.byKey(ValueKey('net-worth-row-$index')), findsOneWidget);
    }
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('net-worth-row-2'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('net-worth-row-0'))).dy,
      ),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('net-worth-row-1')),
        matching: find.text(_money(150)),
      ),
      findsOneWidget,
    );
    expect(find.text(vi.reportsShowChart), findsOneWidget);
    await tester.tap(find.text(vi.reportsShowChart));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('net-worth-lines')), findsOneWidget);
  });

  testWidgets('large text stacks the table without overflow', (tester) async {
    await _pump(tester, [
      _point(10, 200, 50),
      _point(11, 300, 0),
    ], textScale: 2);
    await tester.tap(find.text(vi.reportsShowTable));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
