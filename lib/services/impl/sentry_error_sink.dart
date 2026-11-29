import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/report_scrubber.dart';
import 'package:sentry/sentry.dart';

/// The parts of Sentry the sink uses, so tests can fake the SDK.
abstract interface class SentryApi {
  /// Starts the SDK for [dsn]. Called once, when collection is first enabled.
  Future<void> start({required String dsn, required String environment});

  /// Stops the SDK; nothing is sent until [start] is called again.
  Future<void> stop();

  /// Sends one report.
  Future<void> capture(Object error, StackTrace stack, {required bool fatal});
}

/// [SentryApi] backed by the Sentry Dart SDK, used on web where Crashlytics
/// has no Flutter support (AD-17, see `docs/firebase-environments.md`).
///
/// Only the plain Dart `Sentry.init` is used, not `SentryFlutter.init`: the
/// Flutter integrations would install their own error handlers and send
/// reports that skip the consent gate and the AD-15 filter.
class SentrySdkApi implements SentryApi {
  /// Creates the adapter.
  const new();

  @override
  Future<void> start({required String dsn, required String environment}) =>
      Sentry.init((options) {
        options
          ..dsn = dsn
          ..environment = environment
          ..sendDefaultPii = false
          ..maxBreadcrumbs = 0
          ..beforeSend = scrubSentryEvent;
      });

  @override
  Future<void> stop() => Sentry.close();

  @override
  Future<void> capture(
    Object error,
    StackTrace stack, {
    required bool fatal,
  }) async {
    await Sentry.captureException(
      error,
      stackTrace: stack,
      withScope: (scope) {
        scope.level = fatal ? SentryLevel.fatal : SentryLevel.error;
      },
    );
  }
}

/// Drops every event that did not come through the sink, shows the
/// original error type instead of `ScrubbedError`, and removes the page
/// address the web SDK fills in (an invite link `/join/<code>` holds a
/// secret code): the request keeps only its `User-Agent` (browser and OS),
/// and the transaction (the page path) loses the code.
/// Used as Sentry `beforeSend`.
SentryEvent? scrubSentryEvent(SentryEvent event, Hint hint) {
  final error = event.throwable;
  if (error is! ScrubbedError) return null;
  final userAgent = event.request?.headers['User-Agent'];
  event
    ..request = userAgent == null
        ? null
        : SentryRequest(headers: {'User-Agent': userAgent})
    ..transaction = event.transaction?.replaceAll(
      RegExp('/join/[^/?#]*'),
      '/join',
    );
  for (final exception in event.exceptions ?? const <SentryException>[]) {
    exception
      ..type = error.typeName
      ..value = null;
  }
  return event;
}

/// [ErrorSink] that sends reports to Sentry (web).
///
/// The SDK starts only when collection is enabled, so before consent nothing
/// is loaded or sent. The reporter scrubs reports before they get here
/// (AD-15).
class SentryErrorSink implements SwitchableErrorSink {
  /// Creates a sink for the Sentry project `dsn`, tagged with `environment`.
  new({
    required this._dsn,
    required this._environment,
    this._api = const SentrySdkApi(),
  });

  final String _dsn;
  final String _environment;
  final SentryApi _api;
  bool _started = false;

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    if (enabled == _started) return;
    if (enabled) {
      await _api.start(dsn: _dsn, environment: _environment);
      _started = true;
    } else {
      _started = false;
      await _api.stop();
    }
  }

  @override
  Future<void> send(
    Object error,
    StackTrace stack, {
    required bool fatal,
    String? reason,
  }) async {
    if (!_started) return;
    await _api.capture(error, stack, fatal: fatal);
  }
}
