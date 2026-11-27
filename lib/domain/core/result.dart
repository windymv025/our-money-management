import 'package:meta/meta.dart';

/// The outcome of an operation that can fail: either [Ok] with a value or
/// [Err] with an error.
///
/// Use cases return `Result<T, Failure>` instead of throwing (AD-1).
@immutable
sealed class Result<T, E> {
  const new();

  /// Whether this is an [Ok].
  bool get isOk => this is Ok<T, E>;

  /// Whether this is an [Err].
  bool get isErr => this is Err<T, E>;

  /// Returns [onOk] applied to the value, or [onErr] applied to the error.
  R fold<R>(R Function(T value) onOk, R Function(E error) onErr) {
    return switch (this) {
      Ok<T, E>(:final value) => onOk(value),
      Err<T, E>(:final error) => onErr(error),
    };
  }

  /// Transforms the value of an [Ok]; an [Err] passes through unchanged.
  Result<R, E> map<R>(R Function(T value) transform) {
    return switch (this) {
      Ok<T, E>(:final value) => Ok<R, E>(transform(value)),
      Err<T, E>(:final error) => Err<R, E>(error),
    };
  }
}

/// A successful [Result].
final class Ok<T, E> extends Result<T, E> {
  /// Creates a successful result holding [value].
  const new(this.value);

  /// The value of the successful operation.
  final T value;

  @override
  bool operator ==(Object other) => other is Ok && other.value == value;

  @override
  int get hashCode => Object.hash(Ok, value);

  @override
  String toString() => 'Ok($value)';
}

/// A failed [Result].
final class Err<T, E> extends Result<T, E> {
  /// Creates a failed result holding [error].
  const new(this.error);

  /// The reason the operation failed.
  final E error;

  @override
  bool operator ==(Object other) => other is Err && other.error == error;

  @override
  int get hashCode => Object.hash(Err, error);

  @override
  String toString() => 'Err($error)';
}
