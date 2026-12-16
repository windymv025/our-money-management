import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'ai_connections_providers.g.dart';

/// Whether the owner turned AI connections on for [householdId]
/// (`settings/integrations.mcp_enabled`).
@riverpod
Stream<bool> aiConnectionsEnabled(Ref ref, String householdId) =>
    ref.watch(aiConnectionsRepositoryProvider).watchEnabled(householdId);

/// The signed-in member's live connection codes in [householdId], or why
/// they could not be read (a [Result], not an error, so Riverpod does not
/// retry a call that needs the network). Invalidate it after a code is
/// created or revoked.
@riverpod
Future<Result<List<McpConnection>, Failure>> aiConnectionsList(
  Ref ref,
  String householdId,
) => ref.watch(aiConnectionsRepositoryProvider).list(householdId);

/// The address of the MCP server of the flavor in use (Story 14.2 serves it).
@riverpod
String mcpServerUrl(Ref ref) => mcpServerUrlFor(switch (currentFlavor()) {
  Flavor.dev => devFirebaseProjectNumber,
  Flavor.prod => prodFirebaseProjectNumber,
});
