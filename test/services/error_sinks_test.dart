import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/services/impl/consent_gated_error_reporter.dart';
import 'package:our_money/services/impl/crashlytics_error_sink.dart';
import 'package:our_money/services/impl/platform_error_sink.dart';
import 'package:our_money/services/impl/report_scrubber.dart';
import 'package:our_money/services/impl/sentry_error_sink.dart';
import 'package:sentry/sentry.dart';

class _FakeCrashlytics implements CrashlyticsApi {
  final List<bool> switches = [];
  final List<String> calls = [];
  final List<(Object, StackTrace, bool)> reports = [];

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    switches.add(enabled);
    calls.add(enabled ? 'enable' : 'disable');
  }

  @override
  Future<void> deleteUnsentReports() async {
    calls.add('delete');
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    required bool fatal,
  }) async {
    reports.add((error, stack, fatal));
  }
}

class _FakeSentry implements SentryApi {
  final List<String> calls = [];
  final List<(Object, StackTrace, bool)> reports = [];

  @override
  Future<void> start({required String dsn, required String environment}) async {
    calls.add('start $dsn $environment');
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }

  @override
  Future<void> capture(
    Object error,
    StackTrace stack, {
    required bool fatal,
  }) async {
    reports.add((error, stack, fatal));
  }
}

