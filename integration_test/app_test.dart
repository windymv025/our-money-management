import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';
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

  testWidgets('app starts on the Emulator and opens the splash screen', (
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
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text(l10n.appTitle), findsOneWidget);
    expect(find.text(l10n.splashLoading), findsOneWidget);

    await takeScreenshot(binding, tester, '01-splash');
  });
}
