import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart'
    show FirebaseFunctions, FirebaseFunctionsException;
import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/data/firestore/firestore_consent_repository.dart'
    show appVersionLabel, recordConsentCommand, unknownAppVersion;
import 'package:our_money/data/firestore/firestore_household_repository.dart'
    show householdsCollection, settingsCollection;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;
import 'package:package_info_plus/package_info_plus.dart';

/// ID of the integrations settings document (`mcp_enabled`, Story 14.1).
const String integrationsSettingsId = 'integrations';

/// Field of `settings/integrations`: whether AI connections are on.
const String mcpEnabledField = 'mcp_enabled';

/// Names of the callables of the AI connections (`recordConsent` is the
/// consent repository's `recordConsentCommand`).
const String createMcpTokenCommand = 'createMcpToken';

/// See [createMcpTokenCommand].
const String revokeMcpTokenCommand = 'revokeMcpToken';

/// See [createMcpTokenCommand]; a read, not a Command, so it leaves no audit
/// row.
const String listMcpTokensCallable = 'listMcpTokens';

/// See [createMcpTokenCommand]: the OAuth consent page's read (S43).
const String describeMcpAuthorizationCallable = 'describeMcpAuthorization';

/// See [createMcpTokenCommand]: allows or denies an OAuth request (S43).
const String approveMcpAuthorizationCommand = 'approveMcpAuthorization';

/// `details` of the `failed-precondition` that `createMcpToken` gives when the
/// household's AI connections are off.
const String mcpDisabledDetails = 'mcp_disabled';

/// Fixed `reason` of every [AiConnectionsFailedError] report.
const String aiConnectionsFailedReason = 'ai connections failed';

/// Reported to the `ErrorReporter` when an AI connections call fails for an
/// unexpected reason. Holds only the error [code], never the token, the
/// label or the request (AD-15).
@immutable
final class AiConnectionsFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The error code, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'AiConnectionsFailedError($code)';
}

/// The `Failure` for a Command error [code]; `reported` is `true` for the
/// codes worth a report (the unexpected ones).
({Failure failure, bool reported}) aiConnectionsFailureFromCode(
  String code, {
  Object? details,
}) {
  if (isCommandNetworkErrorCode(code)) {
    return (failure: const NetworkRequiredFailure(), reported: false);
  }
  return switch (code) {
    'resource-exhausted' => (failure: const ConflictFailure(), reported: false),
    // The household's switch is off: not something consent can fix.
    'failed-precondition' when details == mcpDisabledDetails => (
      failure: const PermissionDeniedFailure(),
      reported: false,
    ),
    'failed-precondition' => (
      failure: const ConsentRequiredFailure(),
      reported: false,
    ),
    'permission-denied' => (
      failure: const PermissionDeniedFailure(),
      reported: false,
    ),
    'not-found' => (failure: const NotFoundFailure(), reported: false),
    _ => (failure: const SyncRejectedFailure(), reported: true),
  };
}

/// The request data of `createMcpToken`.
Map<String, Object> createMcpTokenPayload(
  String householdId, {
  required String label,
  required int lifetimeDays,
}) => {
  'household_id': householdId,
  'label': label.trim(),
  'expires_in_days': lifetimeDays,
};

/// The request data of `recordConsent` for the `mcp` purpose.
Map<String, Object> mcpConsentPayload({
  required int policyVersion,
  required String locale,
  required bool isWeb,
  required String appVersion,
}) => {
  'policy_version': policyVersion,
  'locale': locale,
  'platform': isWeb ? 'web' : 'android',
  'app_version': appVersion,
  'purpose': 'mcp',
};

