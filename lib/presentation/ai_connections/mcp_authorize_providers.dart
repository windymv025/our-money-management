import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'mcp_authorize_providers.g.dart';

/// What the OAuth request [requestId] asks for, or why it cannot be shown (a
/// [Result], not an error, so Riverpod does not retry a call that needs the
/// network). Invalidate it to read it again.
@riverpod
Future<Result<McpAuthorizationRequest, Failure>> mcpAuthorizationRequest(
  Ref ref,
  String requestId,
) =>
    ref.watch(aiConnectionsRepositoryProvider).describeAuthorization(requestId);
