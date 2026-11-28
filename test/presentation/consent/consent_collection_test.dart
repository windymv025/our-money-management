import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_analytics_service.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_error_reporter.dart';

/// `consentCollectionProvider`, through the app: error reports and usage
/// statistics are on only while their consent is on (AD-17).
void main() {
  late AppLocalizations l10n;

  setUpAll(() async {
    l10n = await vi();
  });

  testWidgets('before consent both stay off; agreeing turns on only what '
      'was chosen', (tester) async {
    final reporter = RecordingErrorReporter();
    final analytics = FakeAnalyticsService();
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      consent: FakeConsentRepository.none(),
      reporter: reporter,
      analytics: analytics,
    );

    expect(reporter.isCollectionEnabled, isFalse);
    expect(analytics.isCollectionEnabled, isFalse);
    expect(analytics.changes, everyElement(isFalse));

    await tapText(tester, l10n.consentErrorReportsTitle);
    // Choosing is not consenting yet.
    expect(reporter.isCollectionEnabled, isFalse);
    await tapText(tester, l10n.consentAgree);

    expect(pathOf(tester), AppRoutes.home);
    expect(reporter.isCollectionEnabled, isTrue);
    expect(analytics.isCollectionEnabled, isFalse);
  });

  testWidgets('both on when both were accepted', (tester) async {
    final reporter = RecordingErrorReporter();
    final analytics = FakeAnalyticsService();
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      consent: FakeConsentRepository.accepted(
        acceptedConsent(
          choices: const ConsentChoices(analytics: true, errorReports: true),
        ),
      ),
      reporter: reporter,
      analytics: analytics,
    );

    expect(reporter.isCollectionEnabled, isTrue);
    expect(analytics.isCollectionEnabled, isTrue);
  });

  testWidgets('signing out turns both off', (tester) async {
    final auth = FakeAuthService.signedIn();
    final reporter = RecordingErrorReporter();
    final analytics = FakeAnalyticsService();
    await pumpAuthApp(
      tester,
      auth: auth,
      consent: FakeConsentRepository.accepted(
        acceptedConsent(
          choices: const ConsentChoices(analytics: true, errorReports: true),
        ),
      ),
      reporter: reporter,
      analytics: analytics,
    );
    expect(reporter.isCollectionEnabled, isTrue);

    auth.emit(null);
    await tester.pumpAndSettle();

    expect(pathOf(tester), AppRoutes.signIn);
    expect(reporter.isCollectionEnabled, isFalse);
    expect(analytics.isCollectionEnabled, isFalse);
  });

  testWidgets('a terms change turns both off until the user agrees again', (
    tester,
  ) async {
    const choices = ConsentChoices(analytics: true, errorReports: true);
    final consent = FakeConsentRepository.accepted(
      acceptedConsent(choices: choices),
    );
    final reporter = RecordingErrorReporter();
    final analytics = FakeAnalyticsService();
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      consent: consent,
      reporter: reporter,
      analytics: analytics,
    );
    expect(analytics.isCollectionEnabled, isTrue);

    consent.emit(
      noConsent(policy: const PolicyInfo(version: 2), previousChoices: choices),
    );
    await tester.pumpAndSettle();

    expect(reporter.isCollectionEnabled, isFalse);
    expect(analytics.isCollectionEnabled, isFalse);

    await tapText(tester, l10n.consentAgree);

    expect(reporter.isCollectionEnabled, isTrue);
    expect(analytics.isCollectionEnabled, isTrue);
  });

  testWidgets('loading and a failed read keep both off', (tester) async {
    final consent = FakeConsentRepository.loading();
    final reporter = RecordingErrorReporter();
    final analytics = FakeAnalyticsService();
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      consent: consent,
      reporter: reporter,
      analytics: analytics,
    );

    expect(reporter.isCollectionEnabled, isFalse);
    expect(analytics.isCollectionEnabled, isFalse);

    consent.emitError(StateError('read failed'));
    await tester.pumpAndSettle();

    expect(reporter.isCollectionEnabled, isFalse);
    expect(analytics.isCollectionEnabled, isFalse);
  });

  testWidgets('signed out at start: off, and nothing reads consent', (
    tester,
  ) async {
    final consent = FakeConsentRepository.accepted(
      acceptedConsent(
        choices: const ConsentChoices(analytics: true, errorReports: true),
      ),
    );
    final reporter = RecordingErrorReporter();
    final analytics = FakeAnalyticsService();
    await pumpAuthApp(
      tester,
      consent: consent,
      reporter: reporter,
      analytics: analytics,
    );

    expect(pathOf(tester), AppRoutes.signIn);
    expect(consent.watchedUids, isEmpty);
    expect(reporter.isCollectionEnabled, isFalse);
    expect(analytics.isCollectionEnabled, isFalse);
  });
}
