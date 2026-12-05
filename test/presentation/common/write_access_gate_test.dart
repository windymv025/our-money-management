import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_user_settings_repository.dart';
import '../../support/theme_harness.dart';

const String _saveLabel = 'Lưu';

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  /// A test form in a [WriteAccessGate] of `record_transactions`: a text
  /// field and "Lưu", which counts its taps in [saves]. Signed in, in
  /// [households].
  Future<List<String>> pumpForm(
    WidgetTester tester,
    FakeHouseholdRepository households, {
    Locale locale = fallbackLocale,
    double textScale = 1,
  }) async {
    setUpTestView(
      tester,
      size: const Size(360, 800),
      textScale: textScale,
      locales: [locale],
    );
    final saves = <String>[];
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(FakeAuthService.signedIn()),
          householdRepositoryProvider.overrideWithValue(households),
          userSettingsRepositoryProvider.overrideWithValue(
            FakeUserSettingsRepository(),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          home: Scaffold(
            body: WriteAccessGate(
              permission: HouseholdPermission.recordTransactions,
              builder: (context, canWrite) => Column(
                children: [
                  TextField(controller: controller),
                  FilledButton(
                    onPressed: canWrite
                        ? () => saves.add(controller.text)
                        : null,
                    child: const Text(_saveLabel),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return saves;
  }

  FilledButton saveButton(WidgetTester tester) => tester.widget<FilledButton>(
    find.widgetWithText(FilledButton, _saveLabel),
  );

  testWidgets('an editor writes: no band, "Lưu" on', (tester) async {
    final saves = await pumpForm(
      tester,
      FakeHouseholdRepository.owner(testHousehold(role: HouseholdRole.editor)),
    );

    expect(find.text(vi.writeAccessLost), findsNothing);
    expect(saveButton(tester).onPressed, isNotNull);
    await tester.enterText(find.byType(TextField), 'Phở');
    await tester.tap(find.text(_saveLabel));
    expect(saves, ['Phở']);
  });

  testWidgets('editor to viewer while typing: the band, "Lưu" off, the text '
      'kept; editor again: the band goes, "Lưu" on', (tester) async {
    final households = FakeHouseholdRepository.owner(
      testHousehold(role: HouseholdRole.editor),
    );
    final saves = await pumpForm(tester, households);
    await tester.enterText(find.byType(TextField), 'Phở bò 50k');
    final fieldState = tester.state(find.byType(EditableText));

    households.emit([testHousehold(role: HouseholdRole.viewer)]);
    await tester.pumpAndSettle();

    expect(find.text(vi.writeAccessLost), findsOneWidget);
    expect(find.byIcon(Symbols.edit_off_rounded), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
    expect(find.text('Phở bò 50k'), findsOneWidget);
    // The same field, not a new one.
    expect(tester.state(find.byType(EditableText)), same(fieldState));
    await tester.tap(find.text(_saveLabel), warnIfMissed: false);
    expect(saves, isEmpty);

    households.emit([testHousehold(role: HouseholdRole.editor)]);
    await tester.pumpAndSettle();

    expect(find.text(vi.writeAccessLost), findsNothing);
    expect(saveButton(tester).onPressed, isNotNull);
    expect(find.text('Phở bò 50k'), findsOneWidget);
    await tester.tap(find.text(_saveLabel));
    expect(saves, ['Phở bò 50k']);
  });

  testWidgets('the band is announced and sits on surface-container-high', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpForm(
      tester,
      FakeHouseholdRepository.owner(testHousehold(role: HouseholdRole.viewer)),
    );

    final band = find.byType(WriteAccessLostBand);
    expect(band, findsOneWidget);
    expect(
      tester.getSemantics(find.text(vi.writeAccessLost)),
      isSemantics(isLiveRegion: true, label: vi.writeAccessLost),
    );
    final box = tester.widget<ColoredBox>(
      find.descendant(of: band, matching: find.byType(ColoredBox)),
    );
    final context = tester.element(band);
    expect(box.color, context.appColors.surfaceContainerHigh);
    // The band comes before the form.
    expect(
      tester.getTopLeft(band).dy,
      lessThan(tester.getTopLeft(find.byType(TextField)).dy),
    );
    semantics.dispose();
  });

  testWidgets('a locked editor and no household cannot write', (tester) async {
    await pumpForm(
      tester,
      FakeHouseholdRepository.owner(
        testHousehold(role: HouseholdRole.editor, writeLocked: true),
      ),
    );
    expect(find.text(vi.writeAccessLost), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    await pumpForm(tester, FakeHouseholdRepository.none());
    expect(find.text(vi.writeAccessLost), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('200% text at 360 in $locale: no overflow', (tester) async {
      final l10n = locale.languageCode == 'en' ? en : vi;
      await pumpForm(
        tester,
        FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.viewer),
        ),
        locale: locale,
        textScale: 2,
      );
      expect(find.text(l10n.writeAccessLost), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
