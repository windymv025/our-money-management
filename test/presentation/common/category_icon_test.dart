import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.light,
  CategoryIconStyle style = CategoryIconStyle.byCategory,
}) => ProviderScope(
  overrides: [categoryIconStyleProvider.overrideWithValue(style)],
  child: MaterialApp(
    theme: buildAppTheme(brightness),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: appLocalizationsDelegates,
    home: Scaffold(body: Center(child: child)),
  ),
);

/// The colour of the circle of the icon on screen.
Color _fill(WidgetTester tester) {
  final box = tester.widget<Container>(
    find.descendant(
      of: find.byType(CategoryIcon),
      matching: find.byType(Container),
    ),
  );
  return (box.decoration! as BoxDecoration).color!;
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('a known key draws its Phosphor duotone glyph '
        '(${brightness.name})', (tester) async {
      await tester.pumpWidget(
        _app(
          const CategoryIcon(
            'Ăn uống',
            kind: TransactionKind.expense,
            iconKey: 'fork-knife',
          ),
          brightness: brightness,
        ),
      );
      final icon = tester.widget<DuotoneIcon>(find.byType(DuotoneIcon));
      expect(icon.glyph, categoryIcons['fork-knife']!.glyph);
      expect(icon.glyph.primary.codePoint, 0xe263);
      expect(icon.glyph.secondary.codePoint, 0xe262);
      expect(icon.glyph.primary.fontFamily, 'PhosphorDuotone');
      expect(icon.glyph.primary.fontPackage, 'phosphor_flutter');
      expect(icon.size, categoryGlyphSize);
      expect(find.text('Ă'), findsNothing);
    });

    testWidgets('by category: the glyph and its lighter layer take the '
        'family colour, the circle is the same colour at 12% / 16% '
        '(${brightness.name})', (tester) async {
      final dark = brightness == Brightness.dark;
      await tester.pumpWidget(
        _app(
          const CategoryIcon(
            'Ăn uống',
            kind: TransactionKind.expense,
            iconKey: 'fork-knife',
          ),
          brightness: brightness,
        ),
      );
      final glyph = categoryFamilyColor(CategoryIconFamily.amber, dark: dark);
      final icon = tester.widget<DuotoneIcon>(find.byType(DuotoneIcon));
      expect(icon.color, glyph);
      expect(icon.secondaryColor, glyph);
      expect(
        _fill(tester),
        glyph.withValues(alpha: dark ? 0.16 : 0.12),
      );
    });
  }

  testWidgets('no icon, or a key this app does not know, shows the first '
      'letter in slate on a slate circle', (tester) async {
    for (final key in [null, 'a-key-from-a-newer-app']) {
      await tester.pumpWidget(
        _app(
          CategoryIcon('ăn uống', kind: TransactionKind.expense, iconKey: key),
        ),
      );
      expect(find.byType(DuotoneIcon), findsNothing);
      expect(find.text('Ă'), findsOneWidget);
      final slate = categoryFamilyColor(CategoryIconFamily.slate, dark: false);
      expect(tester.widget<Text>(find.text('Ă')).style!.color, slate);
      expect(_fill(tester), slate.withValues(alpha: 0.12));
    }
  });

  testWidgets('a transfer is swap_horiz in slate on a slate circle', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CategoryIcon.transfer()));
    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, Symbols.swap_horiz_rounded);
    expect(icon.weight, 400);
    final slate = categoryFamilyColor(CategoryIconFamily.slate, dark: false);
    expect(icon.color, slate);
    expect(_fill(tester), slate.withValues(alpha: 0.12));
  });

  testWidgets('an expense category with an icon of the green family is '
      'slate, an income category is green', (tester) async {
    await tester.pumpWidget(
      _app(
        const CategoryIcon(
          'Lương',
          kind: TransactionKind.expense,
          iconKey: 'money',
        ),
      ),
    );
    final slate = categoryFamilyColor(CategoryIconFamily.slate, dark: false);
    expect(tester.widget<DuotoneIcon>(find.byType(DuotoneIcon)).color, slate);
    await tester.pumpWidget(
      _app(
        const CategoryIcon(
          'Lương',
          kind: TransactionKind.income,
          iconKey: 'money',
        ),
      ),
    );
    expect(
      tester.widget<DuotoneIcon>(find.byType(DuotoneIcon)).color,
      categoryFamilyColor(CategoryIconFamily.green, dark: false),
    );
  });

  testWidgets('by kind: expense, income and transfer colours', (tester) async {
    final colors = AppColors.defaultLight;
    final cases = <(CategoryIcon, Color, Color)>[
      (
        const CategoryIcon(
          'Ăn uống',
          kind: TransactionKind.expense,
          iconKey: 'fork-knife',
        ),
        colors.expenseText,
        colors.expense,
      ),
      (
        const CategoryIcon(
          'Lương',
          kind: TransactionKind.income,
          iconKey: 'money',
        ),
        colors.incomeText,
        colors.income,
      ),
      (const CategoryIcon.transfer(), colors.primary, colors.primary),
    ];
    for (final (widget, glyph, fill) in cases) {
      await tester.pumpWidget(_app(widget, style: CategoryIconStyle.byKind));
      expect(_fill(tester), fill.withValues(alpha: 0.12));
      final drawn = find.byType(DuotoneIcon).evaluate().isNotEmpty
          ? tester.widget<DuotoneIcon>(find.byType(DuotoneIcon)).color
          : tester.widget<Icon>(find.byType(Icon)).color;
      expect(drawn, glyph);
    }
  });

  testWidgets('mono: a solid neutral circle and an on-surface glyph', (
    tester,
  ) async {
    final colors = AppColors.defaultLight;
    await tester.pumpWidget(
      _app(
        const CategoryIcon(
          'Ăn uống',
          kind: TransactionKind.expense,
          iconKey: 'fork-knife',
        ),
        style: CategoryIconStyle.mono,
      ),
    );
    expect(_fill(tester), colors.surfaceContainerHighest);
    final icon = tester.widget<DuotoneIcon>(find.byType(DuotoneIcon));
    expect(icon.color, colors.onSurface);
    expect(icon.secondaryColor, colors.onSurface);
  });

  testWidgets('the style changes at once when the setting changes', (
    tester,
  ) async {
    const icon = CategoryIcon(
      'Ăn uống',
      kind: TransactionKind.expense,
      iconKey: 'fork-knife',
    );
    await tester.pumpWidget(_app(icon));
    final before = _fill(tester);
    await tester.pumpWidget(_app(icon, style: CategoryIconStyle.mono));
    expect(_fill(tester), isNot(before));
  });

  testWidgets('screen readers skip the icon', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CategoryIcon(
          'Ăn uống',
          kind: TransactionKind.expense,
          iconKey: 'fork-knife',
        ),
      ),
    );
    expect(find.bySemanticsLabel('Ăn uống'), findsNothing);
    expect(find.bySemanticsLabel('Dining'), findsNothing);
    handle.dispose();
  });

  test('every key of every group is in the catalog and has the key shape', () {
    final grouped = categoryIconGroups.values.expand((keys) => keys).toList();
    expect(grouped.toSet().length, grouped.length);
    expect(grouped.toSet(), categoryIcons.keys.toSet());
    for (final key in grouped) {
      expect(RegExp(r'^[a-z0-9-]{1,40}$').hasMatch(key), isTrue, reason: key);
    }
  });

  test('the keys the default categories of createHousehold use exist', () {
    for (final key in [
      'fork-knife',
      'users-three',
      'paw-print',
      'bus',
      'film-slate',
      'house',
      't-shirt',
      'sparkle',
      'heartbeat',
      'graduation-cap',
      'gift',
      'dots-three-circle',
      'receipt',
      'hand-coins',
      'money',
      'coins',
      'star',
    ]) {
      expect(categoryIcons, contains(key));
    }
  });

  test('the category icon tokens are the ones of DESIGN.md', () {
    expect(CategoryIconTokens.glyphSize, categoryGlyphSize);
    expect(CategoryIconTokens.duotoneLayerOpacity, duotoneSecondaryOpacity);
  });
}
