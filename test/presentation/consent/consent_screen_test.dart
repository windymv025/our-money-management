import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/offline_command_repositories.dart';

final Uri _policyUrl = Uri.parse('https://ourmoney.example/privacy');

/// The switch row titled [title].
Finder _switch(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(SwitchListTile));

bool _isOn(WidgetTester tester, String title) =>
    tester.widget<SwitchListTile>(_switch(title)).value;

FilledButton _agreeButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton));

Future<void> _agree(WidgetTester tester, AppLocalizations l10n) =>
    tapText(tester, l10n.consentAgree);

void main() {
  late AppLocalizations l10n;
  late AppLocalizations l10nEn;

  setUpAll(() async {
    l10n = await vi();
    l10nEn = await en();
  });

  group('routing', () {
    testWidgets('first sign-in: S2, with no top bar and no way back', (
      tester,
    ) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: FakeConsentRepository.none(),
      );

      expect(pathOf(tester), AppRoutes.consent);
      expect(find.byType(ConsentScreen), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(BackButton), findsNothing);
      expect(find.byType(AppShell), findsNothing);
    });

    testWidgets('a deep link goes to S2 before consent', (tester) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: FakeConsentRepository.none(),
        location: '/reports',
      );

      expect(pathOf(tester), AppRoutes.consent);
    });

    testWidgets('the splash screen shows while consent loads', (tester) async {
      final consent = FakeConsentRepository.loading();
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
        location: '/reports',
      );

      expect(find.byType(SplashScreen), findsOneWidget);

      consent.emit(acceptedConsent());
      await tester.pumpAndSettle();

      expect(pathOf(tester), '/reports');
    });

    testWidgets('with consent, the app opens without S2, and /consent goes '
        'Home', (tester) async {
      final router = await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
      );
      expect(pathOf(tester), AppRoutes.home);

      router.go(AppRoutes.consent);
      await tester.pumpAndSettle();

      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('a failed consent stream shows S2', (tester) async {
      final consent = FakeConsentRepository.loading()
        ..emitError(StateError('read failed'));
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );

      expect(pathOf(tester), AppRoutes.consent);
    });

    testWidgets('after a failed consent read, agreeing opens Home', (
      tester,
    ) async {
      final consent = FakeConsentRepository.loading()
        ..emitError(StateError('read failed'));
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );
      expect(pathOf(tester), AppRoutes.consent);

      await _agree(tester, l10n);

      expect(consent.calls, hasLength(1));
      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('terms changed while on Home: back to S2 with the earlier '
        'choices, then Home again', (tester) async {
      const choices = ConsentChoices(errorReports: true);
      final consent = FakeConsentRepository.accepted(
        acceptedConsent(choices: choices),
      );
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );
      expect(pathOf(tester), AppRoutes.home);

      consent.emit(
        noConsent(
          policy: const PolicyInfo(version: 2),
          previousChoices: choices,
        ),
      );
      await tester.pumpAndSettle();

      expect(pathOf(tester), AppRoutes.consent);
      expect(_isOn(tester, l10n.consentErrorReportsTitle), isTrue);
      expect(_isOn(tester, l10n.consentAnalyticsTitle), isFalse);

      await _agree(tester, l10n);

      expect(consent.calls.single.policyVersion, 2);
      expect(consent.calls.single.choices, choices);
      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('signing out on S2 goes to S1', (tester) async {
      final auth = FakeAuthService.signedIn();
      await pumpAuthApp(
        tester,
        auth: auth,
        consent: FakeConsentRepository.none(),
      );
      expect(pathOf(tester), AppRoutes.consent);

      auth.emit(null);
      await tester.pumpAndSettle();

      expect(pathOf(tester), AppRoutes.signIn);
    });
  });

  group('content', () {
    testWidgets('the ads of the web app are named only by the terms that '
        'have them', (tester) async {
      final consent = FakeConsentRepository.none();
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );
      expect(find.text(l10n.consentAdsBody), findsNothing);

      consent.emit(
        noConsent(policy: const PolicyInfo(version: webAdsPolicyVersion)),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.consentAdsHeading), findsOneWidget);
      expect(find.text(l10n.consentAdsBody), findsOneWidget);
    });

    testWidgets('Vietnamese: every part of S2, switches off', (tester) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: FakeConsentRepository.none(),
      );

      for (final text in [
        l10n.consentTitle,
        l10n.consentSensitiveData,
        l10n.consentPurposeHeading,
        l10n.consentPurposeBody,
        l10n.consentStorageHeading,
        l10n.consentStorageBody,
        l10n.consentPolicyLink,
        l10n.consentOptionalHeading,
        l10n.consentAnalyticsTitle,
        l10n.consentAnalyticsBody,
        l10n.consentErrorReportsTitle,
        l10n.consentErrorReportsBody,
        l10n.consentCoreNote,
        l10n.consentVietnamesePrevails,
        l10n.consentAgree,
      ]) {
        await tester.scrollUntilVisible(
          find.text(text),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(_isOn(tester, l10n.consentAnalyticsTitle), isFalse);
      expect(_isOn(tester, l10n.consentErrorReportsTitle), isFalse);
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.byIcon(Symbols.open_in_new_rounded), findsOneWidget);
      // The sensitive data and the transfer outside Vietnam are named.
      expect(l10n.consentSensitiveData, contains('lịch sử giao dịch'));
      expect(l10n.consentStorageBody, contains('ngoài Việt Nam'));
    });

    testWidgets('English: the same parts, and the Vietnamese text prevails', (
      tester,
    ) async {
      final consent = FakeConsentRepository.none();
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
        locale: const Locale('en'),
      );

      expect(find.text(l10nEn.consentTitle), findsOneWidget);
      expect(find.text(l10nEn.consentSensitiveData), findsOneWidget);
      expect(find.text(l10nEn.consentVietnamesePrevails), findsOneWidget);
      expect(find.text(l10n.consentTitle), findsNothing);

      await tapText(tester, l10nEn.consentAgree);

      expect(consent.calls.single.locale, 'en');
    });
  });

  group('agreeing', () {
    testWidgets('sends the switches, the terms version and the language, '
        'then opens Home', (tester) async {
      final consent = FakeConsentRepository.none(
        noConsent(policy: const PolicyInfo(version: 3)),
      );
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );

      await tapText(tester, l10n.consentErrorReportsTitle);
      expect(_isOn(tester, l10n.consentErrorReportsTitle), isTrue);
      await _agree(tester, l10n);

      final call = consent.calls.single;
      expect(call.choices, const ConsentChoices(errorReports: true));
      expect(call.policyVersion, 3);
      expect(call.locale, 'vi');
      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('while saving, the button is off and shows progress', (
      tester,
    ) async {
      final consent = FakeConsentRepository.none()..hold = Completer<void>();
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );

      await tester.ensureVisible(find.text(l10n.consentAgree));
      await tester.tap(find.text(l10n.consentAgree));
      await tester.pump();

      expect(_agreeButton(tester).onPressed, isNull);
      expect(
        find.descendant(
          of: find.byType(FilledButton),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<SwitchListTile>(_switch(l10n.consentAnalyticsTitle))
            .onChanged,
        isNull,
      );

      consent.hold!.complete();
      await tester.pumpAndSettle();
      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('offline: says a connection is needed, and Thử lại sends the '
        'same choices again', (tester) async {
      final consent = FakeConsentRepository.none()
        ..resultFor = (_) => const Err(NetworkRequiredFailure());
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );

      await tapText(tester, l10n.consentAnalyticsTitle);
      await _agree(tester, l10n);

      expect(find.text(l10n.consentNetworkRequired), findsOneWidget);
      expect(pathOf(tester), AppRoutes.consent);
      expect(_agreeButton(tester).onPressed, isNotNull);

      consent.resultFor = (_) => const Ok(null);
      await tapText(tester, l10n.authTryAgain);

      expect(consent.calls, hasLength(2));
      expect(consent.calls.last.choices, consent.calls.first.choices);
      expect(consent.calls.last.choices, const ConsentChoices(analytics: true));
      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('Thử lại sends the switches as they are now', (tester) async {
      final consent = FakeConsentRepository.none()
        ..resultFor = (_) => const Err(NetworkRequiredFailure());
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );

      await _agree(tester, l10n);
      expect(find.text(l10n.consentNetworkRequired), findsOneWidget);

      await tapText(tester, l10n.consentErrorReportsTitle);
      consent.resultFor = (_) => const Ok(null);
      await tapText(tester, l10n.authTryAgain);

      expect(consent.calls, hasLength(2));
      expect(consent.calls.first.choices, const ConsentChoices());
      expect(
        consent.calls.last.choices,
        const ConsentChoices(errorReports: true),
      );
      expect(consent.calls.last.locale, 'vi');
      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('after a successful save the button stays off until S2 is '
        'left', (tester) async {
      // The records arrive later through the listener, as from Firestore.
      final consent = FakeConsentRepository.none()..acceptOnRecord = false;
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );

      // The button keeps its progress ring, so the app never settles here.
      await tester.ensureVisible(find.text(l10n.consentAgree));
      await tester.tap(find.text(l10n.consentAgree));
      await tester.pump();
      await tester.pump();

      expect(pathOf(tester), AppRoutes.consent);
      expect(_agreeButton(tester).onPressed, isNull);
      await tester.tap(find.text(l10n.consentAgree), warnIfMissed: false);
      await tester.pump();
      expect(consent.calls, hasLength(1));

      consent.emit(acceptedConsent());
      await tester.pumpAndSettle();
      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('terms changed meanwhile: says so and stays on S2', (
      tester,
    ) async {
      final consent = FakeConsentRepository.none()
        ..resultFor = (_) => const Err(ConsentRequiredFailure());
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );

      await _agree(tester, l10n);

      expect(find.text(l10n.failureConsentRequired), findsOneWidget);
      expect(find.text(l10n.authTryAgain), findsNothing);
      expect(pathOf(tester), AppRoutes.consent);
    });

    testWidgets('any other failure: says the choices were not saved', (
      tester,
    ) async {
      final consent = FakeConsentRepository.none()
        ..resultFor = (_) => const Err(SyncRejectedFailure());
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: consent,
      );

      await _agree(tester, l10n);

      expect(find.text(l10n.consentSaveFailed), findsOneWidget);
      expect(find.text(l10n.authTryAgain), findsNothing);
      expect(pathOf(tester), AppRoutes.consent);
    });
  });

  group('privacy policy link', () {
    Future<List<Uri>> pumpWithPolicy(
      WidgetTester tester, {
      Uri? url,
      Future<bool> Function(Uri uri)? open,
      bool withInviteOrigin = true,
    }) async {
      final opened = <Uri>[];
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        withInviteOrigin: withInviteOrigin,
        consent: FakeConsentRepository.none(
          noConsent(policy: PolicyInfo(privacyPolicyUrl: url)),
        ),
        linkOpener: (uri) {
          opened.add(uri);
          return open?.call(uri) ?? Future.value(true);
        },
      );
      await tapText(tester, l10n.consentPolicyLink);
      return opened;
    }

    testWidgets('is announced as a link', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: FakeConsentRepository.none(),
      );

      expect(
        tester.getSemantics(find.text(l10n.consentPolicyLink)),
        isSemantics(isLink: true, isButton: true, isFocusable: true),
      );
      semantics.dispose();
    });

    testWidgets('opens the https address in the browser', (tester) async {
      final opened = await pumpWithPolicy(tester, url: _policyUrl);

      expect(opened, [_policyUrl]);
      expect(find.text(l10n.consentPolicyUnavailable), findsNothing);
    });

    testWidgets('without an address: opens the privacy page of the web app '
        '(Story 5.5)', (tester) async {
      final opened = await pumpWithPolicy(tester);

      expect(opened, [testInviteOrigin.resolve('/privacy/')]);
      expect(find.text(l10n.consentPolicyUnavailable), findsNothing);
    });

    testWidgets('without an address or a web origin: says it cannot be '
        'opened', (tester) async {
      final opened = await pumpWithPolicy(tester, withInviteOrigin: false);

      expect(opened, isEmpty);
      expect(find.text(l10n.consentPolicyUnavailable), findsOneWidget);
      expect(find.text(l10n.consentPolicyLink), findsOneWidget);
    });

    testWidgets('an http address is not used: the privacy page of the web '
        'app opens instead', (tester) async {
      final opened = await pumpWithPolicy(
        tester,
        url: privacyPolicyUrlFrom('http://ourmoney.example/privacy'),
      );

      expect(opened, [testInviteOrigin.resolve('/privacy/')]);
    });

    testWidgets('the browser fails: says it cannot be opened', (tester) async {
      await pumpWithPolicy(
        tester,
        url: _policyUrl,
        open: (_) => Future.value(false),
      );

      expect(find.text(l10n.consentPolicyUnavailable), findsOneWidget);
    });

    testWidgets('the browser throws: says it cannot be opened', (tester) async {
      await pumpWithPolicy(
        tester,
        url: _policyUrl,
        open: (_) => Future.error(StateError('no browser')),
      );

      expect(find.text(l10n.consentPolicyUnavailable), findsOneWidget);
    });
  });

  group('accessibility', () {
    testWidgets('no overflow at 200% text on a 360 wide screen, and the '
        'button scrolls into view', (tester) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: FakeConsentRepository.none(),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text(l10n.consentAgree),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      expect(find.text(l10n.consentAgree).hitTestable(), findsOneWidget);
    });

    testWidgets('meets the tap target and label guidelines', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: FakeConsentRepository.none(),
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  });

  testWidgets('offline through the Firestore adapter (Story 2.8): "Cần mạng" '
      'at once, and no Command is called', (tester) async {
    final connectivity = FakeConnectivityService.offline();
    final consent = OfflineCommandsConsentRepository(
      FakeConsentRepository.none(),
      connectivity: connectivity,
    );
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      consent: consent,
      connectivity: connectivity,
    );

    await _agree(tester, l10n);

    expect(find.text(l10n.consentNetworkRequired), findsOneWidget);
    expect(pathOf(tester), AppRoutes.consent);

    await tapText(tester, l10n.authTryAgain);
    expect(find.text(l10n.consentNetworkRequired), findsOneWidget);
    expect(connectivity.checks, 2);
    expect(consent.functions.names, isEmpty);
    expect(consent.reporter.recorded, isEmpty);
  });
}
