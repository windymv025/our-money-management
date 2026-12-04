import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_analytics_service.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_error_reporter.dart';

Finder _sheet() => find.byKey(const ValueKey('withdraw-consent-sheet'));
Finder _analytics() => find.byKey(const ValueKey('withdraw-consent-analytics'));
Finder _errorReports() =>
    find.byKey(const ValueKey('withdraw-consent-error-reports'));

SwitchListTile _switch(WidgetTester tester, Finder finder) =>
    tester.widget<SwitchListTile>(
      find.descendant(of: finder, matching: find.byType(SwitchListTile)),
    );

const PolicyInfo _policy = PolicyInfo(version: 3);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  /// S34 with both optional consents on, then the sheet opened.
  Future<
    ({
      FakeConsentRepository consent,
      FakeAnalyticsService analytics,
      RecordingErrorReporter reporter,
    })
  >
  open(WidgetTester tester, {FakeConsentRepository? consent}) async {
    final repository =
        consent ??
        FakeConsentRepository.accepted(
          acceptedConsent(
            policy: _policy,
            choices: const ConsentChoices(analytics: true, errorReports: true),
          ),
        );
    final analytics = FakeAnalyticsService();
    final reporter = RecordingErrorReporter();
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      consent: repository,
      analytics: analytics,
      reporter: reporter,
      location: '/household/settings',
    );
    final row = find.byKey(const ValueKey('settings-withdraw-consent'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    return (consent: repository, analytics: analytics, reporter: reporter);
  }

  testWidgets('the switches follow the consent state, and the sheet says '
      'that each change is a new record', (tester) async {
    await open(
      tester,
      consent: FakeConsentRepository.accepted(
        acceptedConsent(choices: const ConsentChoices(analytics: true)),
      ),
    );

    expect(_sheet(), findsOneWidget);
    expect(
      find.descendant(
        of: _sheet(),
        matching: find.text(vi.withdrawConsentTitle),
      ),
      findsOneWidget,
    );
    expect(find.text(vi.withdrawConsentBody), findsOneWidget);
    expect(_switch(tester, _analytics()).value, isTrue);
    expect(_switch(tester, _errorReports()).value, isFalse);
    expect(find.text(vi.consentAnalyticsTitle), findsOneWidget);
    expect(find.text(vi.consentErrorReportsTitle), findsOneWidget);
  });

  testWidgets('turning usage statistics off records consent once with the '
      'new choices and the current terms, and turns Analytics off', (
    tester,
  ) async {
    final (:consent, :analytics, :reporter) = await open(tester);
    expect(analytics.isCollectionEnabled, isTrue);

    await tester.tap(_analytics());
    await tester.pumpAndSettle();

    expect(consent.calls, [
      (
        choices: const ConsentChoices(errorReports: true),
        policyVersion: 3,
        locale: 'vi',
      ),
    ]);
    expect(_switch(tester, _analytics()).value, isFalse);
    expect(_switch(tester, _errorReports()).value, isTrue);
    expect(analytics.isCollectionEnabled, isFalse);
    expect(reporter.isCollectionEnabled, isTrue);
  });

  testWidgets('turning error reports off records consent once and turns '
      'error reports off', (tester) async {
    final (:consent, :analytics, :reporter) = await open(tester);

    await tester.tap(_errorReports());
    await tester.pumpAndSettle();

    expect(consent.calls.single.choices, const ConsentChoices(analytics: true));
    expect(reporter.isCollectionEnabled, isFalse);
    expect(analytics.isCollectionEnabled, isTrue);
  });

  testWidgets('while it saves both switches are off; a failure puts the '
      'switch back and says why', (tester) async {
    final consent =
        FakeConsentRepository.accepted(
            acceptedConsent(
              choices: const ConsentChoices(
                analytics: true,
                errorReports: true,
              ),
            ),
          )
          ..resultFor = ((_) => const Err(NetworkRequiredFailure()))
          ..hold = Completer<void>();
    await open(tester, consent: consent);

    await tester.tap(_analytics());
    await tester.pump();
    expect(_switch(tester, _analytics()).value, isFalse);
    expect(_switch(tester, _analytics()).onChanged, isNull);
    expect(_switch(tester, _errorReports()).onChanged, isNull);

    consent.hold!.complete();
    await tester.pumpAndSettle();

    expect(consent.calls, hasLength(1));
    expect(_switch(tester, _analytics()).value, isTrue);
    expect(_switch(tester, _analytics()).onChanged, isNotNull);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('withdraw-consent-error')),
        matching: find.text(vi.consentNetworkRequired),
      ),
      findsOneWidget,
    );
  });

  testWidgets('"Rút lại đồng ý xử lý dữ liệu" closes the sheet and opens the '
      'account deletion, saying that withdrawing it is deleting the account', (
    tester,
  ) async {
    final (:consent, analytics: _, reporter: _) = await open(tester);
    final core = find.byKey(const ValueKey('withdraw-consent-core'));
    expect(
      find.descendant(
        of: core,
        matching: find.text(vi.withdrawConsentCoreTitle),
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(core);
    await tester.tap(core);
    await tester.pumpAndSettle();

    expect(_sheet(), findsNothing);
    final step1 = find.byKey(const ValueKey('delete-account-step-1'));
    expect(step1, findsOneWidget);
    expect(
      find.descendant(
        of: step1,
        matching: find.textContaining(vi.deleteUserAccountFromWithdrawBody),
      ),
      findsOneWidget,
    );
    expect(consent.calls, isEmpty);
  });

  testWidgets('200% text at 360: no overflow', (tester) async {
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      location: '/household/settings',
      textScale: 2,
    );
    final row = find.byKey(const ValueKey('settings-withdraw-consent'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final core = find.byKey(const ValueKey('withdraw-consent-core'));
    await tester.ensureVisible(core);
    expect(core.hitTestable(), findsOneWidget);
  });
}
