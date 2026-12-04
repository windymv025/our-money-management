import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

/// [range] as the main button of the export sheet says it: "05/11 –
/// 04/12/2026" ("Nov 5 – Dec 4, 2026") when both days are in one year,
/// otherwise both days in full ("20/12/2025 – 19/01/2026"); "Toàn bộ dữ
/// liệu" for every day (`null`).
String exportRangeText(
  AppLocalizations l10n,
  AppLanguage language,
  DayRange? range,
) {
  if (range == null) return l10n.exportRangeAll;
  final first = range.first;
  final last = range.last;
  return l10n.homePeriodRange(
    first.year == last.year
        ? formatDayMonth(first.month, first.day, language)
        : formatDay(first.year, first.month, first.day, language),
    formatDay(last.year, last.month, last.day, language),
  );
}
