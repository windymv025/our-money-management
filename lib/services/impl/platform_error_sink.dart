import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:our_money/app/flavor.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/consent_gated_error_reporter.dart';
import 'package:our_money/services/impl/crashlytics_error_sink.dart';
import 'package:our_money/services/impl/sentry_error_sink.dart';

/// The `--dart-define=SENTRY_DSN=…` value used by web builds.
const String _sentryDsnDefine = String.fromEnvironment('SENTRY_DSN');

void _warn(String message) =>
    developer.log(message, name: 'our_money', level: 900);

/// Returns the real [ErrorSink] of this platform (AD-17).
///
/// Android uses Crashlytics. Web uses Sentry, because Crashlytics has no
/// Flutter web support; without a [sentryDsn] the web build drops reports
/// and logs a warning.
ErrorSink createPlatformErrorSink({
  required Flavor flavor,
  bool isWeb = kIsWeb,
  String sentryDsn = _sentryDsnDefine,
  void Function(String message) warn = _warn,
}) {
  if (!isWeb) return CrashlyticsErrorSink();
  final dsn = sentryDsn.trim();
  if (dsn.isEmpty) {
    warn('No SENTRY_DSN: error reports are not sent from this web build.');
    return const NoopErrorSink();
  }
  return SentryErrorSink(dsn: dsn, environment: flavor.name);
}
