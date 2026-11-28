import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/consent_gated_error_reporter.dart';
import 'package:our_money/services/impl/report_scrubber.dart';

import '../support/fake_error_reporter.dart';

class _ThrowingSink implements ErrorSink {
  @override
  Future<void> send(
    Object error,
    StackTrace stack, {
    required bool fatal,
    String? reason,
  }) async {
    throw StateError('sink down');
  }
}

class _SwitchableSink extends RecordingErrorSink
    implements SwitchableErrorSink {
  new({this.failSwitch = false});

  final bool failSwitch;
  final List<bool> switches = [];

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    if (failSwitch) throw StateError('switch failed');
    switches.add(enabled);
  }
}

void main() {
  group('ConsentGatedErrorReporter', () {
    late RecordingErrorSink sink;
    late List<Object> localErrors;
    late ConsentGatedErrorReporter reporter;

    setUp(() {
      sink = RecordingErrorSink();
      localErrors = [];
      reporter = ConsentGatedErrorReporter(
        sink: sink,
        localLog: (error, stack, {required fatal}) => localErrors.add(error),
      );
    });

    test('starts with collection disabled', () {
      expect(reporter.isCollectionEnabled, isFalse);
    });

    test('logs locally but does not send before consent', () async {
      await reporter.recordError(StateError('boom'), StackTrace.current);

      expect(localErrors, hasLength(1));
      expect(sink.sent, isEmpty);
    });

    test('sends after setCollectionEnabled(true)', () async {
      await reporter.setCollectionEnabled(enabled: true);
      await reporter.recordError(
        StateError('boom'),
        StackTrace.current,
        fatal: true,
        reason: 'test',
      );

      expect(reporter.isCollectionEnabled, isTrue);
      expect(sink.sent, hasLength(1));
      expect(sink.sent.single.fatal, isTrue);
    });

    test('the sink only gets the error type and stack (AD-15)', () async {
      final stack = StackTrace.current;
      await reporter.setCollectionEnabled(enabled: true);
      await reporter.recordError(
        StateError('Số dư 20.000 ₫ của Ví Mẹ'),
        stack,
        reason: 'while showing Ví Mẹ',
      );

      final sent = sink.sent.single;
      expect(sent.error, const ScrubbedError('StateError'));
      expect(sent.error.toString(), 'StateError');
      expect(sent.stack, same(stack));
      expect(sent.reason, isNull);
    });

    test('logs the full error on the device only', () async {
      final error = StateError('Số dư 20.000 ₫ của Ví Mẹ');
      await reporter.recordError(error, StackTrace.current);

      expect(localErrors.single, same(error));
    });

    test('switches the SDK of a switchable sink with the flag', () async {
      final switchable = _SwitchableSink();
      final gated = ConsentGatedErrorReporter(
        sink: switchable,
        localLog: (error, stack, {required fatal}) => localErrors.add(error),
      );

      await gated.setCollectionEnabled(enabled: true);
      await gated.setCollectionEnabled(enabled: false);

      expect(switchable.switches, [true, false]);
      expect(gated.isCollectionEnabled, isFalse);
    });

    test('never throws when the SDK switch fails', () async {
      final gated = ConsentGatedErrorReporter(
        sink: _SwitchableSink(failSwitch: true),
        localLog: (error, stack, {required fatal}) => localErrors.add(error),
      );

      await expectLater(gated.setCollectionEnabled(enabled: true), completes);
      expect(gated.isCollectionEnabled, isTrue);
      expect(localErrors.single, isA<StateError>());
    });

    test('stops sending after collection is disabled again', () async {
      await reporter.setCollectionEnabled(enabled: true);
      await reporter.setCollectionEnabled(enabled: false);
      await reporter.recordError(StateError('boom'), StackTrace.current);

      expect(sink.sent, isEmpty);
    });

    test('never throws when the sink fails', () async {
      final failing = ConsentGatedErrorReporter(
        sink: _ThrowingSink(),
        localLog: (error, stack, {required fatal}) => localErrors.add(error),
      );
      await failing.setCollectionEnabled(enabled: true);

      await expectLater(
        failing.recordError(StateError('boom'), StackTrace.current),
        completes,
      );
      expect(localErrors, hasLength(2));
    });

    test('never throws when the local log fails', () async {
      final failing = ConsentGatedErrorReporter(
        sink: sink,
        localLog: (error, stack, {required fatal}) => throw StateError('log'),
      );

      await expectLater(
        failing.recordError(StateError('boom'), StackTrace.current),
        completes,
      );
    });
  });

  test('NoopErrorSink accepts reports', () async {
    await expectLater(
      const NoopErrorSink().send(
        StateError('x'),
        StackTrace.current,
        fatal: false,
      ),
      completes,
    );
  });
}
