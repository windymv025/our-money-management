import 'dart:async';
import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/bootstrap.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';
import 'package:our_money/services/impl/consent_gated_error_reporter.dart';

import '../support/fake_error_reporter.dart';

FlutterErrorDetails _details(Object error) => FlutterErrorDetails(
  exception: error,
  stack: StackTrace.current,
  library: 'bootstrap_test',
  context: ErrorDescription('while testing'),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FlutterExceptionHandler? originalFlutterOnError;
  late ErrorCallback? originalPlatformOnError;

  setUp(() {
    originalFlutterOnError = FlutterError.onError;
    originalPlatformOnError = PlatformDispatcher.instance.onError;
  });

  tearDown(() {
    FlutterError.onError = originalFlutterOnError;
    PlatformDispatcher.instance.onError = originalPlatformOnError;
  });

  testWidgets('bootstrap wires the error handlers and the providers', (
    tester,
  ) async {
    final reporter = RecordingErrorReporter();
    // Restored inside the test: the test binding checks FlutterError.onError
    // before tearDown runs.
    final flutterOnError = FlutterError.onError;
    final platformOnError = PlatformDispatcher.instance.onError;
    try {
      bootstrap(Flavor.dev, reporter: reporter);
      await tester.pumpAndSettle();

      expect(find.byType(SplashScreen), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SplashScreen)),
      );
      expect(container.read(flavorProvider), Flavor.dev);
      expect(container.read(errorReporterProvider), same(reporter));

      final flutterError = StateError('flutter');
      FlutterError.onError!(_details(flutterError));
      final platformError = StateError('platform');
      final handled = PlatformDispatcher.instance.onError!(
        platformError,
        StackTrace.current,
      );

      expect(handled, isTrue);
      expect(
        reporter.recorded.map((r) => r.error),
        containsAll(<Object>[flutterError, platformError]),
      );
    } finally {
      FlutterError.onError = flutterOnError;
      PlatformDispatcher.instance.onError = platformOnError;
    }
  });

  group('installErrorHandlers', () {
    test('routes Flutter framework errors to the reporter', () {
      final reporter = RecordingErrorReporter();
      installErrorHandlers(reporter);
      final error = StateError('build failed');

      FlutterError.onError!(_details(error));

      expect(reporter.recorded.single.error, same(error));
      expect(reporter.recorded.single.fatal, isFalse);
      expect(reporter.recorded.single.reason, contains('while testing'));
    });

    test('routes PlatformDispatcher errors to the reporter as handled', () {
      final reporter = RecordingErrorReporter();
      installErrorHandlers(reporter);
      final error = StateError('platform');

      final handled = PlatformDispatcher.instance.onError!(
        error,
        StackTrace.current,
      );

      expect(handled, isTrue);
      expect(reporter.recorded.single.error, same(error));
      expect(reporter.recorded.single.fatal, isTrue);
    });
  });

  test('zoneErrorHandler reports uncaught zone errors', () async {
    final reporter = RecordingErrorReporter();
    final done = Completer<void>();

    runZonedGuarded(() {
      scheduleMicrotask(() => throw StateError('zone'));
      scheduleMicrotask(done.complete);
    }, zoneErrorHandler(reporter));
    await done.future;

    expect(reporter.recorded.single.error, isA<StateError>());
    expect(reporter.recorded.single.fatal, isTrue);
  });

  test('before consent, errors from all three sources stay on the device '
      'and the app keeps running', () async {
    final sink = RecordingErrorSink();
    final local = <Object>[];
    final reporter = ConsentGatedErrorReporter(
      sink: sink,
      localLog: (error, stack, {required fatal}) => local.add(error),
    );
    installErrorHandlers(reporter);

    FlutterError.onError!(_details(StateError('flutter')));
    PlatformDispatcher.instance.onError!(
      StateError('platform'),
      StackTrace.current,
    );
    final done = Completer<void>();
    runZonedGuarded(() {
      scheduleMicrotask(() => throw StateError('zone'));
      scheduleMicrotask(done.complete);
    }, zoneErrorHandler(reporter));
    await done.future;
    await pumpEventQueue();

    expect(local, hasLength(3));
    expect(sink.sent, isEmpty);
  });
}
