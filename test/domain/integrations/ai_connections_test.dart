import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';

void main() {
  group('isMcpTokenLabel', () {
    test('accepts 1 to 50 characters after trimming', () {
      expect(isMcpTokenLabel('Claude trên laptop'), isTrue);
      expect(isMcpTokenLabel('  a  '), isTrue);
      expect(isMcpTokenLabel('😀' * 50), isTrue);
    });

    test('refuses an empty, blank or too long name', () {
      expect(isMcpTokenLabel(''), isFalse);
      expect(isMcpTokenLabel('   '), isFalse);
      expect(isMcpTokenLabel('a' * 51), isFalse);
      expect(isMcpTokenLabel('😀' * 51), isFalse);
    });
  });

  test('the lifetimes are 30, 90 and 365 days, 90 first offered', () {
    expect(mcpTokenLifetimeDays, [30, 90, 365]);
    expect(defaultMcpTokenLifetimeDays, 90);
    expect(maxLiveMcpTokens, 5);
  });

  test('the server address names the project and the region', () {
    expect(
      mcpServerUrlFor(devFirebaseProjectId),
      'https://asia-southeast1-ourmoney-dev.cloudfunctions.net/mcp',
    );
    expect(
      mcpServerUrlFor(prodFirebaseProjectId),
      'https://asia-southeast1-ourmoney-prod.cloudfunctions.net/mcp',
    );
  });

  test('the Claude Code command holds the address and the code', () {
    expect(
      claudeCodeCommand(url: 'https://x/mcp', token: 'om_pat_abc'),
      'claude mcp add --transport http ourmoney https://x/mcp '
      '--header "Authorization: Bearer om_pat_abc"',
    );
  });

  test('the Claude Desktop entry holds the address and the code', () {
    final config = claudeDesktopConfig(
      url: 'https://x/mcp',
      token: 'om_pat_abc',
    );
    expect(config, contains('"mcp-remote"'));
    expect(config, contains('"https://x/mcp"'));
    expect(config, contains('"Authorization: Bearer om_pat_abc"'));
    expect(config.split('\n').first, '{');
    expect(config.split('\n').last, '}');
  });

  test('a connection and a new code never print their secrets or names', () {
    final connection = McpConnection(
      id: 'c1',
      label: 'Laptop của Minh',
      createdAt: DateTime.utc(2026),
      expiresAt: DateTime.utc(2027),
    );
    final created = NewMcpToken(
      id: 't1',
      token: 'om_pat_secret',
      expiresAt: DateTime.utc(2027),
    );
    expect('$connection', isNot(contains('Minh')));
    expect('$created', isNot(contains('secret')));
  });

  test('a connection is a personal code unless it says otherwise', () {
    final connection = McpConnection(
      id: 'c1',
      label: 'Claude',
      createdAt: DateTime.utc(2026),
      expiresAt: DateTime.utc(2027),
    );
    expect(connection.kind, McpConnectionKind.token);
    expect(
      connection,
      isNot(
        McpConnection(
          id: 'c1',
          label: 'Claude',
          createdAt: DateTime.utc(2026),
          expiresAt: DateTime.utc(2027),
          kind: McpConnectionKind.oauth,
        ),
      ),
    );
  });

  test('McpScope parses the two scopes and nothing else', () {
    expect(McpScope.parse('ledger:read'), McpScope.read);
    expect(McpScope.parse('ledger:propose'), McpScope.propose);
    expect(McpScope.parse('ledger:write'), isNull);
  });

  test('only https and loopback http addresses are safe to open', () {
    for (final url in [
      'https://claude.ai/cb',
      'http://localhost:33418/cb',
      'http://127.0.0.1/cb',
    ]) {
      expect(isSafeMcpRedirect(Uri.parse(url)), isTrue, reason: url);
    }
    for (final url in [
      'http://evil.com/cb',
      'http://localhost.evil.com/cb',
      'javascript:alert(1)',
      'ftp://x/y',
      'claude://cb',
      '/relative',
    ]) {
      expect(isSafeMcpRedirect(Uri.parse(url)), isFalse, reason: url);
    }
  });

  test('a request never prints the AI app name', () {
    const request = McpAuthorizationRequest(
      clientName: 'Secret App',
      redirectHost: 'claude.ai',
      scopes: [McpScope.read],
    );
    expect('$request', isNot(contains('Secret')));
  });
}
