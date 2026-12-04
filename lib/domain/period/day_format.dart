import 'package:intl/intl.dart';
import 'package:our_money/domain/settings/user_settings.dart';

/// The calendar day [year]-[month]-[day] as the user reads it in
/// [language] (FR-45): `24/11/2026` in Vietnamese, `Nov 24, 2026` in
/// English. No time of day.
///
/// Only the `en_US` date symbols are used, which `intl` has without
/// `initializeDateFormatting` (the Vietnamese pattern has digits only).
String formatDay(int year, int month, int day, AppLanguage language) {
  final date = DateTime.utc(year, month, day);
  return switch (language) {
    AppLanguage.vi => DateFormat('dd/MM/yyyy', 'en_US').format(date),
    AppLanguage.en => DateFormat.yMMMd('en_US').format(date),
  };
}

/// The day [month]-[day] without its year, as the user reads it in
/// [language]: `10/11` in Vietnamese, `Nov 10` in English (the first day of
/// a range whose last day has the year).
String formatDayMonth(int month, int day, AppLanguage language) {
  final date = DateTime.utc(2000, month, day);
  return switch (language) {
    AppLanguage.vi => DateFormat('dd/MM', 'en_US').format(date),
    AppLanguage.en => DateFormat.MMMd('en_US').format(date),
  };
}
