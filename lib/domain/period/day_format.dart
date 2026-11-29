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
