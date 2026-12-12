import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

final AppLocalizations vi = lookupAppLocalizations(const Locale('vi'));

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(360, 800),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(Brightness.light),
      locale: const Locale('vi'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: app!,
      ),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void _noop() {}

void main() {
  test('the settings-row constants match the DESIGN.md frontmatter', () {
    final row =
        (readDesignFrontmatter()['components'] as YamlMap)['settings-row']
            as YamlMap;
    expect(parsePx(row['minHeight']), settingsRowMinHeight);
    expect(row['minHeight'], '56px');
    expect(parsePx(row['leadingIconSize']), settingsRowIconSize);
    expect(row['padding'], '{spacing.space-sm-md} {spacing.space-md}');
    expect(row['leadingIconColor'], '{colors.on-surface-variant}');
    expect(row['titleTypography'], '{typography.label-lg}');
    expect(row['titleColor'], '{colors.on-surface}');
    expect(row['valueTypography'], '{typography.body-md}');
    expect(row['valueColor'], '{colors.on-surface-variant}');
    expect(row['trailingIcon'], 'chevron_right');
    expect(row['groupHeaderTypography'], '{typography.group-title}');
    expect(row['groupHeaderColor'], '{colors.group-title}');
    expect(row['groupGap'], '{spacing.space-lg}');
    expect(row['divider'], '{colors.outline-variant}');
  });

  testWidgets('a row opens something: name over value, a chevron, one '
      'button for screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await _pump(
      tester,
      SettingsRow(
        key: const ValueKey('row'),
        label: 'Ngôn ngữ',
        value: 'Tiếng Việt',
        onTap: () => taps++,
      ),
    );
    final row = find.byKey(const ValueKey('row'));
    expect(
      tester.getSize(row).height,
      greaterThanOrEqualTo(settingsRowMinHeight),
    );
    expect(find.byIcon(Symbols.chevron_right_rounded), findsOneWidget);
    // The value ends the line of the name.
    expect(
      tester.getTopLeft(find.text('Tiếng Việt')).dx,
      greaterThan(tester.getTopRight(find.text('Ngôn ngữ')).dx),
    );
    final style = tester.widget<Text>(find.text('Ngôn ngữ')).style!;
    expect(style.fontSize, AppTypography.labelLg.fontSize);
    final valueStyle = tester.widget<Text>(find.text('Tiếng Việt')).style!;
    expect(valueStyle.fontSize, AppTypography.bodyMd.fontSize);
    final node = tester.getSemantics(row);
    expect(node.label, 'Ngôn ngữ\nTiếng Việt');
    expect(node.flagsCollection.isButton, isTrue);
    await tester.tap(row);
    expect(taps, 1);
    semantics.dispose();
  });

  testWidgets('a read-only row has no chevron and is no button', (
    tester,
  ) async {
    await _pump(
      tester,
      const SettingsRow(
        key: ValueKey('row'),
        label: 'Ngày bắt đầu Kỳ',
        value: 'Ngày 5',
      ),
    );
    expect(find.byIcon(Symbols.chevron_right_rounded), findsNothing);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('a switch row keeps the switch at the end, no chevron, and a '
      'tap on the whole row turns it', (tester) async {
    final semantics = tester.ensureSemantics();
    var on = false;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => SettingsRow(
          key: const ValueKey('row'),
          label: 'Danh mục con',
          helper: 'Cho phép chia nhỏ',
          switchValue: on,
          onSwitchChanged: (value) => setState(() => on = value),
        ),
      ),
    );
    expect(find.byType(Switch), findsOneWidget);
    expect(find.byIcon(Symbols.chevron_right_rounded), findsNothing);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    final node = tester.getSemantics(find.byKey(const ValueKey('row')));
    expect(node.label, 'Danh mục con\nCho phép chia nhỏ');
    expect(node.flagsCollection.isToggled, Tristate.isFalse);

    // The label, far from the switch, turns it too.
    await tester.tap(find.text('Danh mục con'));
    await tester.pump();
    expect(on, isTrue);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    semantics.dispose();
  });

  testWidgets('at 200% text the row grows and nothing is cut', (tester) async {
    await _pump(
      tester,
      const SettingsRow(
        key: ValueKey('row'),
        label: 'Ngày đầu tuần của Hộ nhà mình',
        value: 'Thứ Hai trong tuần này của Kỳ',
        icon: Symbols.calendar_month_rounded,
        onTap: _noop,
      ),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byKey(const ValueKey('row'))).height,
      greaterThan(settingsRowMinHeight),
    );
  });

  testWidgets('a group title is a heading outside the card, never primary', (
    tester,
  ) async {
    await _pump(
      tester,
      const SettingsGroup(
        title: 'Hiển thị',
        rows: [SettingsRow(label: 'Ngôn ngữ', value: 'Tiếng Việt')],
      ),
    );
    final text = tester.widget<Text>(find.text('Hiển thị'));
    final colors = buildAppTheme(Brightness.light).extension<AppColors>()!;
    expect(text.style?.color, colors.groupTitle);
    expect(text.style?.color, isNot(colors.primary));
    expect(text.style?.fontSize, AppTypography.groupTitle.fontSize);
    expect(
      tester.getSemantics(find.text('Hiển thị')),
      matchesSemantics(label: 'Hiển thị', isHeader: true),
    );
    // The title sits above the card, the row inside it.
    expect(
      tester.getBottomLeft(find.text('Hiển thị')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('Ngôn ngữ')).dy),
    );
  });

  testWidgets('the value is at the end of the name line, and under it from '
      '130%', (tester) async {
    const row = SettingsRow(label: 'Ngôn ngữ', value: 'Tiếng Việt');
    await _pump(tester, row);
    expect(
      tester.getTopLeft(find.text('Tiếng Việt')).dy,
      tester.getTopLeft(find.text('Ngôn ngữ')).dy,
    );
    await _pump(tester, row, textScale: 1.3);
    expect(
      tester.getTopLeft(find.text('Tiếng Việt')).dy,
      greaterThan(tester.getTopLeft(find.text('Ngôn ngữ')).dy),
    );
  });

  group('showSettingsChoice', () {
    Future<void> openChoice(
      WidgetTester tester,
      List<int?> results, {
      Size size = const Size(360, 800),
    }) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(
              await showSettingsChoice<int>(
                context,
                title: 'Cỡ chữ',
                choices: const [
                  SettingsChoice(value: 1, label: 'Một'),
                  SettingsChoice(value: 2, label: 'Hai'),
                ],
                selected: 1,
              ),
            ),
            child: const Text('mở'),
          ),
        ),
        size: size,
      );
      await tester.tap(find.text('mở'));
      await tester.pumpAndSettle();
    }

    testWidgets('on a phone it is a bottom sheet with radio rows, the '
        'selected one checked; a choice closes it with the value', (
      tester,
    ) async {
      final results = <int?>[];
      await openChoice(tester, results);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Cỡ chữ'), findsOneWidget);
      expect(find.byType(SettingsChoiceRow), findsNWidgets(2));
      expect(find.byIcon(Symbols.check_rounded), findsOneWidget);

      await tester.tap(find.text('Hai'));
      await tester.pumpAndSettle();
      expect(results, [2]);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('the row already selected, and "Đóng", close it with '
        'nothing', (tester) async {
      final results = <int?>[];
      await openChoice(tester, results);
      await tester.tap(find.text('Một'));
      await tester.pumpAndSettle();
      expect(results, [null]);
      expect(find.byType(BottomSheet), findsNothing);

      await tester.tap(find.text('mở'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      expect(results, [null, null]);
    });

    testWidgets('on an expanded window it is a dialog', (tester) async {
      final results = <int?>[];
      await openChoice(tester, results, size: const Size(1280, 800));
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      await tester.tap(find.text('Hai'));
      await tester.pumpAndSettle();
      expect(results, [2]);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
