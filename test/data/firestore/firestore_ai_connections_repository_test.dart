import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_ai_connections_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';

/// The parts of the adapter that need no Firebase. The rules are tested in
/// `test/rules/`, the Commands in `functions/test/`.
void main() {
  group('aiConnectionsFailureFromCode', () {
    test('tells the network, the limit, consent and permission apart', () {
      for (final code in [
        'unavailable',
        'deadline-exceeded',
        'network-request-failed',
      ]) {
        expect(aiConnectionsFailureFromCode(code), (
          failure: const NetworkRequiredFailure(),
          reported: false,
        ));
      }
      expect(aiConnectionsFailureFromCode('resource-exhausted'), (
        failure: const ConflictFailure(),
        reported: false,
      ));
      expect(aiConnectionsFailureFromCode('failed-precondition'), (
        failure: const ConsentRequiredFailure(),
        reported: false,
      ));
      expect(aiConnectionsFailureFromCode('permission-denied'), (
        failure: const PermissionDeniedFailure(),
        reported: false,
      ));
      expect(aiConnectionsFailureFromCode('not-found'), (
        failure: const NotFoundFailure(),
        reported: false,
      ));
    });

    test('a household with AI off is not a missing consent', () {
      expect(
        aiConnectionsFailureFromCode(
          'failed-precondition',
          details: mcpDisabledDetails,
        ),
        (failure: const PermissionDeniedFailure(), reported: false),
      );
      expect(
        aiConnectionsFailureFromCode('failed-precondition', details: 'x'),
        (failure: const ConsentRequiredFailure(), reported: false),
      );
    });

    test('a household with AI off is not a missing consent', () {
      expect(
        aiConnectionsFailureFromCode(
          'failed-precondition',
          details: mcpDisabledDetails,
        ),
        (failure: const PermissionDeniedFailure(), reported: false),
      );
      expect(
        aiConnectionsFailureFromCode('failed-precondition', details: 'x'),
        (failure: const ConsentRequiredFailure(), reported: false),
      );
    });

    test('reports only the unexpected codes', () {
      for (final code in ['internal', 'invalid-argument', 'unknown']) {
        expect(aiConnectionsFailureFromCode(code), (
          failure: const SyncRejectedFailure(),
          reported: true,
        ));
      }
    });
  });

  test('the create request is exactly household, trimmed label and days', () {
    expect(createMcpTokenPayload('h1', label: '  Laptop  ', lifetimeDays: 90), {
      'household_id': 'h1',
      'label': 'Laptop',
      'expires_in_days': 90,
    });
  });

  test('the consent request is the mcp shape of recordConsent', () {
    expect(
      mcpConsentPayload(
        policyVersion: 2,
        locale: 'vi',
        isWeb: true,
        appVersion: '0.1.0+1',
      ),
      {
        'policy_version': 2,
        'locale': 'vi',
        'platform': 'web',
        'app_version': '0.1.0+1',
        'purpose': 'mcp',
      },
    );
    expect(
      mcpConsentPayload(
        policyVersion: 1,
        locale: 'en',
        isWeb: false,
        appVersion: 'unknown',
      )['platform'],
      'android',
    );
  });

  group('mcpConnectionFrom', () {
    test('reads an entry of the list answer', () {
      expect(
        mcpConnectionFrom({
          'token_id': 't1',
          'label': 'Laptop',
          'created_at': '2026-12-11T01:00:00.000Z',
          'expires_at': '2027-03-11T01:00:00.000Z',
          'last_used_at': '2026-12-12T02:00:00.000Z',
        }),
        McpConnection(
          id: 't1',
          label: 'Laptop',
          createdAt: DateTime.utc(2026, 12, 11, 1),
          expiresAt: DateTime.utc(2027, 3, 11, 1),
          lastUsedAt: DateTime.utc(2026, 12, 12, 2),
        ),
      );
    });

    test('a code never used has no last use', () {
      final connection = mcpConnectionFrom({
        'token_id': 't1',
        'label': 'Laptop',
        'created_at': '2026-12-11T01:00:00.000Z',
        'expires_at': '2027-03-11T01:00:00.000Z',
        'last_used_at': null,
      });
      expect(connection!.lastUsedAt, isNull);
    });

    test('gives null for anything that does not look like a connection', () {
      expect(mcpConnectionFrom(null), isNull);
      expect(mcpConnectionFrom('x'), isNull);
      expect(mcpConnectionFrom({'token_id': 't1'}), isNull);
      expect(
        mcpConnectionFrom({
          'token_id': 't1',
          'label': 'L',
          'created_at': 'not a date',
          'expires_at': '2027-03-11T01:00:00.000Z',
        }),
        isNull,
      );
    });
  });

  group('newMcpTokenFrom', () {
    test('reads the create answer', () {
      expect(
        newMcpTokenFrom({
          'token_id': 't1',
          'token': 'om_pat_abc',
          'expires_at': '2027-03-11T01:00:00.000Z',
        }),
        NewMcpToken(
          id: 't1',
          token: 'om_pat_abc',
          expiresAt: DateTime.utc(2027, 3, 11, 1),
        ),
      );
    });

    test('gives null for a wrong answer', () {
      expect(newMcpTokenFrom(null), isNull);
      expect(newMcpTokenFrom({'token_id': 't1', 'token': 5}), isNull);
      expect(
        newMcpTokenFrom({'token_id': 't1', 'token': 'x', 'expires_at': 'no'}),
        isNull,
      );
    });
  });
}
