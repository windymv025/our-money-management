import 'dart:async';
import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/consent_gated_error_reporter.dart';

/// Starts the app for [flavor].
///
/// Every uncaught error (Flutter framework, `PlatformDispatcher`, zone) goes
/// to one [ErrorReporter]. Sending reports out of the device stays off until
/// consent (AD-17).
void bootstrap(Flavor flavor, {ErrorReporter? reporter}) {
  final errorReporter =
      reporter ?? ConsentGatedErrorReporter(sink: const NoopErrorSink());

  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    installErrorHandlers(errorReporter);
    runApp(
      ProviderScope(
        overrides: [
          flavorProvider.overrideWithValue(flavor),
          errorReporterProvider.overrideWithValue(errorReporter),
        ],
        child: const OurMoneyApp(),
      ),
    );
  }, zoneErrorHandler(errorReporter));
}

/// Routes Flutter framework errors and `PlatformDispatcher` errors to
/// [reporter].
void installErrorHandlers(ErrorReporter reporter) {
  FlutterError.onError = flutterErrorHandler(reporter);
  PlatformDispatcher.instance.onError = platformErrorHandler(reporter);
}

/// Handler for [FlutterError.onError]: prints the error as Flutter does by
/// default, then reports it.
FlutterExceptionHandler flutterErrorHandler(ErrorReporter reporter) {
  return (details) {
    FlutterError.presentError(details);
    unawaited(
      reporter.recordError(
        details.exception,
        details.stack ?? StackTrace.empty,
        reason: details.context?.toDescription(),
      ),
    );
  };
}

/// Handler for [PlatformDispatcher.onError]. Returns `true` so the engine
/// treats the error as handled.
ErrorCallback platformErrorHandler(ErrorReporter reporter) {
  return (error, stack) {
    unawaited(reporter.recordError(error, stack, fatal: true));
    return true;
  };
}

/// Handler for errors that escape the root zone.
void Function(Object, StackTrace) zoneErrorHandler(ErrorReporter reporter) {
  return (error, stack) {
    unawaited(reporter.recordError(error, stack, fatal: true));
  };
}
