import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/import_export/export_range_text.dart';

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  final sameYear = DayRange(CalendarDay(2026, 11, 5), CalendarDay(2026, 12, 4));
  final acrossYears = DayRange(
    CalendarDay(2025, 12, 20),
    CalendarDay(2026, 1, 19),
  );

  test('one year: the first day without its year', () {
    expect(exportRangeText(vi, AppLanguage.vi, sameYear), '05/11 – 04/12/2026');
    expect(
      exportRangeText(en, AppLanguage.en, sameYear),
      'Nov 5 – Dec 4, 2026',
    );
  });

  test('two years: both days in full', () {
    expect(
      exportRangeText(vi, AppLanguage.vi, acrossYears),
      '20/12/2025 – 19/01/2026',
    );
    expect(
      exportRangeText(en, AppLanguage.en, acrossYears),
      'Dec 20, 2025 – Jan 19, 2026',
    );
  });

  test('every day: "Toàn bộ dữ liệu"', () {
    expect(exportRangeText(vi, AppLanguage.vi, null), vi.exportRangeAll);
    expect(exportRangeText(en, AppLanguage.en, null), 'All data');
  });
}
