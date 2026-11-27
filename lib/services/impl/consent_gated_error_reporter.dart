import 'dart:async';
import 'dart:developer' as developer;

import 'package:our_money/services/error_reporter.dart';

/// Logs an error on the device only, for example to the debug console.
typedef LocalErrorLog = void Function(
  Object error,
  StackTrace stack, {
  required bool fatal,
});

void _developerLog(Object error, StackTrace stack, {required bool fatal}) {
  developer.log(
    fatal ? 'Fatal error' : 'Error',
    name: 'our_money',
    error: error,
    stackTrace: stack,
  );
}

/// The default [ErrorReporter]: always logs on the device, and forwards to
/// the [ErrorSink] only after collection is enabled.
///
/// Collection starts disabled (AD-17); Story 1.6 enables it after consent.
class ConsentGatedErrorReporter implements ErrorReporter {
  /// Creates a reporter that forwards to `sink` once enabled.
  new({required this._sink, this._localLog = _developerLog});

  final ErrorSink _sink;
  final LocalErrorLog _localLog;
  bool _collectionEnabled = false;

  @override
  bool get isCollectionEnabled => _collectionEnabled;

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    _collectionEnabled = enabled;
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  }) async {
    try {
      _localLog(error, stack, fatal: fatal);
    } on Object {
      // Logging must never make things worse.
    }
    if (!_collectionEnabled) return;
    try {
      await _sink.send(error, stack, fatal: fatal, reason: reason);
    } on Object catch (sinkError, sinkStack) {
      try {
        _localLog(sinkError, sinkStack, fatal: false);
      } on Object {
        // Ignore: the reporter must never throw.
      }
    }
  }
}

/// An [ErrorSink] that drops every report. Used until Story 1.2 adds
/// Crashlytics.
class NoopErrorSink implements ErrorSink {
  /// Creates the sink.
  const new();

  @override
  Future<void> send(
    Object error,
    StackTrace stack, {
    required bool fatal,
    String? reason,
  }) async {}
}
