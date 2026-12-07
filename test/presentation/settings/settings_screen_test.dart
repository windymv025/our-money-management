import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/data/firestore/firestore_user_settings_repository.dart';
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
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

import '../../support/auth_harness.dart';
import '../../support/book_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_error_reporter.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/fake_settings_firestore.dart';
import '../../support/fake_user_settings_repository.dart';
import '../../support/shell_harness.dart';
import '../../support/theme_harness.dart';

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
  Future<Result<void, Failure>> saveTheme(String uid, ThemePreference theme) =>
      saver.saveTheme(uid, theme);

  @override
  Future<Result<void, Failure>> saveTextScale(String uid, int? percent) =>
      saver.saveTextScale(uid, percent);

  @override
  Future<Result<void, Failure>> saveThemeScheme(String uid, String name) =>
      saver.saveThemeScheme(uid, name);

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
}) => pumpAuthApp(
  tester,
  auth: FakeAuthService.signedIn(),
  settings: settings,
  location: location,
  size: size,
  brightness: brightness,
  textScale: textScale,
  locale: locale,
  reporter: reporter,
);

/// The [SettingsChoiceRow] showing [label].
Finder _row(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(SettingsChoiceRow),
);

/// The one semantics node of the row showing [label].
Finder _rowNode(String label) =>
    find.descendant(of: _row(label), matching: find.byType(MergeSemantics));

