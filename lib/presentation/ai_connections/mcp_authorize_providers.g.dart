// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'mcp_authorize_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// What the OAuth request [requestId] asks for, or why it cannot be shown (a
/// [Result], not an error, so Riverpod does not retry a call that needs the
/// network). Invalidate it to read it again.

@ProviderFor(mcpAuthorizationRequest)
final mcpAuthorizationRequestProvider = McpAuthorizationRequestFamily._();

/// What the OAuth request [requestId] asks for, or why it cannot be shown (a
/// [Result], not an error, so Riverpod does not retry a call that needs the
/// network). Invalidate it to read it again.

final class McpAuthorizationRequestProvider
    extends
        $FunctionalProvider<
          AsyncValue<Result<McpAuthorizationRequest, Failure>>,
          Result<McpAuthorizationRequest, Failure>,
          FutureOr<Result<McpAuthorizationRequest, Failure>>
        >
    with
        $FutureModifier<Result<McpAuthorizationRequest, Failure>>,
        $FutureProvider<Result<McpAuthorizationRequest, Failure>> {
  /// What the OAuth request [requestId] asks for, or why it cannot be shown (a
  /// [Result], not an error, so Riverpod does not retry a call that needs the
  /// network). Invalidate it to read it again.
  McpAuthorizationRequestProvider._({
    required McpAuthorizationRequestFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'mcpAuthorizationRequestProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$mcpAuthorizationRequestHash();

  @override
  String toString() {
    return r'mcpAuthorizationRequestProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Result<McpAuthorizationRequest, Failure>>
  $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<Result<McpAuthorizationRequest, Failure>> create(Ref ref) {
    final argument = this.argument as String;
    return mcpAuthorizationRequest(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is McpAuthorizationRequestProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$mcpAuthorizationRequestHash() =>
    r'2ec0c7575e4b9f55db3be97f2448bf1a8feac465';

/// What the OAuth request [requestId] asks for, or why it cannot be shown (a
/// [Result], not an error, so Riverpod does not retry a call that needs the
/// network). Invalidate it to read it again.

final class McpAuthorizationRequestFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<Result<McpAuthorizationRequest, Failure>>,
          String
        > {
  McpAuthorizationRequestFamily._()
    : super(
        retry: null,
        name: r'mcpAuthorizationRequestProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What the OAuth request [requestId] asks for, or why it cannot be shown (a
  /// [Result], not an error, so Riverpod does not retry a call that needs the
  /// network). Invalidate it to read it again.

  McpAuthorizationRequestProvider call(String requestId) =>
      McpAuthorizationRequestProvider._(argument: requestId, from: this);

  @override
  String toString() => r'mcpAuthorizationRequestProvider';
}
