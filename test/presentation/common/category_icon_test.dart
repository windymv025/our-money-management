import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

Widget _app(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: buildAppTheme(brightness),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('a known key draws its Phosphor duotone glyph '
        '(${brightness.name})', (tester) async {
      await tester.pumpWidget(
        _app(
          const CategoryIcon('Ăn uống', iconKey: 'fork-knife'),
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
  }

  testWidgets('no icon, or a key this app does not know, shows the first '
      'letter', (tester) async {
    for (final key in [null, 'a-key-from-a-newer-app']) {
      await tester.pumpWidget(_app(CategoryIcon('ăn uống', iconKey: key)));
      expect(find.byType(DuotoneIcon), findsNothing);
      expect(find.text('Ă'), findsOneWidget);
    }
  });

  testWidgets('screen readers skip the icon', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CategoryIcon('Ăn uống', iconKey: 'fork-knife')),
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
}
