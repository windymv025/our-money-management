import 'package:meta/meta.dart';
import 'package:our_money/services/error_reporter.dart';

/// What is left of an error after the AD-15 filter: only its type name.
///
/// Error messages may carry amounts or account, category or fund names, so
/// [toString] returns the type name alone. SDKs that read
/// `error.toString()`, such as Crashlytics, see nothing else.
@immutable
final class ScrubbedError {
  /// Creates a scrubbed error of type [typeName].
  const new(this.typeName);

  /// The `runtimeType` name of the original error, for example `StateError`.
  final String typeName;

  @override
  bool operator ==(Object other) =>
      other is ScrubbedError && other.typeName == typeName;

  @override
  int get hashCode => typeName.hashCode;

  @override
  String toString() => typeName;
}

/// Returns the AD-15 view of [error]: its type name only.
ScrubbedError scrubError(Object error) => error is ScrubbedError
    ? error
    : ScrubbedError(error.runtimeType.toString());

/// Wraps an [ErrorSink] so it only receives the error type and stack (AD-15).
///
/// The error message and `reason` are dropped: both are free text that may
/// carry user data. Stacks only hold function and file names of the code.
class ScrubbingErrorSink implements SwitchableErrorSink {
  /// Wraps [inner].
  new(this.inner);

  /// The sink that receives the scrubbed reports.
  final ErrorSink inner;

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    final sink = inner;
    if (sink is SwitchableErrorSink) {
      await sink.setCollectionEnabled(enabled: enabled);
    }
  }

  @override
  Future<void> send(
    Object error,
    StackTrace stack, {
    required bool fatal,
    String? reason,
  }) => inner.send(scrubError(error), stack, fatal: fatal);
}
