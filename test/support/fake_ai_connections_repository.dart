import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';

/// An [AiConnectionsRepository] for tests: the switch and the list are kept
/// in memory, every call is recorded, and each answer can be set by hand.
class FakeAiConnectionsRepository implements AiConnectionsRepository {
  /// Creates the fake with [connections] as the member's live codes and the
  /// switch [enabled].
  new({this.enabled = true, List<McpConnection> connections = const []})
    : connections = [...connections];

  final StreamController<bool> _enabled = StreamController<bool>.broadcast();

  /// Whether the household switch is on.
  bool enabled;

  /// The live codes [list] answers with.
  final List<McpConnection> connections;

  /// The answer of [setEnabled] (success by default).
  Result<void, Failure> setEnabledResult = const Ok(null);

  /// The answer of [list] when set; otherwise [connections].
  Result<List<McpConnection>, Failure>? listResult;

  /// The answer of [recordConsent] (success by default).
  Result<void, Failure> consentResult = const Ok(null);

  /// The answer of [create] when set; otherwise a code `om_pat_test`.
  Result<NewMcpToken, Failure>? createResult;

  /// The answer of [revoke] (success by default).
  Result<void, Failure> revokeResult = const Ok(null);

  /// The answer of [describeAuthorization].
  Result<McpAuthorizationRequest, Failure> describeResult = const Ok(
    McpAuthorizationRequest(
      clientName: 'Claude',
      redirectHost: 'claude.ai',
      scopes: [McpScope.read, McpScope.propose],
    ),
  );

  /// The answer of [decideAuthorization].
  Result<Uri, Failure> decideResult = Ok(
    Uri.parse('https://claude.ai/api/mcp/auth_callback?code=abc&state=xyz'),
  );

  /// The request IDs given to [describeAuthorization].
  final List<String> describeCalls = [];

  /// The arguments given to [decideAuthorization].
  final List<({String requestId, String householdId, bool allow})> decideCalls =
      [];

  /// The values given to [setEnabled].
  final List<bool> setEnabledCalls = [];

  /// The terms versions given to [recordConsent].
  final List<int> consentCalls = [];

  /// The names and lifetimes given to [create].
  final List<({String label, int days})> createCalls = [];

  /// The IDs given to [revoke].
  final List<String> revokeCalls = [];

  @override
  Stream<bool> watchEnabled(String householdId) async* {
    yield enabled;
    yield* _enabled.stream;
  }

  @override
  Future<Result<void, Failure>> setEnabled(
    String householdId, {
    required bool enabled,
  }) async {
    setEnabledCalls.add(enabled);
    if (setEnabledResult is Ok) {
      this.enabled = enabled;
      _enabled.add(enabled);
    }
    return setEnabledResult;
  }

  @override
  Future<Result<List<McpConnection>, Failure>> list(String householdId) async =>
      listResult ?? Ok([...connections]);

  @override
  Future<Result<void, Failure>> recordConsent({
    required int policyVersion,
    required String locale,
  }) async {
    consentCalls.add(policyVersion);
    return consentResult;
  }

  @override
  Future<Result<NewMcpToken, Failure>> create(
    String householdId, {
    required String label,
    required int lifetimeDays,
  }) async {
    createCalls.add((label: label, days: lifetimeDays));
    final result =
        createResult ??
        Ok(
          NewMcpToken(
            id: 'token-new',
            token: 'om_pat_test',
            expiresAt: DateTime.utc(2027, 3, 11),
          ),
        );
    if (result is Ok<NewMcpToken, Failure>) {
      connections.add(
        McpConnection(
          id: result.value.id,
          label: label,
          createdAt: DateTime.utc(2026, 12, 11),
          expiresAt: result.value.expiresAt,
        ),
      );
    }
    return result;
  }

  @override
  Future<Result<void, Failure>> revoke(String tokenId) async {
    revokeCalls.add(tokenId);
    if (revokeResult is Ok) connections.removeWhere((c) => c.id == tokenId);
    return revokeResult;
  }

  @override
  Future<Result<McpAuthorizationRequest, Failure>> describeAuthorization(
    String requestId,
  ) async {
    describeCalls.add(requestId);
    return describeResult;
  }

  @override
  Future<Result<Uri, Failure>> decideAuthorization(
    String requestId, {
    required String householdId,
    required bool allow,
  }) async {
    decideCalls.add((
      requestId: requestId,
      householdId: householdId,
      allow: allow,
    ));
    return decideResult;
  }
}
