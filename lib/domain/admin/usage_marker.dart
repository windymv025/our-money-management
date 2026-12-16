/// A platform a usage marker names (Story 18.4, AD-34).
enum UsagePlatform {
  /// The Android app.
  android('android'),

  /// The web app.
  web('web'),

  /// The iOS app.
  ios('ios');

  new(this.wireName);

  /// The value written in `activity/{YYYY-MM}.platforms`.
  final String wireName;
}

/// Vietnam is UTC+7 all year, with no daylight saving.
const Duration vietnamOffset = Duration(hours: 7);

/// How many marker writes one user makes in one day, at most: one for the day
/// of use and one for the day of recording.
const int maxUsageMarkerWritesPerDay = 2;

/// The Vietnam calendar day of [instant], `YYYY-MM-DD`, whatever time zone
/// the device is in (spine AD-34).
String vietnamDay(DateTime instant) {
  final shifted = instant.toUtc().add(vietnamOffset);
  final month = shifted.month.toString().padLeft(2, '0');
  final day = shifted.day.toString().padLeft(2, '0');
  return '${shifted.year.toString().padLeft(4, '0')}-$month-$day';
}

/// The month of [day] (`YYYY-MM-DD`): `YYYY-MM`, the ID of the activity
/// document.
String usageMonthOf(String day) => day.substring(0, 7);

/// The day of the month of [day] (`YYYY-MM-DD`), 1 to 31.
int usageDayNumberOf(String day) => int.parse(day.substring(8, 10));

/// What the recorder knows about one user on this device.
class UsageMarkerState {
  /// Creates the state.
  const new({
    this.lastActiveDay,
    this.lastRecordedDay,
    this.writesDay,
    this.writesOnDay = 0,
  });

  /// The nothing-written state.
  static const UsageMarkerState empty = UsageMarkerState();

  /// The last Vietnam day the "used the app" marker was written for.
  final String? lastActiveDay;

  /// The last Vietnam day the "recorded something" marker was written for.
  final String? lastRecordedDay;

  /// The day [writesOnDay] counts.
  final String? writesDay;

  /// How many marker writes were made on [writesDay].
  final int writesOnDay;

  /// How many marker writes were made on [day].
  int writesOn(String day) => writesDay == day ? writesOnDay : 0;

  /// This state after a "used the app" write for [day].
  UsageMarkerState afterActive(String day) => UsageMarkerState(
    lastActiveDay: day,
    lastRecordedDay: lastRecordedDay,
    writesDay: day,
    writesOnDay: writesOn(day) + 1,
  );

  /// This state after a "recorded something" write for [day].
  UsageMarkerState afterRecorded(String day) => UsageMarkerState(
    lastActiveDay: lastActiveDay,
    lastRecordedDay: day,
    writesDay: day,
    writesOnDay: writesOn(day) + 1,
  );
}

/// Whether the app writes the "used the app" marker now (Story 18.4, AD-34):
/// Remote Config `usage_markers_enabled` is on, someone is signed in, and the
/// Vietnam [today] is not the day already written on this device
/// ([lastActiveDay]).
bool shouldWriteUsageMarker({
  required bool enabled,
  required bool signedIn,
  required String today,
  required String? lastActiveDay,
}) => enabled && signedIn && today != lastActiveDay;

/// Whether the app writes the "recorded something" marker for [today]: the
/// same conditions, the day is not the one already written for recording
/// ([lastRecordedDay]), and the user has not used up the
/// [maxUsageMarkerWritesPerDay] writes of the day ([writesToday]).
bool shouldWriteRecordedMarker({
  required bool enabled,
  required bool signedIn,
  required String today,
  required String? lastRecordedDay,
  required int writesToday,
}) =>
    enabled &&
    signedIn &&
    today != lastRecordedDay &&
    writesToday < maxUsageMarkerWritesPerDay;
