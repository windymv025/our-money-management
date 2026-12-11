import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

/// The lifetimes, in days, a connection code may be created with (FR-58).
const List<int> mcpTokenLifetimeDays = [30, 90, 365];

/// The lifetime offered first.
const int defaultMcpTokenLifetimeDays = 90;

/// The longest name of a connection code, in characters.
const int mcpTokenLabelMaxLength = 50;

/// The most live codes one member may have in one household (AD-26).
const int maxLiveMcpTokens = 5;

/// The Firebase project of each flavor, for [mcpServerUrlFor].
const String devFirebaseProjectId = 'ourmoney-dev';

/// See [devFirebaseProjectId].
const String prodFirebaseProjectId = 'ourmoney-prod';

/// The address of the `mcp` function of Firebase project [projectId]
/// (asia-southeast1) [ASSUMPTION: the `cloudfunctions.net` form; Story 14.5
/// checks the `run.app` address, AD-26].
String mcpServerUrlFor(String projectId) =>
    'https://asia-southeast1-$projectId.cloudfunctions.net/mcp';

/// The command that adds the server to Claude Code.
String claudeCodeCommand({required String url, required String token}) =>
    'claude mcp add --transport http ourmoney $url '
    '--header "Authorization: Bearer $token"';

/// The `mcpServers` entry to add to `claude_desktop_config.json` for Claude
/// Desktop, which reaches a remote server through `mcp-remote`.
String claudeDesktopConfig({required String url, required String token}) => [
  '{',
  '  "mcpServers": {',
  '    "ourmoney": {',
  '      "command": "npx",',
  '      "args": [',
  '        "-y",',
  '        "mcp-remote",',
  '        "$url",',
  '        "--header",',
  '        "Authorization: Bearer $token"',
  '      ]',
  '    }',
  '  }',
  '}',
].join('\n');

/// Whether [label] is a name the server accepts: 1 to
/// [mcpTokenLabelMaxLength] characters after trimming.
bool isMcpTokenLabel(String label) {
  final trimmed = label.trim();
  return trimmed.isNotEmpty && trimmed.runes.length <= mcpTokenLabelMaxLength;
}

/// One live connection code of the signed-in member (S41). Never holds the
/// code itself: the server keeps only its hash.
@immutable
final class McpConnection {
  /// Creates a connection.
  const new({
    required this.id,
    required this.label,
    required this.createdAt,
    required this.expiresAt,
    this.lastUsedAt,
  });

  /// The `token_id`, used to revoke it.
  final String id;

  /// The name the member gave it, user data (never logged or reported).
  final String label;

  /// When it was created.
  final DateTime createdAt;

  /// When it stops working.
  final DateTime expiresAt;

  /// When an AI last used it, or `null` when never.
  final DateTime? lastUsedAt;

  @override
  bool operator ==(Object other) =>
      other is McpConnection &&
      other.id == id &&
      other.label == label &&
      other.createdAt == createdAt &&
      other.expiresAt == expiresAt &&
      other.lastUsedAt == lastUsedAt;

  @override
  int get hashCode => Object.hash(id, label, createdAt, expiresAt, lastUsedAt);

  // The label is user data: kept out of logs.
  @override
  String toString() => 'McpConnection($id)';
}

/// A code just created: the only time the app can show [token].
@immutable
final class NewMcpToken {
  /// Creates the result.
  const new({required this.id, required this.token, required this.expiresAt});

  /// The `token_id`.
  final String id;

  /// The secret code, `om_pat_…`. Never stored, logged or reported.
  final String token;

  /// When it stops working.
  final DateTime expiresAt;

  @override
  bool operator ==(Object other) =>
      other is NewMcpToken &&
      other.id == id &&
      other.token == token &&
      other.expiresAt == expiresAt;

  @override
  int get hashCode => Object.hash(id, token, expiresAt);

  @override
  String toString() => 'NewMcpToken($id)';
}

/// Reads and changes the AI connections of a household (S41, FR-58): the
/// owner's switch, the signed-in member's connection codes and the consent
/// they give before the first code.
///
/// The Firebase adapter lives in `data/firestore/`. Codes are made and
/// revoked only by the `createMcpToken` and `revokeMcpToken` Commands; the
/// app never reads `mcp_tokens` (AD-6).
abstract interface class AiConnectionsRepository {
  /// Whether the owner turned AI connections on for [householdId]
  /// (`settings/integrations.mcp_enabled`; off when the document is
  /// missing), then every change.
  Stream<bool> watchEnabled(String householdId);

  /// Turns AI connections on or off for [householdId] (the owner only).
  /// Shows at once through [watchEnabled], offline too. A refused write
  /// gives [SyncRejectedFailure]. Never throws.
  Future<Result<void, Failure>> setEnabled(
    String householdId, {
    required bool enabled,
  });

  /// The live codes of the signed-in member for [householdId]. Needs a
  /// connection ([NetworkRequiredFailure] offline). Never throws.
  Future<Result<List<McpConnection>, Failure>> list(String householdId);

  /// Records the member's consent to AI connections for the terms
  /// [policyVersion], shown in [locale] (`vi` or `en`). Needs a connection.
  /// Never throws.
  Future<Result<void, Failure>> recordConsent({
    required int policyVersion,
    required String locale,
  });

  /// Creates a code named [label] that works [lifetimeDays] days. Needs a
  /// connection. Fails with [ConflictFailure] when the member already has
  /// [maxLiveMcpTokens] live codes, [ConsentRequiredFailure] when consent
  /// or the household's switch is missing, [PermissionDeniedFailure] when
  /// not a member. Never throws.
  Future<Result<NewMcpToken, Failure>> create(
    String householdId, {
    required String label,
    required int lifetimeDays,
  });

  /// Revokes the code [tokenId]. Needs a connection. Revoking a code that is
  /// already revoked succeeds. Never throws.
  Future<Result<void, Failure>> revoke(String tokenId);
}
