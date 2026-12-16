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

/// The Firebase project number of the `dev` flavor, for [mcpServerUrlFor]
/// (the `messagingSenderId` of `firebase_options_dev.dart`).
const String devFirebaseProjectNumber = '1082539481188';

/// The Firebase project number of the `prod` flavor (the `messagingSenderId`
/// of `firebase_options_prod.dart`).
const String prodFirebaseProjectNumber = '1029321711137';

/// The address of the `mcp` function of the Firebase project numbered
/// [projectNumber] (asia-southeast1), with no path.
///
/// It is the function's own `run.app` host because claude.ai's OAuth only
/// works there (checked 12/12/2026): through `cloudfunctions.net` the
/// metadata loses the `/mcp` path and `/authorize` answers 404. A personal
/// code works at both addresses (FR-58, AD-26).
String mcpServerUrlFor(String projectNumber) =>
    'https://mcp-$projectNumber.asia-southeast1.run.app';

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

/// How a connection was made.
enum McpConnectionKind {
  /// A personal code the member created in S41 (`om_pat_…`).
  token,

  /// A grant the member gave from claude.ai through S43 (OAuth).
  oauth,
}

/// One live connection of the signed-in member (S41): a personal code or an
/// OAuth grant. Never holds the code itself: the server keeps only its hash.
@immutable
final class McpConnection {
  /// Creates a connection.
  const new({
    required this.id,
    required this.label,
    required this.createdAt,
    required this.expiresAt,
    this.lastUsedAt,
    this.kind = McpConnectionKind.token,
  });

  /// The `token_id` (or grant ID), used to revoke it.
  final String id;

  /// The name the member gave it, user data (never logged or reported).
  final String label;

  /// When it was created.
  final DateTime createdAt;

  /// When it stops working.
  final DateTime expiresAt;

  /// When an AI last used it, or `null` when never.
  final DateTime? lastUsedAt;

  /// Whether it is a personal code or an OAuth grant (labeled "claude.ai").
  final McpConnectionKind kind;

  @override
  bool operator ==(Object other) =>
      other is McpConnection &&
      other.kind == kind &&
      other.id == id &&
      other.label == label &&
      other.createdAt == createdAt &&
      other.expiresAt == expiresAt &&
      other.lastUsedAt == lastUsedAt;

  @override
  int get hashCode =>
      Object.hash(id, label, createdAt, expiresAt, lastUsedAt, kind);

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

/// The permission an AI app asks for in S43.
enum McpScope {
  /// `ledger:read`.
  read('ledger:read'),

  /// `ledger:propose`.
  propose('ledger:propose');

  new(this.value);

  /// The scope string of the OAuth request.
  final String value;

  /// The scope named [value], or `null` for an unknown one.
  static McpScope? parse(String value) {
    for (final scope in values) {
      if (scope.value == value) return scope;
    }
    return null;
  }
}

/// What S43 shows about an OAuth request (`describeMcpAuthorization`).
@immutable
final class McpAuthorizationRequest {
  /// Creates the description.
  const new({
    required this.clientName,
    required this.redirectHost,
    required this.scopes,
  });

  /// The name the AI app gave itself: untrusted text, never logged or
  /// reported.
  final String clientName;

  /// The domain the browser goes back to.
  final String redirectHost;

  /// The permissions asked for.
  final List<McpScope> scopes;

  @override
  bool operator ==(Object other) =>
      other is McpAuthorizationRequest &&
      other.clientName == clientName &&
      other.redirectHost == redirectHost &&
      _sameScopes(other.scopes, scopes);

  @override
  int get hashCode => Object.hash(clientName, redirectHost, scopes.length);

  // The name is untrusted user data: kept out of logs.
  @override
  String toString() => 'McpAuthorizationRequest()';
}

bool _sameScopes(List<McpScope> a, List<McpScope> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Whether the app may open [url] after S43: `https`, or `http` on the
/// loopback host, the only redirects the server accepts.
bool isSafeMcpRedirect(Uri url) {
  if (url.scheme == 'https') return url.host.isNotEmpty;
  if (url.scheme == 'http') {
    return url.host == 'localhost' || url.host == '127.0.0.1';
  }
  return false;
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

  /// What the OAuth request [requestId] asks for (S43). Needs a connection.
  /// Fails with [NotFoundFailure] when the request expired or was used.
  /// Never throws.
  Future<Result<McpAuthorizationRequest, Failure>> describeAuthorization(
    String requestId,
  );

  /// Allows ([allow] `true`) or denies the OAuth request [requestId] for
  /// [householdId] and gives the address to send the browser to. Needs a
  /// connection. Fails with [PermissionDeniedFailure] when the household's
  /// AI connections are off or the user is not a member,
  /// [ConsentRequiredFailure] without the member's consent,
  /// [NotFoundFailure] when the request expired or was used. Never throws.
  Future<Result<Uri, Failure>> decideAuthorization(
    String requestId, {
    required String householdId,
    required bool allow,
  });
}
