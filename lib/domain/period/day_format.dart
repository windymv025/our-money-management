import 'package:intl/intl.dart';
import 'package:meta/meta.dart';
import 'package:our_money/domain/settings/user_settings.dart';

// Formatters are built once per language and reused (riverpod-guide §7).
final Map<AppLanguage, DateFormat> _dayFormats = {};
final Map<AppLanguage, DateFormat> _dayMonthFormats = {};

DateFormat _dayFormatOf(AppLanguage language) =>
    _dayFormats[language] ??= switch (language) {
      AppLanguage.vi => DateFormat('dd/MM/yyyy', 'en_US'),
      AppLanguage.en => DateFormat.yMMMd('en_US'),
    };

DateFormat _dayMonthFormatOf(AppLanguage language) =>
    _dayMonthFormats[language] ??= switch (language) {
      AppLanguage.vi => DateFormat('dd/MM', 'en_US'),
      AppLanguage.en => DateFormat.MMMd('en_US'),
    };

/// The cached full-day format of [language]; two calls give the same object.
@visibleForTesting
DateFormat dayFormatOfForTest(AppLanguage language) => _dayFormatOf(language);

/// The cached day-month format of [language]; two calls give the same object.
@visibleForTesting
DateFormat dayMonthFormatOfForTest(AppLanguage language) =>
    _dayMonthFormatOf(language);

/// The calendar day [year]-[month]-[day] as the user reads it in
/// [language] (FR-45): `24/11/2026` in Vietnamese, `Nov 24, 2026` in
/// English. No time of day.
///
/// Only the `en_US` date symbols are used, which `intl` has without
/// `initializeDateFormatting` (the Vietnamese pattern has digits only).
String formatDay(int year, int month, int day, AppLanguage language) =>
    _dayFormatOf(language).format(DateTime.utc(year, month, day));

/// The day [month]-[day] without its year, as the user reads it in
/// [language]: `10/11` in Vietnamese, `Nov 10` in English (the first day of
/// a range whose last day has the year).
String formatDayMonth(int month, int day, AppLanguage language) =>
    _dayMonthFormatOf(language).format(DateTime.utc(2000, month, day));
