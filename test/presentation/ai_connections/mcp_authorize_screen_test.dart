import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/ai_connections/mcp_authorize_screen.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/settings/ai_connections_screen.dart';

import '../../support/fake_ai_connections_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

const Set<String> goldenPlatforms = {'linux', 'windows'};

const String _requestId = 'req-1';

ConsentState _consent({bool mcp = true}) => ConsentState(
  policy: const PolicyInfo(version: 3),
  coreAccepted: true,
  mcpAccepted: mcp,
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  /// Opens S43; `opened` collects the links the page opens.
  Future<({FakeAiConnectionsRepository fake, List<Uri> opened})> pump(
    WidgetTester tester, {
    bool enabled = true,
    bool mcpConsent = true,
    String location = '${AppRoutes.mcpAuthorize}?request=$_requestId',
    FakeAiConnectionsRepository? repository,
    FakeHouseholdRepository? households,
    Size size = compactSize,
  }) async {
    final fake = repository ?? FakeAiConnectionsRepository(enabled: enabled);
    final opened = <Uri>[];
    await pumpShell(
      tester,
      location: location,
      size: size,
      households: households ?? FakeHouseholdRepository.owner(testHousehold()),
      overrides: [
        aiConnectionsRepositoryProvider.overrideWithValue(fake),
        consentStateProvider.overrideWith(
          (ref) => Stream.value(_consent(mcp: mcpConsent)),
        ),
        linkOpenerProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
    );
    return (fake: fake, opened: opened);
  }

  Finder key(Key key) => find.byKey(key);

  testWidgets(
    'shows the AI app, the domain, the household and the permissions',
    (tester) async {
      final harness = await pump(tester);

      expect(harness.fake.describeCalls, [_requestId]);
      expect(find.text(vi.mcpAuthorizeTitle), findsOneWidget);
      expect(find.text(vi.mcpAuthorizeIntro('Claude')), findsOneWidget);
      expect(find.text(vi.mcpAuthorizeRedirect('claude.ai')), findsOneWidget);
      expect(find.text(testHouseholdName), findsOneWidget);
      expect(find.text(vi.mcpAuthorizeScopeRead), findsOneWidget);
      expect(find.text(vi.mcpAuthorizeScopePropose), findsOneWidget);
      expect(find.text(vi.mcpAuthorizeWarning), findsOneWidget);
      expect(key(mcpAuthorizeAllowKey), findsOneWidget);
      expect(key(mcpAuthorizeDenyKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Cho phép sends allow for the household and opens the address', (
    tester,
  ) async {
    final harness = await pump(tester);

    await tester.tap(key(mcpAuthorizeAllowKey));
    await tester.pumpAndSettle();

    expect(harness.fake.decideCalls, [
      (requestId: _requestId, householdId: testHouseholdId, allow: true),
    ]);
    expect(harness.opened, [
      Uri.parse('https://claude.ai/api/mcp/auth_callback?code=abc&state=xyz'),
    ]);
    expect(key(mcpAuthorizeDoneKey), findsOneWidget);
    expect(find.text(vi.mcpAuthorizeDoneAllowed), findsOneWidget);

    // The button opens it again.
    await tester.tap(key(mcpAuthorizeOpenAppKey));
    await tester.pumpAndSettle();
    expect(harness.opened, hasLength(2));
  });

  testWidgets('Từ chối sends deny and opens the address it gets', (
    tester,
  ) async {
    final harness = await pump(tester);
    harness.fake.decideResult = Ok(
      Uri.parse('https://claude.ai/cb?error=access_denied&state=xyz'),
    );

    await tester.tap(key(mcpAuthorizeDenyKey));
    await tester.pumpAndSettle();

    expect(harness.fake.decideCalls.single.allow, isFalse);
    expect(harness.opened.single.queryParameters['error'], 'access_denied');
    expect(find.text(vi.mcpAuthorizeDoneDenied), findsOneWidget);
  });

  testWidgets('a household with AI connections off cannot be allowed', (
    tester,
  ) async {
    final harness = await pump(tester, enabled: false);

    expect(key(mcpAuthorizeDisabledKey), findsOneWidget);
    expect(find.text(vi.mcpAuthorizeDisabled), findsOneWidget);
    final allow = tester.widget<FilledButton>(key(mcpAuthorizeAllowKey));
    expect(allow.onPressed, isNull);
    // The member can still deny.
    expect(
      tester.widget<TonalButton>(key(mcpAuthorizeDenyKey)).onPressed,
      isNotNull,
    );
    expect(harness.fake.decideCalls, isEmpty);
  });

  testWidgets('a refusal of the server shows the reason and stays', (
    tester,
  ) async {
    final harness = await pump(tester);
    harness.fake.decideResult = const Err(PermissionDeniedFailure());

    await tester.tap(key(mcpAuthorizeAllowKey));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('mcp-authorize-failure')), findsOneWidget);
    expect(find.text(vi.mcpAuthorizeDisabled), findsOneWidget);
    expect(key(mcpAuthorizeDoneKey), findsNothing);
    expect(harness.opened, isEmpty);
  });

  testWidgets('a member without the consent gives it before Cho phép', (
    tester,
  ) async {
    final harness = await pump(tester, mcpConsent: false);

    await tester.tap(key(mcpAuthorizeAllowKey));
    await tester.pumpAndSettle();
    expect(key(aiConnectionsConsentKey), findsOneWidget);
    expect(harness.fake.decideCalls, isEmpty);

    await tester.tap(key(aiConnectionsConsentAcceptKey));
    await tester.pumpAndSettle();

    expect(harness.fake.consentCalls, [3]);
    expect(harness.fake.decideCalls, hasLength(1));
    expect(key(mcpAuthorizeDoneKey), findsOneWidget);
  });

  testWidgets('refusing the consent stops the decision', (tester) async {
    final harness = await pump(tester, mcpConsent: false);

    await tester.tap(key(mcpAuthorizeAllowKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.commonCancel));
    await tester.pumpAndSettle();

    expect(harness.fake.consentCalls, isEmpty);
    expect(harness.fake.decideCalls, isEmpty);
    expect(key(mcpAuthorizeAllowKey), findsOneWidget);
  });

  testWidgets('an expired or used request says so', (tester) async {
    final fake = FakeAiConnectionsRepository()
      ..describeResult = const Err(NotFoundFailure());
    await pump(tester, repository: fake);

    expect(key(mcpAuthorizeExpiredKey), findsOneWidget);
    expect(find.text(vi.mcpAuthorizeExpired), findsOneWidget);
    expect(key(mcpAuthorizeAllowKey), findsNothing);
  });

  testWidgets('a link without a request ID says the request is gone', (
    tester,
  ) async {
    final harness = await pump(tester, location: AppRoutes.mcpAuthorize);

    expect(key(mcpAuthorizeExpiredKey), findsOneWidget);
    expect(harness.fake.describeCalls, isEmpty);
  });

  testWidgets('offline shows the failure with a retry that reads again', (
    tester,
  ) async {
    final fake = FakeAiConnectionsRepository()
      ..describeResult = const Err(NetworkRequiredFailure());
    await pump(tester, repository: fake);
    expect(find.byKey(const ValueKey('mcp-authorize-load-error')), findsOne);

    fake.describeResult = const Ok(
      McpAuthorizationRequest(
        clientName: 'Claude',
        redirectHost: 'claude.ai',
        scopes: [McpScope.read],
      ),
    );
    await tester.tap(find.text(vi.aiConnectionsRetry));
    await tester.pumpAndSettle();

    expect(fake.describeCalls, hasLength(2));
    expect(key(mcpAuthorizeAllowKey), findsOneWidget);
    // Only the permission asked for is listed.
    expect(find.text(vi.mcpAuthorizeScopePropose), findsNothing);
  });

  testWidgets('opening the page takes the pending request', (tester) async {
    await pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    expect(container.read(pendingMcpRequestProvider), isNull);
  });

  testWidgets('S43 compact light golden', (tester) async {
    await pump(tester);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/mcp_authorize_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
