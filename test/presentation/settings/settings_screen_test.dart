import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/firestore/firestore_user_settings_repository.dart';
import 'package:our_money/data/memory/memory_note_suggestion_repository.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/settings/user_settings_repository.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/sign_out_dialog.dart';
import 'package:our_money/presentation/import_export/export_sheet.dart';
import 'package:our_money/presentation/import_export/import_screen.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/services/quick_record_surface.dart';

import '../../support/auth_harness.dart';
import '../../support/book_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_error_reporter.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/fake_quick_record_surface.dart';
import '../../support/fake_settings_firestore.dart';
import '../../support/fake_user_settings_repository.dart';
import '../../support/shell_harness.dart';

/// Reads through [watcher] and saves through the real Firestore adapter on
/// a fake document that refuses every write, as the server would.
class _RefusingRepository implements UserSettingsRepository {
  new(this.watcher, this.saver);

  final FakeUserSettingsRepository watcher;
  final FirestoreUserSettingsRepository saver;

  @override
  Stream<UserSettings> watch(String uid) => watcher.watch(uid);

  @override
  Future<Result<void, Failure>> saveLanguage(
    String uid,
    AppLanguage language,
  ) => saver.saveLanguage(uid, language);

  @override
  Future<Result<void, Failure>> saveBookOpeningView(
    String uid,
    BookOpeningView view,
  ) => saver.saveBookOpeningView(uid, view);

  @override
  Future<Result<void, Failure>> saveWidgetOpacity(String uid, int percent) =>
      saver.saveWidgetOpacity(uid, percent);

  @override
  Future<Result<void, Failure>> saveTheme(String uid, ThemePreference theme) =>
      saver.saveTheme(uid, theme);

  @override
  Future<Result<void, Failure>> saveTextScale(String uid, int? percent) =>
      saver.saveTextScale(uid, percent);

  @override
  Future<Result<void, Failure>> saveThemeScheme(String uid, String name) =>
      saver.saveThemeScheme(uid, name);

  @override
  Future<Result<void, Failure>> saveIncomeExpenseColors(
    String uid,
    String id,
  ) => saver.saveIncomeExpenseColors(uid, id);

  @override
  Future<Result<void, Failure>> saveCategoryIconStyle(
    String uid,
    CategoryIconStyle style,
  ) => saver.saveCategoryIconStyle(uid, style);

  @override
  Future<Result<void, Failure>> saveLastHousehold(
    String uid,
    String householdId,
  ) => saver.saveLastHousehold(uid, householdId);
}

/// Pumps the app signed in on S34 (or [location]) with [settings].
Future<void> _pumpSettings(
  WidgetTester tester, {
  required UserSettingsRepository settings,
  String location = '/household/settings',
  Size size = const Size(360, 800),
  Brightness brightness = Brightness.light,
  double textScale = 1,
  Locale locale = const Locale('vi'),
  RecordingErrorReporter? reporter,
  QuickRecordSurface? quickRecord,
  List<Override> overrides = const [],
}) => pumpAuthApp(
  overrides: overrides,
  tester,
  auth: FakeAuthService.signedIn(),
  settings: settings,
  location: location,
  size: size,
  brightness: brightness,
  textScale: textScale,
  locale: locale,
  reporter: reporter,
  quickRecord: quickRecord,
);

/// The [SettingsChoiceRow] showing [label].
Finder _row(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(SettingsChoiceRow),
);

/// The one semantics node of the row showing [label].
Finder _rowNode(String label) =>
    find.descendant(of: _row(label), matching: find.byType(MergeSemantics));

const ValueKey<String> _languageKey = ValueKey('settings-language');
const ValueKey<String> _themeKey = ValueKey('settings-theme');
const ValueKey<String> _textSizeKey = ValueKey('settings-text-size');

