import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/admin/admin_stats.dart';

void main() {
  Map<String, Object?> day(String name, {int dau = 0}) => {
    'day': name,
    'users_total': 120,
    'households_total': 40,
    'signups': 3,
    'dau': dau,
    'wau': 30,
    'mau': 60,
    'stickiness': 0.25,
    'recorders_dau': 7,
    'frequency_buckets': {'d1': 1, 'd2_7': 2, 'd8_20': 3, 'd21_plus': 4},
    'recording_buckets': {'d1': 5, 'd2_7': 6, 'd8_20': 0, 'd21_plus': 0},
    'platforms': {'android': 10, 'web': 20, 'ios': 1},
    'premium_by_source': {'store': 2, 'grant': 3, 'promo': 4},
  };

  test('reads every figure of a day', () {
    final stats = AdminStats.fromMap({
      'days': [day('2026-12-15', dau: 15)],
    });

    final latest = stats.latest!;
    expect(latest.day, '2026-12-15');
    expect(latest.usersTotal, 120);
    expect(latest.householdsTotal, 40);
    expect(latest.signups, 3);
    expect(latest.dau, 15);
    expect(latest.wau, 30);
    expect(latest.mau, 60);
    expect(latest.stickiness, 0.25);
    expect(latest.recordersDau, 7);
    expect(latest.frequencyBuckets.values, [1, 2, 3, 4]);
    expect(latest.recordingBuckets.values, [5, 6, 0, 0]);
    expect(latest.androidUsers, 10);
    expect(latest.webUsers, 20);
    expect(latest.iosUsers, 1);
    expect(latest.premiumStore, 2);
    expect(latest.premiumGrant, 3);
    expect(latest.premiumPromo, 4);
  });

  test('sorts the days, oldest first', () {
    final stats = AdminStats.fromMap({
      'days': [day('2026-12-15'), day('2026-12-13'), day('2026-12-14')],
    });

    expect(stats.days.map((d) => d.day), [
      '2026-12-13',
      '2026-12-14',
      '2026-12-15',
    ]);
    expect(stats.latest!.day, '2026-12-15');
  });

  test('leaves out an entry with no valid day and tolerates wrong values', () {
    final stats = AdminStats.fromMap(const {
      'days': [
        'text',
        {'day': 'yesterday'},
        {'day': '2026-12-15', 'dau': -4, 'wau': 'x', 'platforms': 5},
      ],
    });

    expect(stats.days, hasLength(1));
    expect(stats.latest!.dau, 0);
    expect(stats.latest!.wau, 0);
    expect(stats.latest!.androidUsers, 0);
    expect(stats.latest!.frequencyBuckets, const AdminBuckets());
  });

  test('no days, or a wrong answer, is empty', () {
    expect(AdminStats.fromMap(const {'days': <Object?>[]}).isEmpty, isTrue);
    expect(AdminStats.fromMap(null).isEmpty, isTrue);
    expect(AdminStats.fromMap(const {'days': 5}).latest, isNull);
  });
}
