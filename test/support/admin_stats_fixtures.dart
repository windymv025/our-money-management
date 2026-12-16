import 'package:our_money/domain/admin/admin_stats.dart';

/// 30 days of sample stats ending on 2026-12-15, the last day with the
/// figures the S56 tests and the automation test look for. Plain numbers, no
/// real data.
AdminStats sampleAdminStats() {
  String two(int value) => value.toString().padLeft(2, '0');
  final days = <AdminStatsDay>[];
  for (var i = 0; i < 30; i++) {
    final date = DateTime.utc(2026, 11, 16).add(Duration(days: i));
    final last = i == 29;
    days.add(
      AdminStatsDay(
        day: '${date.year}-${two(date.month)}-${two(date.day)}',
        usersTotal: last ? 1234 : 1000 + i,
        householdsTotal: last ? 410 : 400,
        signups: last ? 6 : i % 5,
        dau: last ? 87 : 50,
        wau: last ? 210 : 150,
        mau: last ? 348 : 300,
        stickiness: last ? 0.25 : 0.2,
        recordersDau: last ? 41 : 30,
        frequencyBuckets: const AdminBuckets(
          oneDay: 120,
          twoToSeven: 98,
          eightToTwenty: 80,
          twentyOnePlus: 50,
        ),
        recordingBuckets: const AdminBuckets(
          oneDay: 70,
          twoToSeven: 60,
          eightToTwenty: 40,
          twentyOnePlus: 15,
        ),
        androidUsers: 250,
        webUsers: 90,
        iosUsers: 8,
        premiumStore: 12,
        premiumGrant: 5,
        premiumPromo: 9,
      ),
    );
  }
  return AdminStats(days);
}