/// Opens the choices of the row [key] (a sheet, or a dialog on expanded
/// windows).
Future<void> _open(WidgetTester tester, Key key) async {
  // Centred, so the row is never under the translucent top bar.
  await Scrollable.ensureVisible(
    tester.element(find.byKey(key)),
    alignment: 0.5,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

/// Opens the choices of the row [key] and picks [label].
Future<void> _choose(WidgetTester tester, Key key, String label) async {
  await _open(tester, key);
  await tester.ensureVisible(_row(label));
  await tester.pumpAndSettle();
  await tester.tap(_row(label));
  await tester.pumpAndSettle();
}

/// The text of the value line of the row [key].
String _valueOf(WidgetTester tester, Key key) {
  final texts = find.descendant(
    of: find.byKey(key),
    matching: find.byType(Text),
  );
  return tester.widget<Text>(texts.at(1)).data!;
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(SettingsScreen))).brightness;

double _textScale(WidgetTester tester, Finder finder) =>
    MediaQuery.textScalerOf(tester.element(finder)).scale(1);

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('the way to S34', () {
    testWidgets('on a phone, the "Cài đặt" row of the hub', (tester) async {
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(),
        location: '/household',
      );
      final row = find.descendant(
        of: find.byType(HubLinkRow),
        matching: find.text(vi.navSettings),
      );
      expect(row, findsOneWidget);

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(pathOf(tester), '/household/settings');
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text(vi.settingsLanguageHeading), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/household');
    });

    testWidgets('on a wide window, the sidebar item "Hộ và Cài đặt" opens the '
        'hub, whose "Cài đặt" row opens S34 with the page heading', (
      tester,
    ) async {
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(),
        location: '/home',
        size: const Size(1280, 800),
      );

      await tester.tap(
        find.descendant(
          of: find.byType(AppSidebarNav),
          matching: find.text(vi.navHouseholdAndSettings),
        ),
      );
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/household');
      await tester.tap(
        find.descendant(
          of: find.byType(HubLinkRow),
          matching: find.text(vi.navSettings),
        ),
      );
      await tester.pumpAndSettle();

      expect(pathOf(tester), '/household/settings');
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(
        find.descendant(
          of: find.byType(DestinationPage),
          matching: find.text(vi.navSettings),
        ),
        findsOneWidget,
      );
      expect(
        sidebarDestinationFor(pathOf(tester)),
        AppDestination.householdHub,
      );
    });

    for (final size in [const Size(360, 800), const Size(1280, 800)]) {
      testWidgets('at ${size.width}, no link to the templates, the recurring '
          'transactions or the trash in S34: the hub has them', (tester) async {
        await _pumpSettings(
          tester,
          settings: FakeUserSettingsRepository(),
          size: size,
        );
        expect(
          find.descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(HubLinkRow),
          ),
          findsNothing,
        );
      });
    }
  });

  group('language', () {
    testWidgets('choosing English turns the whole app English at once and '
        'saves it', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pumpSettings(tester, settings: settings);
      expect(find.text(vi.settingsDisplayHeading), findsOneWidget);

      expect(_valueOf(tester, _languageKey), vi.languageVietnamese);
      await _choose(tester, _languageKey, vi.languageEnglish);

      // The sheet is closed and the row shows the new value, in English.
      expect(find.byType(SettingsChoiceRow), findsNothing);
      expect(_valueOf(tester, _languageKey), en.languageEnglish);
      expect(find.text(en.settingsDisplayHeading), findsOneWidget);
      expect(find.text(en.navSettings), findsWidgets);
      expect(find.text(vi.settingsDisplayHeading), findsNothing);
      expect(pathOf(tester), '/household/settings');
      expect(settings.calls, [
        (
          method: FakeSettingsMethod.language,
          uid: testUser.uid,
          value: AppLanguage.en,
        ),
      ]);
      // The preview follows the language, whatever the currency.
      expect(
        find.text(en.settingsPreviewSample('₫20,000', 'Nov 24, 2026')),
        findsOneWidget,
      );
    });

    testWidgets('the preview shows Vietnamese numbers and dates', (
      tester,
    ) async {
      await _pumpSettings(tester, settings: FakeUserSettingsRepository());

      expect(
        find.text(vi.settingsPreviewSample('20.000 ₫', '24/11/2026')),
        findsOneWidget,
      );
    });

    testWidgets('a change made on another device arrives through the '
        'listener', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pumpSettings(tester, settings: settings);

      settings.emit(const UserSettings(language: AppLanguage.en));
      await tester.pumpAndSettle();
      expect(find.text(en.settingsLanguageHeading), findsOneWidget);

      settings.emit(
        const UserSettings(
          language: AppLanguage.en,
          theme: ThemePreference.dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(_brightness(tester), Brightness.dark);
    });

    testWidgets('the row is read as one sentence: name, value, button', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pumpSettings(tester, settings: FakeUserSettingsRepository());

      final node = tester.getSemantics(find.byKey(_languageKey));
      expect(
        node,
        isSemantics(
          label: '${vi.settingsLanguageHeading}\n${vi.languageVietnamese}',
          isButton: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('after a choice the sheet closes and the focus is back on '
        'the row', (tester) async {
      await _pumpSettings(tester, settings: FakeUserSettingsRepository());
      await _choose(tester, _languageKey, vi.languageEnglish);

      final focus = FocusManager.instance.primaryFocus;
      expect(focus, isNotNull);
      expect(
        find.descendant(
          of: find.byKey(_languageKey),
          matching: find.byWidgetPredicate(
            (widget) => widget is Focus && widget.focusNode == focus,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('choosing the language already set closes the sheet and '
        'saves nothing', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pumpSettings(tester, settings: settings);
      await _choose(tester, _languageKey, vi.languageVietnamese);
      expect(find.byType(SettingsChoiceRow), findsNothing);
      expect(settings.calls, isEmpty);
    });

    testWidgets('each row is a checked or unchecked item of one group, read '
        'in its own language', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(
          const UserSettings(language: AppLanguage.vi),
        ),
      );
      await _open(tester, _languageKey);

      final vietnamese = tester.getSemantics(_rowNode(vi.languageVietnamese));
      expect(
        vietnamese,
        isSemantics(
          label: vi.languageVietnamese,
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: true,
          hasTapAction: true,
        ),
      );
      expect(vietnamese.getSemanticsData().locale, const Locale('vi'));
      final english = tester.getSemantics(_rowNode(vi.languageEnglish));
      expect(
        english,
        isSemantics(
          label: vi.languageEnglish,
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: false,
          hasTapAction: true,
        ),
      );
      expect(english.getSemanticsData().locale, const Locale('en'));
      // The selection is shown by a check mark too, not by colour alone.
      expect(
        find.descendant(
          of: _row(vi.languageVietnamese),
          matching: find.byIcon(Symbols.check_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _row(vi.languageEnglish),
          matching: find.byIcon(Symbols.check_rounded),
        ),
        findsNothing,
      );
      semantics.dispose();
    });
  });

  group('appearance', () {
    testWidgets('the opening view of the Sổ: Ngày by default, Lịch is saved', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository();
      await _pumpSettings(tester, settings: settings);
      const key = ValueKey('settings-book-opening-view');
      expect(find.text(vi.settingsBookOpeningViewRow), findsOneWidget);
      expect(_valueOf(tester, key), vi.bookViewDay);

      await _choose(tester, key, vi.bookViewCalendar);

      expect(_valueOf(tester, key), vi.bookViewCalendar);
      expect(settings.calls.single.method, FakeSettingsMethod.bookOpeningView);
      expect(settings.calls.single.value, BookOpeningView.calendar);
      expect(settings.settings?.bookOpeningView, BookOpeningView.calendar);
    });

    testWidgets('the widget opacity: 100% by default, a lower level is saved', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository();
      await _pumpSettings(
        tester,
        settings: settings,
        quickRecord: FakeQuickRecordSurface(),
      );
      const key = ValueKey('settings-widget-opacity');
      expect(find.text(vi.settingsWidgetOpacityRow), findsOneWidget);
      expect(_valueOf(tester, key), vi.settingsTextSizeValue(100));

      await _choose(tester, key, vi.settingsTextSizeValue(80));

      expect(_valueOf(tester, key), vi.settingsTextSizeValue(80));
      expect(settings.calls.single.method, FakeSettingsMethod.widgetOpacity);
      expect(settings.calls.single.value, 80);
      expect(settings.settings?.widgetOpacityPercent, 80);
    });

    testWidgets('clearing note suggestions asks first and clears on confirm', (
      tester,
    ) async {
      final suggestions = MemoryNoteSuggestionRepository();
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(),
        overrides: [
          noteSuggestionRepositoryProvider.overrideWithValue(suggestions),
        ],
      );
      const key = ValueKey('settings-clear-note-suggestions');
      expect(find.text(vi.settingsClearNoteSuggestionsRow), findsOneWidget);

      await _open(tester, key);
      expect(find.text(vi.settingsClearNoteSuggestionsMessage), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('clear-note-suggestions-cancel')),
      );
      await tester.pumpAndSettle();
      expect(suggestions.clears, isEmpty);

      await _open(tester, key);
      await tester.tap(
        find.byKey(const ValueKey('clear-note-suggestions-confirm')),
      );
      await tester.pumpAndSettle();
      expect(suggestions.clears.single.uid, testUser.uid);
    });

    testWidgets('the widget opacity offers only levels that keep contrast', (
      tester,
    ) async {
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(),
        quickRecord: FakeQuickRecordSurface(),
      );
      await _open(tester, const ValueKey('settings-widget-opacity'));
      for (final percent in [100, 90, 80]) {
        expect(_row(vi.settingsTextSizeValue(percent)), findsOneWidget);
      }
      expect(_row(vi.settingsTextSizeValue(70)), findsNothing);
    });

    testWidgets('the widget opacity row is not there without widgets (web)', (
      tester,
    ) async {
      await _pumpSettings(tester, settings: FakeUserSettingsRepository());
      expect(
        find.byKey(const ValueKey('settings-widget-opacity')),
        findsNothing,
      );
      expect(find.text(vi.settingsWidgetOpacityRow), findsNothing);
    });

    testWidgets('Sáng, Tối and Theo hệ thống change the theme', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pumpSettings(tester, settings: settings);
      expect(_brightness(tester), Brightness.light);

      await _choose(tester, _themeKey, vi.settingsThemeDark);
      expect(_brightness(tester), Brightness.dark);
      expect(_valueOf(tester, _themeKey), vi.settingsThemeDark);

      await _choose(tester, _themeKey, vi.settingsThemeLight);
      expect(_brightness(tester), Brightness.light);

      await _choose(tester, _themeKey, vi.settingsThemeSystem);
      expect(_brightness(tester), Brightness.light);
      expect(settings.calls.map((c) => c.value), [
        ThemePreference.dark,
        ThemePreference.light,
        ThemePreference.system,
      ]);
    });

    testWidgets('Sáng wins over a dark system', (tester) async {
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(),
        brightness: Brightness.dark,
      );
      expect(_brightness(tester), Brightness.dark);

      await _choose(tester, _themeKey, vi.settingsThemeLight);

      expect(_brightness(tester), Brightness.light);
    });
  });

  group('text size', () {
    testWidgets('a percentage chosen sets the text size of every screen; '
        '"Theo hệ thống" goes back to the system size', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pumpSettings(tester, settings: settings, textScale: 1.3);
      expect(_valueOf(tester, _textSizeKey), vi.settingsTextSizeSystem);
      expect(_textScale(tester, find.byType(SettingsScreen)), 1.3);

      await _choose(tester, _textSizeKey, vi.settingsTextSizeValue(200));
      expect(settings.calls.last, (
        method: FakeSettingsMethod.textScale,
        uid: testUser.uid,
        value: 200,
      ));
      expect(_valueOf(tester, _textSizeKey), vi.settingsTextSizeValue(200));
      expect(_textScale(tester, find.byType(SettingsScreen)), 2);
      expect(tester.takeException(), isNull);

      // Another screen: Home.
      routerOf(tester).go('/home');
      await tester.pumpAndSettle();
      expect(_textScale(tester, find.byType(DestinationPage)), 2);

      routerOf(tester).go('/household/settings');
      await tester.pumpAndSettle();
      await _choose(tester, _textSizeKey, vi.settingsTextSizeSystem);

      expect(settings.calls.last.value, isNull);
      expect(settings.settings?.textScalePercent, isNull);
      expect(_textScale(tester, find.byType(SettingsScreen)), 1.3);
    });

    testWidgets('the choices are the system size, then 100% to 200% in '
        'steps of 10, the current one checked', (tester) async {
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(
          const UserSettings(textScalePercent: 150),
        ),
      );
      expect(_valueOf(tester, _textSizeKey), vi.settingsTextSizeValue(150));
      await _open(tester, _textSizeKey);
      expect(find.byType(SettingsChoiceRow), findsNWidgets(12));
      expect(
        find.descendant(
          of: _row(vi.settingsTextSizeValue(150)),
          matching: find.byIcon(Symbols.check_rounded),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Symbols.check_rounded), findsOneWidget);
    });

    testWidgets('a refused save goes back to the saved size', (tester) async {
      final settings = FakeUserSettingsRepository(
        const UserSettings(textScalePercent: 150),
      )..resultFor = (_) => const Err(SyncRejectedFailure());
      await _pumpSettings(tester, settings: settings);

      await _choose(tester, _textSizeKey, vi.settingsTextSizeValue(200));

      expect(settings.calls.last.value, 200);
      expect(find.text(vi.settingsSaveFailed), findsOneWidget);
      expect(_valueOf(tester, _textSizeKey), vi.settingsTextSizeValue(150));
    });

    testWidgets('a size changed on another device changes the value', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository(
        const UserSettings(textScalePercent: 150),
      );
      await _pumpSettings(tester, settings: settings);

      settings.emit(const UserSettings(textScalePercent: 120));
      await tester.pumpAndSettle();

      expect(_valueOf(tester, _textSizeKey), vi.settingsTextSizeValue(120));
    });
  });

  testWidgets('a refused save shows a snackbar and is reported once, with '
      'the code only', (tester) async {
    final reporter = RecordingErrorReporter();
    final watcher = FakeUserSettingsRepository();
    final doc = FakeSettingsDoc(
      FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
    );
    await _pumpSettings(
      tester,
      reporter: reporter,
      settings: _RefusingRepository(
        watcher,
        FirestoreUserSettingsRepository(
          reporter: reporter,
          firestore: FakeSettingsFirestore(FakeSettingsCollection(doc)),
        ),
      ),
    );

    await _choose(tester, _themeKey, vi.settingsThemeDark);

    expect(find.text(vi.settingsSaveFailed), findsOneWidget);
    expect(doc.writes.single.$1, {'theme_mode': 'dark'});
    expect(reporter.recorded.map((r) => '${r.error}'), [
      'SaveSettingsFailedError(permission-denied)',
    ]);
    expect(reporter.recorded.single.reason, saveSettingsFailedReason);
  });

  testWidgets('a refused save on the fake rolls the choice back', (
    tester,
  ) async {
    final settings = FakeUserSettingsRepository()
      ..resultFor = (_) => const Err(SyncRejectedFailure());
    await _pumpSettings(tester, settings: settings);

    await _choose(tester, _themeKey, vi.settingsThemeDark);

    expect(find.text(vi.settingsSaveFailed), findsOneWidget);
    expect(_brightness(tester), Brightness.light);
  });

  testWidgets('touch targets meet the guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpSettings(tester, settings: FakeUserSettingsRepository());

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    for (final key in [_languageKey, _themeKey, _textSizeKey]) {
      expect(
        tester.getSize(find.byKey(key)).height,
        greaterThanOrEqualTo(settingsRowMinHeight),
      );
    }
    await _open(tester, _themeKey);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    for (final label in [
      vi.settingsThemeSystem,
      vi.settingsThemeLight,
      vi.settingsThemeDark,
    ]) {
      expect(
        tester.getSize(_row(label)).height,
        greaterThanOrEqualTo(settingsChoiceRowMinHeight),
      );
    }
    semantics.dispose();
  });

  testWidgets('the selected row is bold', (tester) async {
    await _pumpSettings(
      tester,
      settings: FakeUserSettingsRepository(
        const UserSettings(theme: ThemePreference.dark),
      ),
    );

    await _open(tester, _themeKey);
    FontWeight? weightOf(String label) => tester
        .renderObject<RenderParagraph>(
          find.descendant(of: _row(label), matching: find.text(label)),
        )
        .text
        .style
        ?.fontWeight;
    expect(weightOf(vi.settingsThemeDark), FontWeight.w700);
    expect(weightOf(vi.settingsThemeLight), isNot(FontWeight.w700));
  });
  group('data (Stories 5.1 and 5.2)', () {
    final exportRow = find.byKey(const ValueKey('settings-export'));

    testWidgets('"Nhập từ file" is for the owner only and opens S35 '
        '(Story 9.1)', (tester) async {
      await pumpShell(
        tester,
        location: '/household/settings',
        overrides: [TestLedger(bookLedger()).override],
      );

      final importRow = find.byKey(const ValueKey('settings-import'));
      expect(
        find.descendant(
          of: importRow,
          matching: find.text(vi.settingsImportRow),
        ),
        findsOneWidget,
      );
      await Scrollable.ensureVisible(tester.element(importRow));
      await tester.pumpAndSettle();
      await tester.tap(importRow);
      await tester.pumpAndSettle();

      expect(find.byType(ImportScreen), findsOneWidget);
    });

    testWidgets('an editor has no "Nhập từ file" row (Story 9.1)', (
      tester,
    ) async {
      await pumpBook(
        tester,
        location: '/household/settings',
        role: HouseholdRole.editor,
      );

      expect(exportRow, findsOneWidget);
      expect(find.byKey(const ValueKey('settings-import')), findsNothing);
    });

    testWidgets('with a household open: "Dữ liệu" before "Tài khoản", and '
        '"Xuất Excel, CSV, JSON" opens the export sheet on the book period, '
        'with JSON offered', (tester) async {
      final sharer = FakeFileSharer();
      await pumpShell(
        tester,
        location: '/household/settings',
        fileSharer: sharer,
        overrides: [TestLedger(bookLedger()).override],
      );

      final heading = find.text(vi.settingsDataHeading);
      expect(heading, findsOneWidget);
      expect(
        find.descendant(
          of: exportRow,
          matching: find.text(vi.settingsExportRow),
        ),
        findsOneWidget,
      );
      await Scrollable.ensureVisible(tester.element(exportRow));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(heading).dy,
        lessThan(tester.getTopLeft(find.text(vi.settingsAccountHeading)).dy),
      );
      expect(tester.getSize(exportRow).height, greaterThanOrEqualTo(56));

      await tester.tap(exportRow);
      await tester.pumpAndSettle();

      expect(find.byType(ExportSheet), findsOneWidget);
      expect(vi.settingsExportRow, 'Xuất Excel, CSV, JSON');
      expect(find.byKey(const ValueKey('export-format-json')), findsOneWidget);
      expect(find.text(vi.exportFormatJson), findsOneWidget);
      expect(find.text('Xuất Excel · 01/11 – 30/11/2026'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('export-run')));
      await tester.pumpAndSettle();
      expect(
        sharer.shares.single.single.name,
        'ourmoney-2026-11-01_2026-11-30.xlsx',
      );
    });

    testWidgets('no household open: no "Dữ liệu"', (tester) async {
      await pumpShell(
        tester,
        location: '/household/settings',
        households: FakeHouseholdRepository.none(),
      );

      expect(find.text(vi.settingsDataHeading), findsNothing);
      expect(exportRow, findsNothing);
    });
  });

  group('account', () {
    Finder signOutRow() => find.ancestor(
      of: find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.text(vi.signOutAction),
      ),
      matching: find.byType(InkWell),
    );

    testWidgets('the last section shows the sign-in email as it is, then '
        'Đăng xuất', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(
          const AuthUser(uid: 'u1', email: 'Lan.Nguyen+Nha@Example.com'),
        ),
        location: '/household/settings',
      );

      final heading = find.text(vi.settingsAccountHeading);
      final label = find.text(vi.settingsSignedInEmail);
      final email = find.text('Lan.Nguyen+Nha@Example.com');
      final row = signOutRow();
      expect(heading, findsOneWidget);
      expect(label, findsOneWidget);
      expect(email, findsOneWidget);
      expect(row, findsOneWidget);
      // In this order, after the preview.
      final preview = find.text(vi.settingsPreviewLabel);
      final tops = [
        for (final finder in [preview, heading, label, email, row])
          tester.getTopLeft(finder).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));

      expect(tester.getSize(row).height, greaterThanOrEqualTo(56));
      expect(
        find.descendant(of: row, matching: find.byIcon(Symbols.logout_rounded)),
        findsOneWidget,
      );
      expect(
        find.ancestor(of: row, matching: find.byType(FocusRing)),
        findsOneWidget,
      );
      final text = tester.widget<Text>(
        find.descendant(of: row, matching: find.text(vi.signOutAction)),
      );
      expect(text.style!.fontSize, AppTypography.bodyLg.fontSize);
      expect(
        tester.getSemantics(row),
        isSemantics(
          label: vi.signOutAction,
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('without an email, only Đăng xuất shows', (tester) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(const AuthUser(uid: 'u1')),
        location: '/household/settings',
      );

      expect(find.text(vi.settingsAccountHeading), findsOneWidget);
      expect(find.text(vi.settingsSignedInEmail), findsNothing);
      expect(signOutRow(), findsOneWidget);
    });

    testWidgets('Đăng xuất opens S36', (tester) async {
      await _pumpSettings(tester, settings: FakeUserSettingsRepository());

      await Scrollable.ensureVisible(
        tester.element(signOutRow()),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(signOutRow());
      await tester.pumpAndSettle();

      expect(find.byType(SignOutDialog), findsOneWidget);
    });

    testWidgets('in English', (tester) async {
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(),
        locale: const Locale('en'),
      );

      expect(find.text(en.settingsAccountHeading), findsOneWidget);
      expect(find.text(en.settingsSignedInEmail), findsOneWidget);
      expect(find.text(testUser.email!), findsOneWidget);
      expect(find.text(en.signOutAction), findsOneWidget);
      // The danger zone: the title and the button carry the action name.
      expect(find.text(en.deleteUserAccountAction), findsNWidgets(2));
      expect(find.text(en.dangerZoneTitle), findsOneWidget);
      expect(find.text(en.settingsAboutHeading), findsOneWidget);
    });

    testWidgets('"Xoá tài khoản" is the last group "Vùng nguy hiểm", under '
        '"Đăng xuất", with its consequence, and opens step 1 of S37 (Story '
        '5.4)', (tester) async {
      await _pumpSettings(tester, settings: FakeUserSettingsRepository());
      final row = find.byKey(const ValueKey('settings-delete-account'));

      await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(row).dy,
        greaterThan(tester.getTopLeft(signOutRow()).dy),
      );
      expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      expect(find.text(vi.dangerZoneDeleteAccountConsequence), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(vi.dangerZoneTitle)).dy,
        greaterThan(tester.getTopLeft(signOutRow()).dy),
      );

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('delete-account-step-1')),
        findsOneWidget,
      );
    });
  });

  group('about and legal (Story 5.4)', () {
    final policyRow = find.byKey(const ValueKey('settings-privacy-policy'));
    final withdrawRow = find.byKey(const ValueKey('settings-withdraw-consent'));

    testWidgets('"Giới thiệu & pháp lý" comes before "Tài khoản", with "Chính '
        'sách bảo mật" (a link) and "Rút lại đồng ý"', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpSettings(tester, settings: FakeUserSettingsRepository());

      final heading = find.text(vi.settingsAboutHeading);
      await Scrollable.ensureVisible(tester.element(heading));
      await tester.pumpAndSettle();
      final tops = [
        for (final finder in [
          heading,
          policyRow,
          withdrawRow,
          find.text(vi.settingsAccountHeading),
        ])
          tester.getTopLeft(finder).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(
        find.descendant(
          of: policyRow,
          matching: find.text(vi.settingsAboutPrivacyPolicy),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: withdrawRow,
          matching: find.text(vi.settingsAboutWithdrawConsent),
        ),
        findsOneWidget,
      );
      expect(tester.getSize(policyRow).height, greaterThanOrEqualTo(56));
      expect(
        tester.getSemantics(policyRow),
        isSemantics(
          label: vi.settingsAboutPrivacyPolicy,
          isLink: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('"Chính sách bảo mật" opens the policy in the browser', (
      tester,
    ) async {
      final opened = <Uri>[];
      final url = Uri.parse('https://ourmoney.example/chinh-sach');
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: FakeConsentRepository.accepted(
          acceptedConsent(policy: PolicyInfo(privacyPolicyUrl: url)),
        ),
        linkOpener: (uri) async {
          opened.add(uri);
          return true;
        },
        location: '/household/settings',
      );

      await Scrollable.ensureVisible(tester.element(policyRow));
      await tester.pumpAndSettle();
      await tester.tap(policyRow);
      await tester.pumpAndSettle();

      expect(opened, [url]);
      expect(find.text(vi.consentPolicyUnavailable), findsNothing);
    });

    testWidgets('without a policy address, it opens the privacy page of the '
        'web app (Story 5.5)', (tester) async {
      final opened = <Uri>[];
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        linkOpener: (uri) async {
          opened.add(uri);
          return true;
        },
        location: '/household/settings',
      );

      await Scrollable.ensureVisible(tester.element(policyRow));
      await tester.pumpAndSettle();
      await tester.tap(policyRow);
      await tester.pumpAndSettle();

      expect(opened, [testInviteOrigin.resolve('/privacy/')]);
      expect(find.text(vi.consentPolicyUnavailable), findsNothing);
    });

    testWidgets('without a policy address or a web origin, it says the '
        'policy cannot be opened', (tester) async {
      final opened = <Uri>[];
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        withInviteOrigin: false,
        linkOpener: (uri) async {
          opened.add(uri);
          return true;
        },
        location: '/household/settings',
      );

      await Scrollable.ensureVisible(tester.element(policyRow));
      await tester.pumpAndSettle();
      await tester.tap(policyRow);
      await tester.pumpAndSettle();

      expect(opened, isEmpty);
      expect(find.text(vi.consentPolicyUnavailable), findsOneWidget);
    });

    testWidgets('"Rút lại đồng ý" opens its sheet', (tester) async {
      await _pumpSettings(tester, settings: FakeUserSettingsRepository());

      await Scrollable.ensureVisible(tester.element(withdrawRow));
      await tester.pumpAndSettle();
      await tester.tap(withdrawRow);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('withdraw-consent-sheet')),
        findsOneWidget,
      );
    });
  });
}
