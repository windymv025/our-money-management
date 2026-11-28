import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/fab_record.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/impl/consent_gated_error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_auth_service.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart';

import 'support/screenshots.dart';

const String _emulatorHostDefine = String.fromEnvironment('EMULATOR_HOST');

/// Automation tests always run on the Emulator Suite (project
/// `demo-ourmoney`), never on `dev` or `prod`. The target is set here, not
/// from `USE_EMULATOR`, so a run can never reach a real project. Only the
/// host can change (`EMULATOR_HOST=localhost` with `adb reverse` on a
/// physical device).
const BackendTarget _emulator = BackendTarget.emulator(
  emulatorHost: _emulatorHostDefine != ''
      ? _emulatorHostDefine
      : (kIsWeb ? webEmulatorHost : androidEmulatorHost),
);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await const FirebaseBackendInitializer().initialize(_emulator);
  });

  testWidgets('sign-in on the Emulator, then the navigation frame', (
    tester,
  ) async {
    // Same flavor resolution as main(): `--flavor dev` on Android,
    // `--dart-define=FLAVOR=dev` on web.
    final flavor = currentFlavor();
    expect(flavor, Flavor.dev);
    expect(Firebase.app().options.projectId, emulatorProjectId);
    final l10n = await AppLocalizations.delegate.load(appLocale);

    // A session from an earlier run on this device must not skip S1.
    await FirebaseAuth.instance.signOut();

    // Nothing reads Firestore before sign-in: the shared-computer choice
    // must reach the Firestore settings first.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          flavorProvider.overrideWithValue(flavor),
          backendTargetProvider.overrideWithValue(_emulator),
          errorReporterProvider.overrideWithValue(
            ConsentGatedErrorReporter(sink: const NoopErrorSink()),
          ),
          authServiceProvider.overrideWithValue(
            FirebaseAuthService(languageCode: appLocale.languageCode),
          ),
        ],
        child: const OurMoneyApp(),
      ),
    );
    await _pumpUntilFound(tester, find.byType(SignInScreen));
    expect(find.text(l10n.authContinueWithGoogle), findsOneWidget);
    expect(find.text(l10n.authSignInWithEmail), findsOneWidget);
    expect(find.text(l10n.authCreateAccountWithEmail), findsOneWidget);
    await takeScreenshot(binding, tester, '01-sign-in');

    // On web (CI), as on a shared computer.
    if (kIsWeb) {
      await _tap(tester, find.text(l10n.authSharedDevice));
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );
    }

    // Create an account with a new email.
    final email = 'e2e-${DateTime.now().millisecondsSinceEpoch}@example.com';
    const password = 'e2e-pass';
    await _tap(tester, find.text(l10n.authCreateAccountWithEmail));
    await tester.enterText(_field(l10n.authEmailLabel), email);
    await tester.enterText(_field(l10n.authPasswordLabel), password);
    await _tap(tester, find.text(l10n.authCreateAccount).last);
    await _pumpUntilFound(tester, find.text(l10n.emptyHomeTitle));
    expect(FirebaseAuth.instance.currentUser?.email, email);
    await takeScreenshot(binding, tester, '02-home');
    if (kIsWeb) {
      expect(FirebaseFirestore.instance.settings.persistenceEnabled, isFalse);
    }

    // Signed out elsewhere: back to S1.
    await FirebaseAuth.instance.signOut();
    await _pumpUntilFound(tester, find.byType(SignInScreen));

    // A wrong password.
    await _tap(tester, find.text(l10n.authSignInWithEmail));
    await tester.enterText(_field(l10n.authEmailLabel), email);
    await tester.enterText(_field(l10n.authPasswordLabel), 'wrong-pass');
    await _tap(tester, find.text(l10n.authSignIn).last);
    await _pumpUntilFound(tester, find.text(l10n.authWrongCredentials));
    await takeScreenshot(binding, tester, '03-wrong-password');

    // Forgot password: the same answer whatever the email.
    await _tap(tester, find.text(l10n.authForgotPasswordLink));
    await _tap(tester, find.text(l10n.authSendResetLink));
    await _pumpUntilFound(tester, find.text(l10n.authResetLinkSent));
    await takeScreenshot(binding, tester, '04-reset-link-sent');
    await _tap(tester, find.text(l10n.authBackToSignIn));
    expect(find.byType(SignInScreen), findsOneWidget);

    // The right password opens Home.
    await _tap(tester, find.text(l10n.authSignInWithEmail));
    await tester.enterText(_field(l10n.authEmailLabel), email);
    await tester.enterText(_field(l10n.authPasswordLabel), password);
    await _tap(tester, find.text(l10n.authSignIn).last);
    await _pumpUntilFound(tester, find.text(l10n.emptyHomeTitle));
    expect(FirebaseAuth.instance.currentUser?.email, email);

    // The rules deny what no client may read, even when signed in, so the
    // Emulator answers permission-denied: proof that the app talks to the
    // Emulator.
    await expectLater(
      FirebaseFirestore.instance
          .doc('consents/probe')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 20)),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );

    // The placeholder Storage rules deny everything too.
    await expectLater(
      FirebaseStorage.instance
          .ref('probe.txt')
          .getDownloadURL()
          .timeout(const Duration(seconds: 20)),
      throwsA(
        isA<FirebaseException>().having((e) => e.code, 'code', 'unauthorized'),
      ),
    );

    // Error reports stay off until consent (AD-17).
    if (!kIsWeb) {
      expect(
        FirebaseCrashlytics.instance.isCrashlyticsCollectionEnabled,
        isFalse,
      );
    }

    // A phone (and the 390-wide CI browser) is compact: top bar, bottom bar
    // and Home's empty state.
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byType(AppTopBar), findsOneWidget);
    expect(find.byType(AppBottomNav), findsOneWidget);
    expect(find.byType(AppSidebarNav), findsNothing);
    expect(find.byType(FabRecord), findsOneWidget);
    _expectEmptyState(tester, AppDestination.home, l10n);

    // The theme follows the system brightness, and text uses the bundled
    // Plus Jakarta Sans.
    final context = tester.element(find.byType(DestinationPage));
    final brightness = MediaQuery.platformBrightnessOf(context);
    expect(Theme.of(context).brightness, brightness);
    final expectedColors = brightness == Brightness.dark
        ? AppColors.dark
        : AppColors.light;
    expect(context.appColors, expectedColors);
    final pageMaterial = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(DestinationPage),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(pageMaterial.color, expectedColors.surface);
    for (final text in [l10n.appTitle, l10n.emptyHomeTitle]) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
      expect(paragraph.text.style!.fontFamily, appFontFamily);
    }

    // Through the other three tabs.
    for (final (destination, shot) in [
      (AppDestination.book, '05-book'),
      (AppDestination.reports, '06-reports'),
      (AppDestination.household, '07-household'),
    ]) {
      await tester.tap(_inBottomNav(find.text(destination.label(l10n))));
      await tester.pumpAndSettle();
      _expectEmptyState(tester, destination, l10n);
      await takeScreenshot(binding, tester, shot);
    }

    // An expanded window: the sidebar replaces both bars.
    final ratio = tester.view.devicePixelRatio;
    tester.view.physicalSize = const Size(1280, 800) * ratio;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    expect(find.byType(AppSidebarNav), findsOneWidget);
    expect(find.byType(AppBottomNav), findsNothing);
    expect(find.byType(AppTopBar), findsNothing);
    final funds = AppDestination.funds.label(l10n);
    await tester.tap(
      find.descendant(
        of: find.byType(AppSidebarNav),
        matching: find.text(funds),
      ),
    );
    await tester.pumpAndSettle();
    _expectEmptyState(tester, AppDestination.funds, l10n);
    await takeScreenshot(binding, tester, '08-sidebar');

    // Back to the phone size: Funds stays open as a child of the household tab.
    final semantics = tester.ensureSemantics();
    tester.view.resetPhysicalSize();
    await tester.pumpAndSettle();
    expect(find.byType(AppBottomNav), findsOneWidget);
    expect(find.byType(AppSidebarNav), findsNothing);
    expect(
      tester.getSemantics(
        _inBottomNav(
          find.bySemanticsLabel(AppDestination.household.label(l10n)),
        ),
      ),
      isSemantics(isSelected: true),
    );
    expect(find.byType(BackButton), findsOneWidget);
    _expectEmptyState(tester, AppDestination.funds, l10n);
    semantics.dispose();
  });
}

/// The text field labelled [label].
Finder _field(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(TextField));

/// Scrolls [finder] into view, taps it and lets the app settle.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Pumps until [finder] finds something: sign-in answers come from the
/// Emulator over the network.
Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out after $timeout waiting for $finder');
    }
    await tester.pump();
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

Finder _inBottomNav(Finder matching) =>
    find.descendant(of: find.byType(AppBottomNav), matching: matching);

/// Expects the visible screen to be [destination] with its empty state.
void _expectEmptyState(
  WidgetTester tester,
  AppDestination destination,
  AppLocalizations l10n,
) {
  final page = tester.widget<DestinationPage>(find.byType(DestinationPage));
  expect(page.destination, destination);
  expect(find.text(destination.emptyTitle(l10n)), findsOneWidget);
  expect(find.text(destination.emptyBody(l10n)), findsOneWidget);
}
