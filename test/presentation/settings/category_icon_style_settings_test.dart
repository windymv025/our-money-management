import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/category_icon.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_user_settings_repository.dart';

const ValueKey<String> _rowKey = ValueKey('settings-category-icon-style');

Future<void> _pump(
  WidgetTester tester,
  FakeUserSettingsRepository settings, {
  Size size = const Size(360, 800),
}) => pumpAuthApp(
  tester,
  auth: FakeAuthService.signedIn(),
  settings: settings,
  location: '/household/settings',
  size: size,
);

Future<void> _openSheet(WidgetTester tester) async {
  await Scrollable.ensureVisible(
    tester.element(find.byKey(_rowKey)),
    alignment: 0.5,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(_rowKey));
  await tester.pumpAndSettle();
}

/// The text of the value line of the row.
String _value(WidgetTester tester) {
  final texts = find.descendant(
    of: find.byKey(_rowKey),
    matching: find.byType(Text),
  );
  return tester.widget<Text>(texts.at(1)).data!;
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('the row follows "Chủ đề màu" and shows the style in use', (
    tester,
  ) async {
    final settings = FakeUserSettingsRepository();
    await _pump(tester, settings);
    expect(find.byKey(_rowKey), findsOneWidget);
    final themeRow = tester.getTopLeft(
      find.byKey(const ValueKey('settings-color-theme')),
    );
    final styleRow = tester.getTopLeft(find.byKey(_rowKey));
    expect(styleRow.dy, greaterThan(themeRow.dy));
    expect(
      find.descendant(
        of: find.byKey(_rowKey),
        matching: find.text(vi.settingsCategoryIconStyleRow),
      ),
      findsOneWidget,
    );
    expect(_value(tester), vi.categoryIconStyleByCategory);

    settings.emit(
      const UserSettings(categoryIconStyle: CategoryIconStyle.byKind),
    );
    await tester.pumpAndSettle();
    expect(_value(tester), vi.categoryIconStyleByKind);
  });

  testWidgets('the sheet has three radio rows, each with five real icons', (
    tester,
  ) async {
    await _pump(tester, FakeUserSettingsRepository());
    await _openSheet(tester);
    expect(find.text(vi.categoryIconStyleByCategory), findsWidgets);
    expect(find.text(vi.categoryIconStyleByCategoryHelper), findsOneWidget);
    expect(find.text(vi.categoryIconStyleDefaultLabel), findsOneWidget);
    expect(find.text(vi.categoryIconStyleByKindHelper), findsOneWidget);
    expect(find.text(vi.categoryIconStyleMonoHelper), findsOneWidget);
    for (final style in CategoryIconStyle.values) {
      expect(
        find.byKey(ValueKey('category-icon-style-${style.wireName}')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(
            ValueKey('category-icon-style-preview-${style.wireName}'),
          ),
          matching: find.byType(CategoryIcon),
        ),
        findsNWidgets(5),
      );
    }
  });

  testWidgets('choosing a style closes the sheet, saves one field and the '
      'row shows it at once', (tester) async {
    final settings = FakeUserSettingsRepository();
    await _pump(tester, settings);
    await _openSheet(tester);
    await tester.tap(
      find.byKey(
        ValueKey('category-icon-style-${CategoryIconStyle.mono.wireName}'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(
        ValueKey('category-icon-style-${CategoryIconStyle.mono.wireName}'),
      ),
      findsNothing,
    );
    expect(settings.calls.map((c) => (c.method, c.value)), [
      (FakeSettingsMethod.categoryIconStyle, CategoryIconStyle.mono),
    ]);
    expect(_value(tester), vi.categoryIconStyleMono);
  });

  testWidgets('choosing the style in use saves nothing', (tester) async {
    final settings = FakeUserSettingsRepository();
    await _pump(tester, settings);
    await _openSheet(tester);
    await tester.tap(
      find.byKey(const ValueKey('category-icon-style-by_category')),
    );
    await tester.pumpAndSettle();
    expect(settings.calls, isEmpty);
  });

  testWidgets('on an expanded window the choices open in a dialog', (
    tester,
  ) async {
    await _pump(
      tester,
      FakeUserSettingsRepository(),
      size: const Size(1280, 900),
    );
    await _openSheet(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
