import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/settings/user_settings.dart';

void main() {
  group('appLanguageFor', () {
    test('an English device shows English', () {
      expect(appLanguageFor(deviceLanguageCodes: ['en']), AppLanguage.en);
    });

    test('a Vietnamese device shows Vietnamese', () {
      expect(appLanguageFor(deviceLanguageCodes: ['vi']), AppLanguage.vi);
    });

    test('a device with no language the app has shows Vietnamese', () {
      expect(appLanguageFor(deviceLanguageCodes: ['fr', 'de']), AppLanguage.vi);
      expect(appLanguageFor(deviceLanguageCodes: []), AppLanguage.vi);
    });

    test('the first device language the app has wins', () {
      expect(appLanguageFor(deviceLanguageCodes: ['fr', 'en']), AppLanguage.en);
      expect(
        appLanguageFor(deviceLanguageCodes: ['fr', 'vi', 'en']),
        AppLanguage.vi,
      );
    });

    test("the user's choice wins over the device", () {
      expect(
        appLanguageFor(
          chosen: AppLanguage.vi,
          deviceLanguageCodes: ['en', 'vi'],
        ),
        AppLanguage.vi,
      );
      expect(
        appLanguageFor(chosen: AppLanguage.en, deviceLanguageCodes: ['vi']),
        AppLanguage.en,
      );
    });
  });

  test('AppLanguage reads only its own codes', () {
    expect(AppLanguage.fromCode('vi'), AppLanguage.vi);
    expect(AppLanguage.fromCode('en'), AppLanguage.en);
    for (final code in <Object?>['fr', 'EN', 'en_US', '', null, 1]) {
      expect(AppLanguage.fromCode(code), isNull, reason: '$code');
    }
    expect(AppLanguage.vi.code, 'vi');
    expect(AppLanguage.en.code, 'en');
  });

  test('ThemePreference reads its wire names, anything else is system', () {
    for (final preference in ThemePreference.values) {
      expect(ThemePreference.fromWire(preference.wireName), preference);
    }
    expect(ThemePreference.light.wireName, 'light');
    for (final value in <Object?>['blue', 'Dark', null, 1]) {
      expect(
        ThemePreference.fromWire(value),
        ThemePreference.system,
        reason: '$value',
      );
    }
  });

  group('textScalePercentFrom', () {
    test('keeps whole numbers from 50 to 200', () {
      expect(minTextScalePercent, 50);
      expect(maxTextScalePercent, 200);
      expect(textScalePercentStep, 10);
      for (final value in [50, 60, 100, 150, 155, 200, 150.0]) {
        expect(textScalePercentFrom(value), value.toInt(), reason: '$value');
      }
    });

    test('anything else follows the system', () {
      for (final value in <Object?>[
        null,
        49,
        201,
        250,
        0,
        -150,
        1.5,
        150.5,
        '150',
        true,
        double.nan,
        double.infinity,
      ]) {
        expect(textScalePercentFrom(value), isNull, reason: '$value');
      }
    });
  });

  test('UserSettings compares by value; the defaults follow the device', () {
    const a = UserSettings(
      language: AppLanguage.en,
      theme: ThemePreference.dark,
      textScalePercent: 200,
    );
    const b = UserSettings(
      language: AppLanguage.en,
      theme: ThemePreference.dark,
      textScalePercent: 200,
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(UserSettings.defaults));
    expect(UserSettings.defaults.language, isNull);
    expect(UserSettings.defaults.theme, ThemePreference.system);
    expect(UserSettings.defaults.textScalePercent, isNull);
    expect('$a', 'UserSettings(en, dark, 200)');
    const withHousehold = UserSettings(
      language: AppLanguage.en,
      theme: ThemePreference.dark,
      textScalePercent: 200,
      lastHouseholdId: '019a0000-0000-7000-8000-000000000001',
    );
    expect(withHousehold, isNot(a));
    expect(UserSettings.defaults.lastHouseholdId, isNull);
    expect(
      '$withHousehold',
      'UserSettings(en, dark, 200, 019a0000-0000-7000-8000-000000000001)',
    );
  });

  test('the colour theme is kept as stored and part of the value', () {
    const bigStone = UserSettings(themeScheme: 'bigStone');
    expect(UserSettings.defaults.themeScheme, isNull);
    expect(bigStone, const UserSettings(themeScheme: 'bigStone'));
    expect(
      bigStone.hashCode,
      const UserSettings(themeScheme: 'bigStone').hashCode,
    );
    expect(bigStone, isNot(UserSettings.defaults));
    expect(bigStone, isNot(const UserSettings(themeScheme: 'sakura')));
    // A name the app does not know is kept, not cleared.
    expect(const UserSettings(themeScheme: 'oldTheme').themeScheme, 'oldTheme');
    expect('$bigStone', 'UserSettings(null, system, null, bigStone)');
  });

  test('the Income and Expense colours are kept as stored and part of the '
      'value', () {
    const blueRed = UserSettings(incomeExpenseColors: 'blue_red');
    expect(UserSettings.defaults.incomeExpenseColors, isNull);
    expect(blueRed, const UserSettings(incomeExpenseColors: 'blue_red'));
    expect(
      blueRed.hashCode,
      const UserSettings(incomeExpenseColors: 'blue_red').hashCode,
    );
    expect(blueRed, isNot(UserSettings.defaults));
    expect(
      blueRed,
      isNot(const UserSettings(incomeExpenseColors: 'red_green')),
    );
    expect(
      const UserSettings(incomeExpenseColors: 'zzz').incomeExpenseColors,
      'zzz',
    );
    expect('$blueRed', 'UserSettings(null, system, null, blue_red)');
  });

  test('the opening view of the book falls back to day and is part of the '
      'value', () {
    expect(UserSettings.defaults.bookOpeningView, BookOpeningView.day);
    expect(BookOpeningView.fromWire('calendar'), BookOpeningView.calendar);
    expect(BookOpeningView.fromWire('day'), BookOpeningView.day);
    for (final value in <Object?>['zzz', '', null, 1, 'Calendar']) {
      expect(BookOpeningView.fromWire(value), BookOpeningView.day);
    }
    const calendar = UserSettings(bookOpeningView: BookOpeningView.calendar);
    expect(
      calendar,
      const UserSettings(bookOpeningView: BookOpeningView.calendar),
    );
    expect(
      calendar.hashCode,
      const UserSettings(bookOpeningView: BookOpeningView.calendar).hashCode,
    );
    expect(calendar, isNot(UserSettings.defaults));
    expect('$calendar', 'UserSettings(null, system, null, calendar)');
  });

  test('the category icon style falls back to by_category and is part of the '
      'value', () {
    expect(
      UserSettings.defaults.categoryIconStyle,
      CategoryIconStyle.byCategory,
    );
    expect(CategoryIconStyle.fromWire('by_kind'), CategoryIconStyle.byKind);
    expect(CategoryIconStyle.fromWire('mono'), CategoryIconStyle.mono);
    for (final value in <Object?>['zzz', '', null, 1, 'BY_KIND']) {
      expect(CategoryIconStyle.fromWire(value), CategoryIconStyle.byCategory);
    }
    const mono = UserSettings(categoryIconStyle: CategoryIconStyle.mono);
    expect(mono, const UserSettings(categoryIconStyle: CategoryIconStyle.mono));
    expect(mono, isNot(UserSettings.defaults));
    expect('$mono', 'UserSettings(null, system, null, mono)');
  });

  test('the widget opacity is a level of the closed list, 100 otherwise', () {
    expect(UserSettings.defaults.widgetOpacityPercent, 100);
    expect(widgetMinOpacityPercent, 80);
    for (final level in [80, 90, 100]) {
      expect(widgetOpacityPercentFrom(level), level);
    }
    for (final value in <Object?>[
      0,
      70,
      85,
      110,
      -80,
      80.5,
      '80',
      null,
      true,
    ]) {
      expect(widgetOpacityPercentFrom(value), 100, reason: '$value');
    }
    const clear = UserSettings(widgetOpacityPercent: 80);
    expect(clear, const UserSettings(widgetOpacityPercent: 80));
    expect(
      clear.hashCode,
      const UserSettings(widgetOpacityPercent: 80).hashCode,
    );
    expect(clear, isNot(UserSettings.defaults));
    expect('$clear', 'UserSettings(null, system, null, 80%)');
  });
}