DateTime? _dateOf(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

/// The [McpConnection] of one entry of the `listMcpTokens` answer, or `null`
/// when it does not look like one.
McpConnection? mcpConnectionFrom(Object? data) {
  if (data is! Map) return null;
  final id = data['token_id'];
  final label = data['label'];
  final createdAt = _dateOf(data['created_at']);
  final expiresAt = _dateOf(data['expires_at']);
  if (id is! String || label is! String) return null;
  if (createdAt == null || expiresAt == null) return null;
  return McpConnection(
    id: id,
    label: label,
    createdAt: createdAt,
    expiresAt: expiresAt,
    lastUsedAt: _dateOf(data['last_used_at']),
    kind: data['kind'] == 'oauth'
        ? McpConnectionKind.oauth
        : McpConnectionKind.token,
  );
}

/// The [McpAuthorizationRequest] of the `describeMcpAuthorization` answer, or
/// `null` when it does not look right.
McpAuthorizationRequest? mcpAuthorizationRequestFrom(Object? data) {
  if (data is! Map) return null;
  final name = data['client_name'];
  final host = data['redirect_host'];
  final scopes = data['scopes'];
  if (name is! String || host is! String || scopes is! List) return null;
  return McpAuthorizationRequest(
    clientName: name,
    redirectHost: host,
    scopes: [
      for (final scope in scopes)
        if (scope is String) ?McpScope.parse(scope),
    ],
  );
}

/// The address of the `approveMcpAuthorization` answer, or `null` when it is
/// missing or not one the app may open ([isSafeMcpRedirect]).
Uri? mcpRedirectFrom(Object? data) {
  if (data is! Map) return null;
  final url = data['redirect_url'];
  if (url is! String) return null;
  final uri = Uri.tryParse(url);
  return uri != null && isSafeMcpRedirect(uri) ? uri : null;
}

/// The [NewMcpToken] of the `createMcpToken` answer, or `null` when it does
/// not look right.
NewMcpToken? newMcpTokenFrom(Object? data) {
  if (data is! Map) return null;
  final id = data['token_id'];
  final token = data['token'];
  final expiresAt = _dateOf(data['expires_at']);
  if (id is! String || token is! String || expiresAt == null) return null;
  return NewMcpToken(id: id, token: token, expiresAt: expiresAt);
}

/// [AiConnectionsRepository] on `settings/integrations` and the callables
/// `createMcpToken`, `revokeMcpToken`, `listMcpTokens` and `recordConsent`.
///
/// - [setEnabled] merges `mcp_enabled` and `server_updated_at`; the rules let
///   only the owner write it.
/// - The calls never throw; an unexpected error goes to [reporter] as an
///   [AiConnectionsFailedError] with the code only. Offline ([connectivity])
///   they fail at once with [NetworkRequiredFailure].
class FirestoreAiConnectionsRepository implements AiConnectionsRepository {
  /// Creates the repository. [firestore] and [functions] default to the
  /// instances of the default Firebase app, read only when needed.
  new({
    this.reporter,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    this.isWeb = kIsWeb,
    Future<String> Function()? appVersion,
    this.connectivity,
  }) : _firestoreOverride = firestore,
       _functionsOverride = functions,
       _appVersion = appVersion ?? _installedAppVersion;

  /// Checked before every call to a Command; `null` checks nothing.
  final ConnectivityService? connectivity;

  /// Receives an [AiConnectionsFailedError] for every unexpected failure.
  final ErrorReporter? reporter;

  /// Whether the app runs on web (`platform: web`) or Android.
  final bool isWeb;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseFunctions? _functionsOverride;
  final Future<String> Function() _appVersion;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  FirebaseFunctions get _functions =>
      _functionsOverride ??
      FirebaseFunctions.instanceFor(region: functionsRegion);

  static Future<String> _installedAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return appVersionLabel(info.version, info.buildNumber);
    } on Object {
      return unknownAppVersion;
    }
  }

  DocumentReference<Map<String, dynamic>> _integrations(String householdId) =>
      _firestore
          .collection(householdsCollection)
          .doc(householdId)
          .collection(settingsCollection)
          .doc(integrationsSettingsId);

  @override
  Stream<bool> watchEnabled(String householdId) {
    try {
      return _integrations(householdId)
          .snapshots()
          .map((snapshot) => snapshot.data()?[mcpEnabledField] == true);
    } on Object catch (error, stack) {
      // Firebase did not start: the switch cannot be read.
      _report(AiConnectionsFailedError.unexpectedCode);
      return Stream.error(error, stack);
    }
  }

  @override
  Future<Result<void, Failure>> setEnabled(
    String householdId, {
    required bool enabled,
  }) async {
    try {
      await _integrations(householdId).set({
        mcpEnabledField: enabled,
        'server_updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return const Ok(null);
    } on FirebaseException catch (error) {
      _report(error.code);
      return const Err(SyncRejectedFailure());
    } on Object {
      _report(AiConnectionsFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  /// Calls [name] with [payload] and gives the answer, or the [Failure].
  Future<Result<Object?, Failure>> _call(
    String name,
    Map<String, Object> payload,
  ) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    try {
      final result = await _functions
          .httpsCallable(name)
          .call<Object?>(payload);
      return Ok(result.data);
    } on FirebaseException catch (error) {
      if (isWebOfflineError(
        isWeb: isWeb,
        code: error.code,
        message: error.message,
      )) {
        return const Err(NetworkRequiredFailure());
      }
      final mapped = aiConnectionsFailureFromCode(
        error.code,
        details: error is FirebaseFunctionsException ? error.details : null,
      );
      if (mapped.reported) _report(error.code);
      return Err(mapped.failure);
    } on Object {
      _report(AiConnectionsFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  @override
  Future<Result<List<McpConnection>, Failure>> list(String householdId) async {
    final result = await _call(listMcpTokensCallable, {
      'household_id': householdId,
    });
    switch (result) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final tokens = value is Map ? value['tokens'] : null;
        if (tokens is! List) return const Err(SyncRejectedFailure());
        return Ok([for (final entry in tokens) ?mcpConnectionFrom(entry)]);
    }
  }

  @override
  Future<Result<void, Failure>> recordConsent({
    required int policyVersion,
    required String locale,
  }) async {
    final payload = mcpConsentPayload(
      policyVersion: policyVersion,
      locale: locale,
      isWeb: isWeb,
      appVersion: await _appVersion(),
    );
    final result = await _call(recordConsentCommand, payload);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok() => const Ok(null),
    };
  }

  @override
  Future<Result<NewMcpToken, Failure>> create(
    String householdId, {
    required String label,
    required int lifetimeDays,
  }) async {
    if (!isMcpTokenLabel(label) ||
        !mcpTokenLifetimeDays.contains(lifetimeDays)) {
      return const Err(InvalidDataFailure());
    }
    final result = await _call(
      createMcpTokenCommand,
      createMcpTokenPayload(
        householdId,
        label: label,
        lifetimeDays: lifetimeDays,
      ),
    );
    switch (result) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final created = newMcpTokenFrom(value);
        if (created == null) {
          _report(AiConnectionsFailedError.unexpectedCode);
          return const Err(SyncRejectedFailure());
        }
        return Ok(created);
    }
  }

  @override
  Future<Result<void, Failure>> revoke(String tokenId) async {
    final result = await _call(revokeMcpTokenCommand, {'token_id': tokenId});
    return switch (result) {
      Err(:final error) => Err(error),
      Ok() => const Ok(null),
    };
  }

  @override
  Future<Result<McpAuthorizationRequest, Failure>> describeAuthorization(
    String requestId,
  ) async {
    final result = await _call(describeMcpAuthorizationCallable, {
      'request_id': requestId,
    });
    switch (result) {
      // Here `failed-precondition` is a request that cannot be used any more,
      // never a missing consent.
      case Err(:final error) when error is ConsentRequiredFailure:
        return const Err(NotFoundFailure());
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final request = mcpAuthorizationRequestFrom(value);
        if (request == null) {
          _report(AiConnectionsFailedError.unexpectedCode);
          return const Err(SyncRejectedFailure());
        }
        return Ok(request);
    }
  }

  @override
  Future<Result<Uri, Failure>> decideAuthorization(
    String requestId, {
    required String householdId,
    required bool allow,
  }) async {
    final result = await _call(approveMcpAuthorizationCommand, {
      'request_id': requestId,
      'household_id': householdId,
      'decision': allow ? 'allow' : 'deny',
    });
    switch (result) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        final url = mcpRedirectFrom(value);
        if (url == null) {
          _report(AiConnectionsFailedError.unexpectedCode);
          return const Err(SyncRejectedFailure());
        }
        return Ok(url);
    }
  }

  /// Reports a failure with the error [code] only: never the exception, its
  /// message, the token or the label (AD-15).
  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              AiConnectionsFailedError(code),
              StackTrace.current,
              reason: aiConnectionsFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the AI connections screen.
    }
  }
}