void main() {
  group('CrashlyticsErrorSink', () {
    test('switches Crashlytics collection', () async {
      final api = _FakeCrashlytics();
      final sink = CrashlyticsErrorSink(api: api);

      await sink.setCollectionEnabled(enabled: true);
      await sink.setCollectionEnabled(enabled: false);

      expect(api.switches, [true, false]);
    });

    test('deletes reports cached before consent, before enabling and when '
        'disabling', () async {
      final api = _FakeCrashlytics();
      final sink = CrashlyticsErrorSink(api: api);

      await sink.setCollectionEnabled(enabled: true);
      expect(api.calls, ['delete', 'enable']);

      api.calls.clear();
      await sink.setCollectionEnabled(enabled: false);
      expect(api.calls, ['disable', 'delete']);
    });

    test('records the error, stack and fatal flag', () async {
      final api = _FakeCrashlytics();
      final stack = StackTrace.current;

      await CrashlyticsErrorSink(api: api).send(
        const ScrubbedError('StateError'),
        stack,
        fatal: true,
        reason: 'ignored',
      );

      final (error, sentStack, fatal) = api.reports.single;
      expect(error, const ScrubbedError('StateError'));
      expect(sentStack, same(stack));
      expect(fatal, isTrue);
    });

    test('behind the reporter: nothing before consent, then type and stack '
        'only', () async {
      final api = _FakeCrashlytics();
      final reporter = ConsentGatedErrorReporter(
        sink: CrashlyticsErrorSink(api: api),
        localLog: (error, stack, {required fatal}) {},
      );

      await reporter.recordError(StateError('Ví Mẹ'), StackTrace.current);
      expect(api.reports, isEmpty);
      expect(api.switches, isEmpty);

      await reporter.setCollectionEnabled(enabled: true);
      await reporter.recordError(
        StateError('Số dư 20.000 ₫ của Ví Mẹ'),
        StackTrace.current,
      );

      expect(api.switches, [true]);
      final (error, _, fatal) = api.reports.single;
      expect(error.toString(), 'StateError');
      expect(fatal, isFalse);
    });
  });

  group('SentryErrorSink', () {
    test('starts the SDK only when collection is enabled', () async {
      final api = _FakeSentry();
      final sink = SentryErrorSink(
        dsn: 'https://k@o.example/1',
        environment: 'dev',
        api: api,
      );

      await sink.send(
        const ScrubbedError('StateError'),
        StackTrace.current,
        fatal: false,
      );
      expect(api.calls, isEmpty);
      expect(api.reports, isEmpty);

      await sink.setCollectionEnabled(enabled: true);
      await sink.setCollectionEnabled(enabled: true);
      await sink.send(
        const ScrubbedError('StateError'),
        StackTrace.current,
        fatal: true,
      );

      expect(api.calls, ['start https://k@o.example/1 dev']);
      expect(api.reports.single.$1, const ScrubbedError('StateError'));
      expect(api.reports.single.$3, isTrue);
    });

    test(
      'stops the SDK and sends nothing after collection is disabled',
      () async {
        final api = _FakeSentry();
        final sink = SentryErrorSink(dsn: 'dsn', environment: 'prod', api: api);

        await sink.setCollectionEnabled(enabled: false);
        expect(api.calls, isEmpty);

        await sink.setCollectionEnabled(enabled: true);
        await sink.setCollectionEnabled(enabled: false);
        await sink.send(
          const ScrubbedError('StateError'),
          StackTrace.current,
          fatal: false,
        );

        expect(api.calls, ['start dsn prod', 'stop']);
        expect(api.reports, isEmpty);
      },
    );
  });

  group('scrubSentryEvent', () {
    test('drops events that did not come through the sink', () {
      final event = SentryEvent(throwable: StateError('Ví Mẹ'));

      expect(scrubSentryEvent(event, Hint()), isNull);
      expect(scrubSentryEvent(SentryEvent(), Hint()), isNull);
    });

    test('shows the original type and no value', () {
      final event = SentryEvent(
        throwable: const ScrubbedError('StateError'),
        exceptions: [
          SentryException(type: 'ScrubbedError', value: 'StateError'),
        ],
      );

      final result = scrubSentryEvent(event, Hint());

      expect(result, isNotNull);
      expect(result!.exceptions!.single.type, 'StateError');
      expect(result.exceptions!.single.value, isNull);
    });

    test('removes the page address, so an invite code never leaves, and '
        'keeps the User-Agent', () {
      const code = 'ABCDEFGH23456789JKMNPQRSTVWX';
      final event = SentryEvent(
        throwable: const ScrubbedError('RedeemInviteFailedError'),
        request: SentryRequest(
          url: 'https://ourmoney.example/join/$code',
          queryString: 'c=$code',
          fragment: code,
          headers: {'User-Agent': 'Mozilla/5.0 Safari'},
        ),
        transaction: '/join/$code',
      );

      final result = scrubSentryEvent(event, Hint());

      expect(result, isNotNull);
      expect(result!.request!.url, isNull);
      expect(result.request!.headers, {'User-Agent': 'Mozilla/5.0 Safari'});
      expect(result.transaction, '/join');
      expect(result.toJson().toString(), isNot(contains(code)));
    });

    test('drops a request without a User-Agent and keeps other page '
        'paths', () {
      final event = SentryEvent(
        throwable: const ScrubbedError('StateError'),
        request: SentryRequest(url: 'https://ourmoney.example/settings'),
        transaction: '/settings',
      );

      final result = scrubSentryEvent(event, Hint());

      expect(result!.request, isNull);
      expect(result.transaction, '/settings');
    });
  });

  group('createPlatformErrorSink', () {
    test('uses Crashlytics on Android', () {
      expect(
        createPlatformErrorSink(flavor: Flavor.dev, isWeb: false),
        isA<CrashlyticsErrorSink>(),
      );
    });

    test('uses Sentry on web when a DSN is given', () {
      expect(
        createPlatformErrorSink(
          flavor: Flavor.prod,
          isWeb: true,
          sentryDsn: ' https://k@o.example/1 ',
        ),
        isA<SentryErrorSink>(),
      );
    });

    test('drops reports on web without a DSN and warns', () {
      final warnings = <String>[];

      final sink = createPlatformErrorSink(
        flavor: Flavor.dev,
        isWeb: true,
        sentryDsn: '   ',
        warn: warnings.add,
      );

      expect(sink, isA<NoopErrorSink>());
      expect(warnings.single, contains('SENTRY_DSN'));
    });
  });
}
