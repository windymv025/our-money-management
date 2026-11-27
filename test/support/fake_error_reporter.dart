import 'package:our_money/services/error_reporter.dart';

/// One report captured by a test double.
class RecordedError {
  /// Creates a captured report.
  new(this.error, this.stack, {required this.fatal, this.reason});

  /// The error.
  final Object error;

  /// Its stack trace.
  final StackTrace stack;

  /// Whether it was reported as fatal.
  final bool fatal;

  /// Optional context.
  final String? reason;
}

/// An [ErrorSink] that keeps every report in [sent].
class RecordingErrorSink implements ErrorSink {
  /// Reports sent so far.
  final List<RecordedError> sent = [];

  @override
  Future<void> send(
    Object error,
    StackTrace stack, {
    required bool fatal,
    String? reason,
  }) async {
    sent.add(RecordedError(error, stack, fatal: fatal, reason: reason));
  }
}

/// An [ErrorReporter] that keeps every report in [recorded].
class RecordingErrorReporter implements ErrorReporter {
  /// Reports recorded so far.
  final List<RecordedError> recorded = [];

  bool _enabled = false;

  @override
  bool get isCollectionEnabled => _enabled;

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    _enabled = enabled;
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  }) async {
    recorded.add(RecordedError(error, stack, fatal: fatal, reason: reason));
  }
}
