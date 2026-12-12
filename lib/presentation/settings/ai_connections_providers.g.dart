// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_connections_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the owner turned AI connections on for [householdId]
/// (`settings/integrations.mcp_enabled`).

@ProviderFor(aiConnectionsEnabled)
final aiConnectionsEnabledProvider = AiConnectionsEnabledFamily._();

/// Whether the owner turned AI connections on for [householdId]
/// (`settings/integrations.mcp_enabled`).

final class AiConnectionsEnabledProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether the owner turned AI connections on for [householdId]
  /// (`settings/integrations.mcp_enabled`).
  AiConnectionsEnabledProvider._({
    required AiConnectionsEnabledFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'aiConnectionsEnabledProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$aiConnectionsEnabledHash();

  @override
  String toString() {
    return r'aiConnectionsEnabledProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    final argument = this.argument as String;
    return aiConnectionsEnabled(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AiConnectionsEnabledProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$aiConnectionsEnabledHash() =>
    r'6b0cf367cb34b6b4f6a2c55f4d88f356a914a1d9';

/// Whether the owner turned AI connections on for [householdId]
/// (`settings/integrations.mcp_enabled`).

final class AiConnectionsEnabledFamily extends $Family
    with $FunctionalFamilyOverride<Stream<bool>, String> {
  AiConnectionsEnabledFamily._()
    : super(
        retry: null,
        name: r'aiConnectionsEnabledProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether the owner turned AI connections on for [householdId]
  /// (`settings/integrations.mcp_enabled`).

  AiConnectionsEnabledProvider call(String householdId) =>
      AiConnectionsEnabledProvider._(argument: householdId, from: this);

  @override
  String toString() => r'aiConnectionsEnabledProvider';
}

/// The signed-in member's live connection codes in [householdId], or why
/// they could not be read (a [Result], not an error, so Riverpod does not
/// retry a call that needs the network). Invalidate it after a code is
/// created or revoked.

@ProviderFor(aiConnectionsList)
final aiConnectionsListProvider = AiConnectionsListFamily._();

/// The signed-in member's live connection codes in [householdId], or why
/// they could not be read (a [Result], not an error, so Riverpod does not
/// retry a call that needs the network). Invalidate it after a code is
/// created or revoked.

final class AiConnectionsListProvider
    extends
        $FunctionalProvider<
          AsyncValue<Result<List<McpConnection>, Failure>>,
          Result<List<McpConnection>, Failure>,
          FutureOr<Result<List<McpConnection>, Failure>>
        >
    with
        $FutureModifier<Result<List<McpConnection>, Failure>>,
        $FutureProvider<Result<List<McpConnection>, Failure>> {
  /// The signed-in member's live connection codes in [householdId], or why
  /// they could not be read (a [Result], not an error, so Riverpod does not
  /// retry a call that needs the network). Invalidate it after a code is
  /// created or revoked.
  AiConnectionsListProvider._({
    required AiConnectionsListFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'aiConnectionsListProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$aiConnectionsListHash();

  @override
  String toString() {
    return r'aiConnectionsListProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Result<List<McpConnection>, Failure>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Result<List<McpConnection>, Failure>> create(Ref ref) {
    final argument = this.argument as String;
    return aiConnectionsList(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AiConnectionsListProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$aiConnectionsListHash() => r'ee3ae1d44ed669121bed6ed372c6335f55a01dc2';

/// The signed-in member's live connection codes in [householdId], or why
/// they could not be read (a [Result], not an error, so Riverpod does not
/// retry a call that needs the network). Invalidate it after a code is
/// created or revoked.

final class AiConnectionsListFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<Result<List<McpConnection>, Failure>>,
          String
        > {
  AiConnectionsListFamily._()
    : super(
        retry: null,
        name: r'aiConnectionsListProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The signed-in member's live connection codes in [householdId], or why
  /// they could not be read (a [Result], not an error, so Riverpod does not
  /// retry a call that needs the network). Invalidate it after a code is
  /// created or revoked.

  AiConnectionsListProvider call(String householdId) =>
      AiConnectionsListProvider._(argument: householdId, from: this);

  @override
  String toString() => r'aiConnectionsListProvider';
}

/// The address of the MCP server of the flavor in use (Story 14.2 serves it).

@ProviderFor(mcpServerUrl)
final mcpServerUrlProvider = McpServerUrlProvider._();

/// The address of the MCP server of the flavor in use (Story 14.2 serves it).

final class McpServerUrlProvider
    extends $FunctionalProvider<String, String, String>
    with $Provider<String> {
  /// The address of the MCP server of the flavor in use (Story 14.2 serves it).
  McpServerUrlProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'mcpServerUrlProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$mcpServerUrlHash();

  @$internal
  @override
  $ProviderElement<String> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String create(Ref ref) {
    return mcpServerUrl(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String>(value),
    );
  }
}

String _$mcpServerUrlHash() => r'cd27c272a10a022a003492ecdfee2ae769d1d2dc';
