import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/sync/firestore_values.dart';

void main() {
  group('microsOf and timestampOfMicros', () {
    test('round-trip exactly, sub-millisecond part included', () {
      for (final micros in [
        0,
        1,
        999,
        1001,
        1767225600000001, // 2026-01-01T00:00:00.000001Z
        1796054509154321,
        1796054509999999,
      ]) {
        expect(microsOf(timestampOfMicros(micros)), micros, reason: '$micros');
      }
    });

    test('read the seconds and nanoseconds of a Timestamp', () {
      expect(microsOf(Timestamp(1796054509, 154321987)), 1796054509154321);
      expect(
        timestampOfMicros(1796054509154321),
        Timestamp(1796054509, 154321000),
      );
    });
  });

  group('dataFromFirestore', () {
    test('turns every Timestamp into a UTC DateTime, nested ones too', () {
      final moment = DateTime.utc(2026, 11, 30, 8, 15, 30, 123);
      final stamp = Timestamp.fromDate(moment);

      final data = dataFromFirestore({
        'id': 't1',
        'amount': 392000,
        'deleted_at': null,
        'edited_at': stamp,
        'tags': ['a', 'b'],
        'nested': {
          'at': stamp,
          'list': [
            stamp,
            {'deeper': stamp},
          ],
        },
      });

      expect(data['id'], 't1');
      expect(data['amount'], 392000);
      expect(data['deleted_at'], isNull);
      expect(data['tags'], ['a', 'b']);
      final edited = data['edited_at']! as DateTime;
      expect(edited, moment);
      expect(edited.isUtc, isTrue);
      final nested = data['nested']! as Map<String, Object?>;
      expect(nested['at'], moment);
      expect((nested['at']! as DateTime).isUtc, isTrue);
      final list = nested['list']! as List<Object?>;
      expect(list[0], moment);
      expect((list[1]! as Map<String, Object?>)['deeper'], moment);
      expect(
        ((list[1]! as Map<String, Object?>)['deeper']! as DateTime).isUtc,
        isTrue,
      );
    });
  });
}
