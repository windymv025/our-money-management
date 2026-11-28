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

  testWidgets('app starts on the Emulator and opens the navigation frame', (
    tester,
  ) async {
    // Same flavor resolution as main(): `--flavor dev` on Android,
    // `--dart-define=FLAVOR=dev` on web.
    final flavor = currentFlavor();
    expect(flavor, Flavor.dev);
    expect(Firebase.app().options.projectId, emulatorProjectId);

    // The placeholder rules deny everything, so the Emulator answers
    // permission-denied: proof that the app talks to the Emulator.
    await expectLater(
      FirebaseFirestore.instance
          .doc('config/app')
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

    // Anonymous sign-in works on the Auth Emulator without any setup.
    final credential = await FirebaseAuth.instance.signInAnonymously().timeout(
      const Duration(seconds: 20),
    );
    expect(credential.user, isNotNull);
    await FirebaseAuth.instance.signOut();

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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          flavorProvider.overrideWithValue(flavor),
          backendTargetProvider.overrideWithValue(_emulator),
          errorReporterProvider.overrideWithValue(
            ConsentGatedErrorReporter(sink: const NoopErrorSink()),
          ),
        ],
        child: const OurMoneyApp(),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(appLocale);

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

    await takeScreenshot(binding, tester, '01-home');

    // Through the other three tabs.
    for (final (destination, shot) in [
      (AppDestination.book, '02-book'),
      (AppDestination.reports, '03-reports'),
      (AppDestination.household, '04-household'),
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
    await takeScreenshot(binding, tester, '05-sidebar');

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
