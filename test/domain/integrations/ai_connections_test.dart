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
}
