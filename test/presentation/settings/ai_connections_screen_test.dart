import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/settings/ai_connections_providers.dart';
import 'package:our_money/presentation/settings/ai_connections_screen.dart';

import '../../support/fake_ai_connections_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

const String _serverUrl = 'https://example.test/mcp';

McpConnection _connection(String id, {DateTime? lastUsedAt}) => McpConnection(
  id: id,
  label: 'Laptop $id',
  createdAt: DateTime.utc(2026, 12),
  expiresAt: DateTime.utc(2027, 3),
  lastUsedAt: lastUsedAt,
);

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

  Future<FakeAiConnectionsRepository> pump(
    WidgetTester tester, {
    HouseholdRole role = HouseholdRole.owner,
    bool enabled = true,
    bool mcpConsent = true,
    List<McpConnection> connections = const [],
    FakeAiConnectionsRepository? repository,
  }) async {
    final fake =
        repository ??
        FakeAiConnectionsRepository(enabled: enabled, connections: connections);
    await pumpShell(
      tester,
      location: AppRoutes.aiConnections,
      households: FakeHouseholdRepository.owner(testHousehold(role: role)),
      overrides: [
        aiConnectionsRepositoryProvider.overrideWithValue(fake),
        consentStateProvider.overrideWith(
          (ref) => Stream.value(_consent(mcp: mcpConsent)),
        ),
        mcpServerUrlProvider.overrideWithValue(_serverUrl),
      ],
    );
    return fake;
  }

  Finder key(Key key) => find.byKey(key);

  bool switchOn(WidgetTester tester) => tester
      .widget<Switch>(
        find.descendant(
          of: key(aiConnectionsSwitchKey),
          matching: find.byType(Switch),
        ),
      )
      .value;

  testWidgets('the owner turns the household switch on and off', (
    tester,
  ) async {
    final fake = await pump(tester, enabled: false);
    expect(find.text(vi.aiConnectionsTitle), findsWidgets);
    expect(switchOn(tester), isFalse);
    expect(key(const ValueKey('ai-connections-off')), findsOneWidget);
    expect(key(aiConnectionsCreateKey), findsNothing);

    await tester.tap(key(aiConnectionsSwitchKey));
    await tester.pumpAndSettle();
    expect(fake.setEnabledCalls, [true]);
    expect(switchOn(tester), isTrue);
    expect(key(aiConnectionsCreateKey), findsOneWidget);

    await tester.tap(key(aiConnectionsSwitchKey));
    await tester.pumpAndSettle();
    expect(fake.setEnabledCalls, [true, false]);
    expect(key(aiConnectionsCreateKey), findsNothing);
  });

  testWidgets('a refused switch shows the failure', (tester) async {
    final fake = await pump(tester, enabled: false);
    fake.setEnabledResult = const Err(SyncRejectedFailure());
    await tester.tap(key(aiConnectionsSwitchKey));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(switchOn(tester), isFalse);
  });

  for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
    testWidgets('a ${role.name} sees the state read only', (tester) async {
      final fake = await pump(tester, role: role);
      expect(find.byType(Switch), findsNothing);
      expect(find.text(vi.settingOn), findsOneWidget);
      expect(find.textContaining(vi.aiConnectionsOwnerOnly), findsOneWidget);
      await tester.tap(key(aiConnectionsSwitchKey));
      await tester.pumpAndSettle();
      expect(fake.setEnabledCalls, isEmpty);
    });
  }

  testWidgets('a member lists the connections and sees when they were used', (
    tester,
  ) async {
    await pump(
      tester,
      role: HouseholdRole.viewer,
      connections: [
        _connection('a'),
        _connection('b', lastUsedAt: DateTime.utc(2026, 12, 5)),
      ],
    );
    expect(key(aiConnectionRowKey('a')), findsOneWidget);
    expect(find.text('Laptop a'), findsOneWidget);
    expect(find.textContaining(vi.aiConnectionsNeverUsed), findsOneWidget);
    expect(find.textContaining('Dùng lần cuối'), findsOneWidget);
    expect(find.textContaining('om_pat_'), findsNothing);
  });

  testWidgets('while the switch is off a member can still revoke a code', (
    tester,
  ) async {
    final fake = await pump(
      tester,
      enabled: false,
      connections: [_connection('a')],
    );
    expect(key(aiConnectionsCreateKey), findsNothing);
    await tester.tap(key(aiConnectionRevokeKey('a')));
    await tester.pumpAndSettle();
    await tester.tap(key(aiConnectionRevokeConfirmKey));
    await tester.pumpAndSettle();
    expect(fake.revokeCalls, ['a']);
  });

  testWidgets('an empty list and a failed list say so', (tester) async {
    final fake = FakeAiConnectionsRepository()
      ..listResult = const Err(NetworkRequiredFailure());
    await pump(tester, repository: fake);
    expect(key(const ValueKey('ai-connections-load-error')), findsOneWidget);

    fake.listResult = null;
    await tester.tap(key(const ValueKey('ai-connections-retry')));
    await tester.pumpAndSettle();
    expect(key(const ValueKey('ai-connections-empty')), findsOneWidget);
  });

  testWidgets('revoking asks first, then the row goes away', (tester) async {
    final fake = await pump(
      tester,
      connections: [_connection('a'), _connection('b')],
    );
    await tester.tap(key(aiConnectionRevokeKey('a')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.commonCancel));
    await tester.pumpAndSettle();
    expect(fake.revokeCalls, isEmpty);

    await tester.tap(key(aiConnectionRevokeKey('a')));
    await tester.pumpAndSettle();
    await tester.tap(key(aiConnectionRevokeConfirmKey));
    await tester.pumpAndSettle();
    expect(fake.revokeCalls, ['a']);
    expect(key(aiConnectionRowKey('a')), findsNothing);
    expect(key(aiConnectionRowKey('b')), findsOneWidget);
  });

  Future<void> createCode(WidgetTester tester, {String name = 'Laptop'}) async {
    await tester.tap(key(aiConnectionsCreateKey));
    await tester.pumpAndSettle();
    await tester.enterText(key(aiConnectionsNameFieldKey), name);
    await tester.pumpAndSettle();
    await tester.tap(key(aiConnectionsCreateConfirmKey));
    await tester.pumpAndSettle();
  }

  testWidgets('creating a code shows it once with the instructions', (
    tester,
  ) async {
    final fake = await pump(tester);
    await createCode(tester, name: '  Claude trên laptop ');

    expect(fake.consentCalls, isEmpty);
    expect(fake.createCalls, [(label: 'Claude trên laptop', days: 90)]);
    expect(key(tokenRevealKey), findsOneWidget);
    expect(find.text('om_pat_test'), findsOneWidget);
    expect(
      find.textContaining(
        'claude mcp add --transport http ourmoney $_serverUrl',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('mcp-remote'), findsOneWidget);
    expect(
      find.textContaining('Authorization: Bearer om_pat_test'),
      findsWidgets,
    );

    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(key(tokenRevealCopyKey));
    await tester.pumpAndSettle();
    expect(copied, 'om_pat_test');
    expect(find.text(vi.aiConnectionsCopied), findsOneWidget);

    // A tap outside does not close it; "Xong" does, and the code is gone.
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(key(tokenRevealKey), findsOneWidget);
    await tester.tap(key(tokenRevealDoneKey));
    await tester.pumpAndSettle();
    expect(key(tokenRevealKey), findsNothing);
    expect(find.text('om_pat_test'), findsNothing);
    expect(key(aiConnectionRowKey('token-new')), findsOneWidget);
  });

  testWidgets('the lifetime defaults to 90 days and can be changed', (
    tester,
  ) async {
    final fake = await pump(tester);
    await tester.tap(key(aiConnectionsCreateKey));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChoiceChip>(key(aiConnectionsLifetimeKey(90))).selected,
      isTrue,
    );
    await tester.tap(key(aiConnectionsLifetimeKey(365)));
    await tester.pumpAndSettle();
    await tester.enterText(key(aiConnectionsNameFieldKey), 'Máy bàn');
    await tester.pumpAndSettle();
    await tester.tap(key(aiConnectionsCreateConfirmKey));
    await tester.pumpAndSettle();
    expect(fake.createCalls, [(label: 'Máy bàn', days: 365)]);
  });

  testWidgets('a blank name cannot be created', (tester) async {
    final fake = await pump(tester);
    await createCode(tester, name: '   ');
    expect(fake.createCalls, isEmpty);
    expect(key(aiConnectionsNameFieldKey), findsOneWidget);
  });

  testWidgets('the first code asks for consent and records it first', (
    tester,
  ) async {
    final fake = await pump(tester, mcpConsent: false);
    await tester.tap(key(aiConnectionsCreateKey));
    await tester.pumpAndSettle();
    expect(key(aiConnectionsConsentKey), findsOneWidget);
    expect(find.text(vi.aiConnectionsConsentTitle), findsOneWidget);
    expect(fake.consentCalls, isEmpty);

    await tester.tap(key(aiConnectionsConsentAcceptKey));
    await tester.pumpAndSettle();
    expect(fake.consentCalls, [3]);
    expect(key(aiConnectionsNameFieldKey), findsOneWidget);
  });

  testWidgets('declining the consent creates nothing', (tester) async {
    final fake = await pump(tester, mcpConsent: false);
    await tester.tap(key(aiConnectionsCreateKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.commonCancel));
    await tester.pumpAndSettle();
    expect(fake.consentCalls, isEmpty);
    expect(key(aiConnectionsNameFieldKey), findsNothing);
  });

  testWidgets('a consent that fails to record stops the flow', (tester) async {
    final fake = FakeAiConnectionsRepository()
      ..consentResult = const Err(NetworkRequiredFailure());
    await pump(tester, mcpConsent: false, repository: fake);
    await tester.tap(key(aiConnectionsCreateKey));
    await tester.pumpAndSettle();
    await tester.tap(key(aiConnectionsConsentAcceptKey));
    await tester.pumpAndSettle();
    expect(key(aiConnectionsNameFieldKey), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('a sixth code says the limit is reached', (tester) async {
    final fake = FakeAiConnectionsRepository()
      ..createResult = const Err(ConflictFailure());
    await pump(tester, repository: fake);
    await createCode(tester);
    expect(find.text(vi.aiConnectionsLimitReached), findsOneWidget);
    expect(key(tokenRevealKey), findsNothing);
  });

  testWidgets('Settings has a row that opens S41', (tester) async {
    await pumpShell(
      tester,
      location: '/household/settings',
      households: FakeHouseholdRepository.owner(),
      overrides: [
        aiConnectionsRepositoryProvider.overrideWithValue(
          FakeAiConnectionsRepository(),
        ),
        consentStateProvider.overrideWith((ref) => Stream.value(_consent())),
      ],
    );
    final row = find.byKey(const ValueKey('settings-ai-connections'));
    await tester.scrollUntilVisible(row, 300);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(AiConnectionsBody), findsOneWidget);
  });

  testWidgets(
    'a connection made from claude.ai is labeled and can be revoked',
    (tester) async {
      final fake = await pump(
        tester,
        connections: [
          _connection('t1'),
          McpConnection(
            id: 'g1',
            label: 'Claude',
            createdAt: DateTime.utc(2026, 12),
            expiresAt: DateTime.utc(2027),
            kind: McpConnectionKind.oauth,
          ),
        ],
      );

      expect(key(aiConnectionOauthLabelKey('g1')), findsOneWidget);
      expect(
        find.descendant(
          of: key(aiConnectionRowKey('g1')),
          matching: find.textContaining(vi.aiConnectionsOauthLabel),
        ),
        findsOneWidget,
      );
      // A personal code has no such label.
      expect(key(aiConnectionOauthLabelKey('t1')), findsNothing);
      expect(
        find.descendant(
          of: key(aiConnectionRowKey('t1')),
          matching: find.textContaining(vi.aiConnectionsOauthLabel),
        ),
        findsNothing,
      );

      await tester.tap(key(aiConnectionRevokeKey('g1')));
      await tester.pumpAndSettle();
      await tester.tap(key(aiConnectionRevokeConfirmKey));
      await tester.pumpAndSettle();

      expect(fake.revokeCalls, ['g1']);
      expect(key(aiConnectionRowKey('g1')), findsNothing);
    },
  );
}
