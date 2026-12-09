import 'package:meta/meta.dart';

/// The time of day of the daily reminder: a whole hour and minute in the
/// device's time zone.
@immutable
final class ReminderTime {
  /// Creates a time; [hour] is 0 to 23 and [minute] 0 to 59.
  const new({required this.hour, required this.minute})
    : assert(hour >= 0 && hour <= 23, 'hour is 0 to 23'),
      assert(minute >= 0 && minute <= 59, 'minute is 0 to 59');

  /// The time of a new reminder, 20:00.
  static const ReminderTime defaultTime = ReminderTime(hour: 20, minute: 0);

  /// The time of [hour] and [minute], or `null` when either is not a whole
  /// number in range.
  static ReminderTime? tryCreate(Object? hour, Object? minute) {
    if (hour is! int || minute is! int) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return ReminderTime(hour: hour, minute: minute);
  }

  /// The hour, 0 to 23.
  final int hour;

  /// The minute, 0 to 59.
  final int minute;

  @override
  bool operator ==(Object other) =>
      other is ReminderTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// The daily reminder of one user on one device (FR-24, Story 12.2): off by
/// default, at [time] when on.
///
/// On the web (Story 12.3) the device also has a Web Push [pushToken] and its
/// [timeZone], which the server needs to send the reminder at [time].
@immutable
final class ReminderSettings {
  /// Creates the settings.
  const new({
    this.enabled = false,
    this.time = ReminderTime.defaultTime,
    this.pushToken,
    this.timeZone,
    this.announcementsEnabled,
  });

  /// The settings of a device that never turned the reminder on.
  static const ReminderSettings off = ReminderSettings();

  /// Whether the reminder is on.
  final bool enabled;

  /// The time of day of the reminder.
  final ReminderTime time;

  /// The Web Push token of this device, `null` when it has none. Never
  /// logged or reported.
  final String? pushToken;

  /// The IANA time zone of this device (`Asia/Ho_Chi_Minh`), `null` when
  /// unknown.
  final String? timeZone;

  /// Web only (Story 12.9): whether this browser gets the notifications from
  /// OurMoney (`announcements_enabled`). `null` when the device never set it,
  /// which counts as on; it is written only when set.
  final bool? announcementsEnabled;

  /// Whether this browser gets the notifications from OurMoney: on unless
  /// the user turned it off.
  bool get announcementsOn => announcementsEnabled != false;

  /// These settings with the given fields replaced.
  ReminderSettings copyWith({
    bool? enabled,
    ReminderTime? time,
    String? pushToken,
    String? timeZone,
    bool? announcementsEnabled,
  }) => ReminderSettings(
    enabled: enabled ?? this.enabled,
    time: time ?? this.time,
    pushToken: pushToken ?? this.pushToken,
    timeZone: timeZone ?? this.timeZone,
    announcementsEnabled: announcementsEnabled ?? this.announcementsEnabled,
  );

  @override
  bool operator ==(Object other) =>
      other is ReminderSettings &&
      other.enabled == enabled &&
      other.time == time &&
      other.pushToken == pushToken &&
      other.timeZone == timeZone &&
      other.announcementsEnabled == announcementsEnabled;

  @override
  int get hashCode =>
      Object.hash(enabled, time, pushToken, timeZone, announcementsEnabled);

  @override
  String toString() => 'ReminderSettings($enabled, $time)';
}
