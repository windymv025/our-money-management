import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';

void main() {
  test('Vietnamese: dd/MM/yyyy (FR-45)', () {
    expect(formatDay(2026, 11, 24, AppLanguage.vi), '24/11/2026');
    expect(formatDay(2026, 1, 5, AppLanguage.vi), '05/01/2026');
  });

  test('English: MMM d, y (FR-45)', () {
    expect(formatDay(2026, 11, 24, AppLanguage.en), 'Nov 24, 2026');
    expect(formatDay(2026, 1, 5, AppLanguage.en), 'Jan 5, 2026');
  });

  test('the last day of a year and a leap day', () {
    expect(formatDay(2026, 12, 31, AppLanguage.vi), '31/12/2026');
    expect(formatDay(2028, 2, 29, AppLanguage.en), 'Feb 29, 2028');
  });

  test('a day without its year: dd/MM in Vietnamese, MMM d in English', () {
    expect(formatDayMonth(11, 10, AppLanguage.vi), '10/11');
    expect(formatDayMonth(1, 5, AppLanguage.vi), '05/01');
    expect(formatDayMonth(11, 10, AppLanguage.en), 'Nov 10');
    expect(formatDayMonth(1, 5, AppLanguage.en), 'Jan 5');
    expect(formatDayMonth(2, 29, AppLanguage.en), 'Feb 29');
  });

  test('each language builds its formatters once', () {
    for (final language in AppLanguage.values) {
      expect(
        identical(dayFormatOfForTest(language), dayFormatOfForTest(language)),
        isTrue,
      );
      expect(
        identical(
          dayMonthFormatOfForTest(language),
          dayMonthFormatOfForTest(language),
        ),
        isTrue,
      );
    }
    expect(formatDay(2026, 11, 24, AppLanguage.vi), '24/11/2026');
    expect(formatDay(2026, 11, 24, AppLanguage.en), 'Nov 24, 2026');
  });
}
