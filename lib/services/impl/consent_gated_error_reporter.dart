import 'dart:async';
import 'dart:developer' as developer;

import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/report_scrubber.dart';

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
/// Every report passes the AD-15 filter ([ScrubbingErrorSink]) before it
/// reaches the sink: only the error type and stack leave the device.
///
/// Collection starts disabled (AD-17); Story 1.6 enables it after consent.
/// Turning it on or off also switches the SDK behind a
/// [SwitchableErrorSink].
class ConsentGatedErrorReporter implements ErrorReporter {
  /// Creates a reporter that forwards to `sink`, scrubbed, once enabled.
  new({required ErrorSink sink, this._localLog = _developerLog})
    : _sink = sink is ScrubbingErrorSink ? sink : ScrubbingErrorSink(sink);

  final ScrubbingErrorSink _sink;
  final LocalErrorLog _localLog;
  bool _collectionEnabled = false;

  @override
  bool get isCollectionEnabled => _collectionEnabled;

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    // Turn the flag off before the SDK, and on after it, so no report is
    // forwarded while the SDK switch disagrees with the user's choice.
    if (!enabled) _collectionEnabled = false;
    try {
      await _sink.setCollectionEnabled(enabled: enabled);
    } on Object catch (error, stack) {
      _logLocally(error, stack);
    }
    _collectionEnabled = enabled;
  }

  void _logLocally(Object error, StackTrace stack) {
    try {
      _localLog(error, stack, fatal: false);
    } on Object {
      // Ignore: the reporter must never throw.
    }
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
      _logLocally(sinkError, sinkStack);
    }
  }
}

/// An [ErrorSink] that drops every report. Used in tests and where no real
/// sink is available, for example web builds without a Sentry DSN.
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
