import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/categories/category_icon_picker.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/theme_harness.dart';

/// A button that opens the picker and shows the choice it returns.
class _Host extends StatefulWidget {
  const new({this.current, this.kind = TransactionKind.expense});

  final String? current;
  final TransactionKind kind;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  String result = 'none yet';

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextButton(
        key: const ValueKey('open'),
        onPressed: () async {
          final choice = await showCategoryIconPicker(
            context,
            current: widget.current,
            kind: widget.kind,
          );
          setState(
            () => result = choice == null ? 'dismissed' : '${choice.key}',
          );
        },
        child: const Text('open'),
      ),
      Text(result, key: const ValueKey('result')),
    ],
  );
}

Future<void> _open(
  WidgetTester tester, {
  String? current,
  Locale locale = fallbackLocale,
  CategoryIconStyle style = CategoryIconStyle.byCategory,
  TransactionKind kind = TransactionKind.expense,
}) async {
  setUpTestView(tester, size: const Size(360, 800), locales: [locale]);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [categoryIconStyleProvider.overrideWithValue(style)],
      child: MaterialApp(
        theme: buildAppTheme(Brightness.light),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: Scaffold(
          body: _Host(current: current, kind: kind),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
}

String _result(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('result'))).data!;

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('shows the title, a search field, the none tile and groups', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text(vi.categoryIconPickerTitle), findsOneWidget);
    expect(find.byKey(categoryIconSearchKey), findsOneWidget);
    expect(find.byKey(categoryIconNoneKey), findsOneWidget);
    expect(find.text(vi.categoryIconGroupFood), findsOneWidget);
    expect(find.byKey(categoryIconTileKey('fork-knife')), findsOneWidget);
  });

  testWidgets('choosing an icon returns its key', (tester) async {
    await _open(tester, current: 'bus');
    await tester.tap(find.byKey(categoryIconTileKey('fork-knife')));
    await tester.pumpAndSettle();
    expect(_result(tester), 'fork-knife');
  });

  testWidgets('"Không icon" returns no key; dismissing returns no choice', (
    tester,
  ) async {
    await _open(tester, current: 'bus');
    await tester.tap(find.byKey(categoryIconNoneKey));
    await tester.pumpAndSettle();
    expect(_result(tester), 'null');

    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(_result(tester), 'dismissed');
  });

  testWidgets('only the chosen tile has the check badge', (tester) async {
    await _open(tester, current: 'bus');
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _open(tester);
    // Nothing chosen: "Không icon" has the check.
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(categoryIconNoneKey),
        matching: find.byIcon(Symbols.check_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets('searches by Vietnamese name without diacritics, by English '
      'name and by key', (tester) async {
    await _open(tester);
    final search = find.byKey(categoryIconSearchKey);
    await tester.enterText(search, 'xe may');
    await tester.pump(categoryIconSearchDebounce);
    await tester.pumpAndSettle();
    expect(find.byKey(categoryIconTileKey('motorcycle')), findsOneWidget);
    expect(find.byKey(categoryIconTileKey('bus')), findsNothing);

    await tester.enterText(search, 'Bus');
    await tester.pump(categoryIconSearchDebounce);
    await tester.pumpAndSettle();
    expect(find.byKey(categoryIconTileKey('bus')), findsOneWidget);

    await tester.enterText(search, 'fork');
    await tester.pump(categoryIconSearchDebounce);
    await tester.pumpAndSettle();
    expect(find.byKey(categoryIconTileKey('fork-knife')), findsOneWidget);

    await tester.enterText(search, 'zzzz');
    await tester.pump(categoryIconSearchDebounce);
    await tester.pumpAndSettle();
    expect(find.text(vi.categoryIconPickerEmpty), findsOneWidget);
    expect(find.byKey(categoryIconNoneKey), findsOneWidget);
  });

  testWidgets('typing quickly filters the grid once, after a pause', (
    tester,
  ) async {
    await _open(tester);
    final search = find.byKey(categoryIconSearchKey);
    for (var length = 1; length <= 5; length++) {
      await tester.enterText(search, 'zzzzz'.substring(0, length));
      await tester.pump(const Duration(milliseconds: 40));
    }
    // 200 ms in, the last key is 40 ms old: the grid still shows all icons.
    expect(find.text(vi.categoryIconPickerEmpty), findsNothing);
    expect(find.byKey(categoryIconTileKey('fork-knife')), findsOneWidget);
    await tester.pump(categoryIconSearchDebounce);
    await tester.pumpAndSettle();
    expect(find.text(vi.categoryIconPickerEmpty), findsOneWidget);
    expect(find.text(vi.categoryIconPickerTitle), findsOneWidget);
  });

  testWidgets('tiles are named for screen readers in the app language', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester);
    expect(find.bySemanticsLabel('Xe buýt'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('by category, a tile carries the colour of the family of its '
      'icon, with no circle', (tester) async {
    await _open(tester);
    for (final (key, family) in [
      ('fork-knife', CategoryIconFamily.amber),
      ('bus', CategoryIconFamily.sky),
      ('baby', CategoryIconFamily.indigo),
    ]) {
      // The grids are lazy: scroll the tile into view first.
      await tester.scrollUntilVisible(
        find.byKey(categoryIconTileKey(key)),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      final icon = tester.widget<DuotoneIcon>(
        find.descendant(
          of: find.byKey(categoryIconTileKey(key)),
          matching: find.byType(DuotoneIcon),
        ),
      );
      expect(icon.color, categoryFamilyColor(family, dark: false), reason: key);
      expect(icon.secondaryColor, icon.color);
    }
  });

  testWidgets('by kind, the tiles follow the kind of the category being '
      'edited', (tester) async {
    await _open(
      tester,
      style: CategoryIconStyle.byKind,
      kind: TransactionKind.income,
    );
    final icon = tester.widget<DuotoneIcon>(
      find.descendant(
        of: find.byKey(categoryIconTileKey('bus')),
        matching: find.byType(DuotoneIcon),
      ),
    );
    expect(icon.color, AppColors.defaultLight.incomeText);
  });

  testWidgets('English: tiles are named in English', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, locale: const Locale('en'));
    expect(find.bySemanticsLabel('Bus'), findsOneWidget);
    handle.dispose();
  });
}
