import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/report_scrubber.dart';

import '../support/fake_error_reporter.dart';

class _CustomError implements Exception {
  @override
  String toString() => 'Ví Mẹ: 20.000 ₫';
}

class _SwitchableSink extends RecordingErrorSink
    implements SwitchableErrorSink {
  final List<bool> switches = [];

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    switches.add(enabled);
  }
}

void main() {
  group('scrubError', () {
    test('keeps only the type name of the error', () {
      final scrubbed = scrubError(StateError('Số dư 20.000 ₫ của Ví Mẹ'));

      expect(scrubbed.typeName, 'StateError');
      expect(scrubbed.toString(), 'StateError');
      expect(scrubbed.toString(), isNot(contains('Ví Mẹ')));
    });

    test('ignores a custom toString', () {
      final scrubbed = scrubError(_CustomError());

      expect(scrubbed.toString(), '_CustomError');
    });

    test('works for non-Error objects', () {
      expect(scrubError('20.000 ₫').typeName, 'String');
      expect(scrubError(42).typeName, 'int');
    });

    test('returns an already scrubbed error unchanged', () {
      const scrubbed = ScrubbedError('StateError');

      expect(scrubError(scrubbed), same(scrubbed));
    });

    test('scrubbed errors compare by type name', () {
      expect(const ScrubbedError('StateError'), scrubError(StateError('a')));
      expect(
        const ScrubbedError('StateError').hashCode,
        scrubError(StateError('b')).hashCode,
      );
    });
  });

  group('guest entities (Story 15.4)', () {
    final guest = EventGuest(
      id: 'g1',
      eventId: 'e1',
      name: 'Nguyễn Văn An',
      relation: 'Bạn chú rể',
      gift: const Money(500000, 'VND'),
      giftInKind: '1 bộ chén',
      note: 'Đi cùng vợ',
      editedAt: DateTime.utc(2026),
    );

    test('a guest never shows its name, relation, note or gift in a '
        'string', () {
      final text = '$guest';
      for (final secret in ['Nguyễn', 'chú rể', 'chén', 'vợ', '500']) {
        expect(text, isNot(contains(secret)));
      }
    });

    test('an error that carries a guest scrubs to its type name only', () {
      final scrubbed = scrubError(
        StateError(
          'Khách mời ${guest.name} (${guest.relation}) mừng 500.000 ₫',
        ),
      );

      expect(scrubbed.toString(), 'StateError');
    });

    test('the sink drops the guest from the message and the reason', () async {
      final inner = RecordingErrorSink();
      await ScrubbingErrorSink(inner).send(
        StateError('${guest.name} ${guest.note}'),
        StackTrace.current,
        fatal: false,
        reason: 'saving ${guest.name}',
      );

      final sent = inner.sent.single;
      expect(sent.error.toString(), 'StateError');
      expect(sent.reason, isNull);
    });
  });

  group('ScrubbingErrorSink', () {
    test('passes the type and the same stack, without message or reason', () {
      final inner = RecordingErrorSink();
      final sink = ScrubbingErrorSink(inner);
      final stack = StackTrace.current;

      return sink
          .send(
            StateError('Số dư 20.000 ₫ của Ví Mẹ'),
            stack,
            fatal: true,
            reason: 'while showing Ví Mẹ',
          )
          .then((_) {
            final sent = inner.sent.single;
            expect(sent.error, const ScrubbedError('StateError'));
            expect(sent.error.toString(), isNot(contains('20.000')));
            expect(sent.stack, same(stack));
            expect(sent.fatal, isTrue);
            expect(sent.reason, isNull);
          });
    });

    test('forwards the collection switch to a switchable sink', () async {
      final inner = _SwitchableSink();
      final sink = ScrubbingErrorSink(inner);

      await sink.setCollectionEnabled(enabled: true);
      await sink.setCollectionEnabled(enabled: false);

      expect(inner.switches, [true, false]);
    });

    test('ignores the collection switch for a plain sink', () async {
      final sink = ScrubbingErrorSink(RecordingErrorSink());

      await expectLater(sink.setCollectionEnabled(enabled: true), completes);
    });
  });
}