Future<void> _tapRow(WidgetTester tester, String label) async {
  // Centred, so the row is never under the translucent top bar.
  await Scrollable.ensureVisible(tester.element(_row(label)), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(_row(label));
  await tester.pumpAndSettle();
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
    testWidgets('on a phone, the "Cài đặt" row under the household tab', (
      tester,
    ) async {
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

    testWidgets('on a wide window, the sidebar item, with the page heading', (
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
    });

    testWidgets('on a wide window, the link to the trash (S33), which keeps '
        'Cài đặt selected', (tester) async {
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(),
        size: const Size(1280, 800),
      );
      final link = find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is HubLinkRow &&
              widget.destination == AppDestination.trash,
        ),
      );
      expect(link, findsOneWidget);
      await tester.ensureVisible(link);
      await tester.pumpAndSettle();
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/household/trash');
      expect(sidebarDestinationFor(pathOf(tester)), AppDestination.settings);
    });

    testWidgets('on a phone, no link to the trash in S34: the hub has it', (
      tester,
    ) async {
      await _pumpSettings(tester, settings: FakeUserSettingsRepository());
      expect(
        find.descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(HubLinkRow),
        ),
        findsNothing,
      );
    });
  });

  group('language', () {
    testWidgets('choosing English turns the whole app English at once and '
        'saves it', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pumpSettings(tester, settings: settings);
      expect(find.text(vi.settingsDisplayHeading), findsOneWidget);

      await _tapRow(tester, vi.languageEnglish);

      expect(find.text(en.settingsDisplayHeading), findsOneWidget);
      expect(find.text(en.navHousehold), findsOneWidget);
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

    testWidgets('each row is a checked or unchecked item of one group, read '
        'in its own language', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(
          const UserSettings(language: AppLanguage.vi),
        ),
      );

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
    testWidgets('Sáng, Tối and Theo hệ thống change the theme', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pumpSettings(tester, settings: settings);
      expect(_brightness(tester), Brightness.light);

      await _tapRow(tester, vi.settingsThemeDark);
      expect(_brightness(tester), Brightness.dark);

      await _tapRow(tester, vi.settingsThemeLight);
      expect(_brightness(tester), Brightness.light);

      await _tapRow(tester, vi.settingsThemeSystem);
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

      await _tapRow(tester, vi.settingsThemeLight);

      expect(_brightness(tester), Brightness.light);
    });
  });

  group('text size', () {
    testWidgets('the switch and the slider set the text size of every '
        'screen; the switch goes back to the system size', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pumpSettings(tester, settings: settings, textScale: 1.3);
      final slider = find.byType(Slider);
      expect(tester.widget<Slider>(slider).onChanged, isNull);
      expect(_textScale(tester, find.byType(SettingsScreen)), 1.3);

      // In the middle of the view, never under the bottom bar.
      await Scrollable.ensureVisible(
        tester.element(find.text(vi.settingsTextSizeSystem)),
        alignment: 0.5,
      );
      await tester.tap(find.text(vi.settingsTextSizeSystem));
      await tester.pumpAndSettle();
      // Off: the system size, on the slider's steps, becomes the user's.
      expect(settings.calls.last.value, 130);
      expect(tester.widget<Slider>(slider).onChanged, isNotNull);
      expect(tester.widget<Slider>(slider).value, 130);

      // Centred, never under the bottom bar.
      await Scrollable.ensureVisible(tester.element(slider), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.drag(slider, const Offset(1000, 0));
      await tester.pumpAndSettle();

      expect(settings.calls.last, (
        method: FakeSettingsMethod.textScale,
        uid: testUser.uid,
        value: 200,
      ));
      expect(_textScale(tester, find.byType(SettingsScreen)), 2);
      expect(tester.takeException(), isNull);

      // Another screen: Home.
      routerOf(tester).go('/home');
      await tester.pumpAndSettle();
      expect(_textScale(tester, find.byType(DestinationPage)), 2);

      routerOf(tester).go('/household/settings');
      await tester.pumpAndSettle();
      // In the middle of the view, never under the bottom bar.
      await Scrollable.ensureVisible(
        tester.element(find.text(vi.settingsTextSizeSystem)),
        alignment: 0.5,
      );
      await tester.tap(find.text(vi.settingsTextSizeSystem));
      await tester.pumpAndSettle();

      expect(settings.calls.last.value, isNull);
      expect(settings.settings?.textScalePercent, isNull);
      expect(_textScale(tester, find.byType(SettingsScreen)), 1.3);
    });

    testWidgets('a nonlinear system text size is measured at the body size', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository();
      setUpTestView(tester, size: const Size(360, 800));
      tester.platformDispatcher.defaultRouteNameTestValue =
          '/household/settings';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      await tester.pumpWidget(
        appWithAuth(
          FakeAuthService.signedIn(),
          settings: settings,
          // The system scaler, as Android 14+ gives it at 200%.
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const _NonlinearScaler()),
              child: const OurMoneyApp(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(vi.settingsTextSizeValue(200)), findsOneWidget);

      // In the middle of the view, never under the bottom bar.
      await Scrollable.ensureVisible(
        tester.element(find.text(vi.settingsTextSizeSystem)),
        alignment: 0.5,
      );
      await tester.tap(find.text(vi.settingsTextSizeSystem));
      await tester.pumpAndSettle();

      expect(settings.calls.last.value, 200);
    });

    testWidgets('a refused slider save goes back to the saved size', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository(
        const UserSettings(textScalePercent: 150),
      )..resultFor = (_) => const Err(SyncRejectedFailure());
      await _pumpSettings(tester, settings: settings);
      final slider = find.byType(Slider);

      // Centred, never under the bottom bar.
      await Scrollable.ensureVisible(tester.element(slider), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.drag(slider, const Offset(1000, 0));
      await tester.pumpAndSettle();

      expect(settings.calls.last.value, 200);
      expect(find.text(vi.settingsSaveFailed), findsOneWidget);
      expect(tester.widget<Slider>(slider).value, 150);
      expect(find.text(vi.settingsTextSizeValue(150)), findsOneWidget);
    });

    testWidgets('a size changed on another device moves the slider', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository(
        const UserSettings(textScalePercent: 150),
      );
      await _pumpSettings(tester, settings: settings);

      settings.emit(const UserSettings(textScalePercent: 120));
      await tester.pumpAndSettle();

      expect(tester.widget<Slider>(find.byType(Slider)).value, 120);
      expect(find.text(vi.settingsTextSizeValue(120)), findsOneWidget);
    });

    testWidgets('the slider reads its value as a percentage', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpSettings(
        tester,
        settings: FakeUserSettingsRepository(
          const UserSettings(textScalePercent: 150),
        ),
      );

      final node = find.semantics.byValue('150%').evaluate().single;
      expect(node.getSemanticsData().increasedValue, '160%');
      expect(node.getSemanticsData().decreasedValue, '140%');
      semantics.dispose();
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

    await _tapRow(tester, vi.settingsThemeDark);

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

    await _tapRow(tester, vi.settingsThemeDark);

    expect(find.text(vi.settingsSaveFailed), findsOneWidget);
    expect(_brightness(tester), Brightness.light);
  });

  testWidgets('touch targets meet the guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpSettings(tester, settings: FakeUserSettingsRepository());

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    for (final label in [
      vi.languageVietnamese,
      vi.settingsThemeSystem,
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

    FontWeight? weightOf(String label) => tester
        .renderObject<RenderParagraph>(find.text(label))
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
      expect(find.text(en.deleteUserAccountAction), findsOneWidget);
      expect(find.text(en.settingsAboutHeading), findsOneWidget);
    });

    testWidgets('"Xoá tài khoản" comes last, under "Đăng xuất", in the '
        'error colour, and opens step 1 of S37 (Story 5.4)', (tester) async {
      await _pumpSettings(tester, settings: FakeUserSettingsRepository());
      final row = find.byKey(const ValueKey('settings-delete-account'));

      await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(row).dy,
        greaterThan(tester.getTopLeft(signOutRow()).dy),
      );
      expect(tester.getSize(row).height, greaterThanOrEqualTo(56));
      final text = tester.widget<Text>(
        find.descendant(
          of: row,
          matching: find.text(vi.deleteUserAccountAction),
        ),
      );
      expect(
        text.style!.color,
        Theme.of(tester.element(row)).colorScheme.error,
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

/// A system text scaler that, like Android 14+, grows small text more than
/// large text: body text (16) doubles, 100 grows only to 110.
class _NonlinearScaler extends TextScaler {
  const new();

  @override
  double scale(double fontSize) =>
      fontSize <= 16 ? fontSize * 2 : fontSize + 10;

  @override
  double get textScaleFactor => 2;
}
