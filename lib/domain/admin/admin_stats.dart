import 'package:meta/meta.dart';

/// Four buckets of a day count (Story 18.4): 1 day, 2 to 7, 8 to 20, and 21
/// or more. Zero days is in none.
@immutable
class AdminBuckets {
  /// Creates the buckets.
  const new({
    this.oneDay = 0,
    this.twoToSeven = 0,
    this.eightToTwenty = 0,
    this.twentyOnePlus = 0,
  });

  /// Reads the map `adminGetStats` returns; a missing or wrong value is 0.
  factory fromMap(Object? map) {
    final data = map is Map ? map : const <Object?, Object?>{};
    return AdminBuckets(
      oneDay: _count(data['d1']),
      twoToSeven: _count(data['d2_7']),
      eightToTwenty: _count(data['d8_20']),
      twentyOnePlus: _count(data['d21_plus']),
    );
  }

  /// Users with 1 day.
  final int oneDay;

  /// Users with 2 to 7 days.
  final int twoToSeven;

  /// Users with 8 to 20 days.
  final int eightToTwenty;

  /// Users with 21 or more days.
  final int twentyOnePlus;

  /// The four counts, in order.
  List<int> get values => [oneDay, twoToSeven, eightToTwenty, twentyOnePlus];

  /// The sum of the four counts.
  int get total => oneDay + twoToSeven + eightToTwenty + twentyOnePlus;

  @override
  bool operator ==(Object other) =>
      other is AdminBuckets &&
      other.oneDay == oneDay &&
      other.twoToSeven == twoToSeven &&
      other.eightToTwenty == eightToTwenty &&
      other.twentyOnePlus == twentyOnePlus;

  @override
  int get hashCode =>
      Object.hash(oneDay, twoToSeven, eightToTwenty, twentyOnePlus);
}

/// The stats of one day (`admin_stats_daily/{day}`, Story 18.4, AD-34).
@immutable
class AdminStatsDay {
  /// Creates the day.
  const new({
    required this.day,
    this.usersTotal = 0,
    this.householdsTotal = 0,
    this.signups = 0,
    this.dau = 0,
    this.wau = 0,
    this.mau = 0,
    this.stickiness = 0,
    this.recordersDau = 0,
    this.frequencyBuckets = const AdminBuckets(),
    this.recordingBuckets = const AdminBuckets(),
    this.androidUsers = 0,
    this.webUsers = 0,
    this.iosUsers = 0,
    this.premiumStore = 0,
    this.premiumGrant = 0,
    this.premiumPromo = 0,
  });

  /// Reads one entry of the `days` list of `adminGetStats`; `null` when it
  /// has no valid `day`.
  static AdminStatsDay? tryFromMap(Object? map) {
    if (map is! Map) return null;
    final day = map['day'];
    if (day is! String || !dayPattern.hasMatch(day)) return null;
    final platforms = map['platforms'] is Map
        ? map['platforms'] as Map
        : const <Object?, Object?>{};
    final premium = map['premium_by_source'] is Map
        ? map['premium_by_source'] as Map
        : const <Object?, Object?>{};
    final stickiness = map['stickiness'];
    return AdminStatsDay(
      day: day,
      usersTotal: _count(map['users_total']),
      householdsTotal: _count(map['households_total']),
      signups: _count(map['signups']),
      dau: _count(map['dau']),
      wau: _count(map['wau']),
      mau: _count(map['mau']),
      // no-double-check: a stored ratio, not money.
      stickiness: stickiness is num ? stickiness.toDouble() : 0,
      recordersDau: _count(map['recorders_dau']),
      frequencyBuckets: AdminBuckets.fromMap(map['frequency_buckets']),
      recordingBuckets: AdminBuckets.fromMap(map['recording_buckets']),
      androidUsers: _count(platforms['android']),
      webUsers: _count(platforms['web']),
      iosUsers: _count(platforms['ios']),
      premiumStore: _count(premium['store']),
      premiumGrant: _count(premium['grant']),
      premiumPromo: _count(premium['promo']),
    );
  }

  /// `YYYY-MM-DD`.
  static final RegExp dayPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// The Vietnam day the numbers are up to the end of.
  final String day;

  /// Users with an account.
  final int usersTotal;

  /// Households.
  final int householdsTotal;

  /// Users created on [day].
  final int signups;

  /// Users active on [day].
  final int dau;

  /// Users active in the 7 days up to [day].
  final int wau;

  /// Users active in the 30 days up to [day].
  final int mau;

  /// [dau] over [mau], 0 to 1.
  // no-double-check: a 0 to 1 ratio of two user counts, not money.
  final double stickiness;

  /// Users who recorded a transaction on [day].
  final int recordersDau;

  /// Users by the days they used the app in 30 days.
  final AdminBuckets frequencyBuckets;

  /// Users by the days they recorded in 30 days.
  final AdminBuckets recordingBuckets;

  /// Active users on Android.
  final int androidUsers;

  /// Active users on the web.
  final int webUsers;

  /// Active users on iOS.
  final int iosUsers;

  /// Sources in force bought in a store.
  final int premiumStore;

  /// Sources in force given by OurMoney.
  final int premiumGrant;

  /// Sources in force from a promo code.
  final int premiumPromo;
}

/// The answer of `adminGetStats`: the days asked for, oldest first.
@immutable
class AdminStats {
  /// Creates the stats of [days].
  const new(this.days);

  /// Reads the answer of `adminGetStats`; entries that are not valid are
  /// left out, and the days are sorted.
  factory fromMap(Object? map) {
    final list = map is Map && map['days'] is List
        ? map['days'] as List
        : const <Object?>[];
    final days = <AdminStatsDay>[
      for (final entry in list) ?AdminStatsDay.tryFromMap(entry),
    ]..sort((a, b) => a.day.compareTo(b.day));
    return AdminStats(List.unmodifiable(days));
  }

  /// The days, oldest first.
  final List<AdminStatsDay> days;

  /// Whether the job has written no day in the range yet.
  bool get isEmpty => days.isEmpty;

  /// The newest day, or `null` when there is none.
  AdminStatsDay? get latest => days.isEmpty ? null : days.last;
}

// no-double-check: reads a stored count, which may arrive as a double.
int _count(Object? value) => value is num && value >= 0 ? value.toInt() : 0;
