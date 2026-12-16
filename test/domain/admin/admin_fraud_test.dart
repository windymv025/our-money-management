import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/admin/admin_fraud.dart';

void main() {
  test('reads a flag with its counts', () {
    final flag = AdminFraudFlag.fromMap(const {
      'id': 'f1',
      'kind': 'shared_device',
      'uid': 'u1',
      'email': 'lan@example.com',
      'created_at': '2026-12-16T03:00:00.000Z',
      'counts': {'account_count': 3, 'window_days': 30.0, 'bad': 'x'},
    });

    expect(flag.id, 'f1');
    expect(flag.kind, 'shared_device');
    expect(flag.email, 'lan@example.com');
    expect(flag.createdAt, DateTime.utc(2026, 12, 16, 3));
    expect(flag.counts, {'account_count': 3, 'window_days': 30});
    expect(flag.count('account_count'), 3);
    expect(flag.count('missing', 7), 7);
  });

  test('falls back on a malformed flag', () {
    final flag = AdminFraudFlag.fromMap('nope');

    expect(flag.id, '');
    expect(flag.kind, 'unknown');
    expect(flag.email, '');
    expect(flag.createdAt, isNull);
    expect(flag.counts, isEmpty);
  });

  test('reads the list of the answer', () {
    expect(adminFraudFlagsFromMap(null), isEmpty);
    expect(
      adminFraudFlagsFromMap(const {
        'flags': [
          {'id': 'a'},
          {'id': 'b'},
        ],
      }).map((f) => f.id),
      ['a', 'b'],
    );
  });

  test('the resolutions use the wire values of the Command', () {
    expect(AdminFlagResolution.dismissed.wire, 'dismissed');
    expect(AdminFlagResolution.resolved.wire, 'resolved');
  });
}
