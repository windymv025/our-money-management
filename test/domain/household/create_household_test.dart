import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/settings/user_settings.dart';

void main() {
  group('validateHouseholdName', () {
    test('a name of 1 to 50 characters after trimming is valid', () {
      for (final name in [
        'A',
        'Nhà Minh',
        '  Nhà Minh  ',
        'x' * householdNameMaxLength,
        // 50 Vietnamese letters with diacritics, each one code point.
        'ữ' * householdNameMaxLength,
        '  ${'a' * householdNameMaxLength}  ',
      ]) {
        expect(validateHouseholdName(name), isNull, reason: name);
      }
    });

    test('nothing but spaces is empty', () {
      for (final name in ['', ' ', '   ', '\t\n']) {
        expect(
          validateHouseholdName(name),
          HouseholdNameError.empty,
          reason: '"$name"',
        );
      }
    });

    test('51 characters is too long, counted as code points', () {
      expect(validateHouseholdName('x' * 51), HouseholdNameError.tooLong);
      expect(validateHouseholdName('ữ' * 51), HouseholdNameError.tooLong);
      // An emoji is one code point (two UTF-16 units): 50 of them fit.
      expect(validateHouseholdName('🏠' * 50), isNull);
      expect(validateHouseholdName('🏠' * 51), HouseholdNameError.tooLong);
    });
  });

  test('the choices of S3', () {
    expect(periodStartDays, [for (var day = 1; day <= 28; day++) day]);
    expect(defaultPeriodStartDay, 1);
    expect(mainCurrencyChoices, ['VND', 'USD', 'EUR']);
    expect(defaultMainCurrency, 'VND');
    expect(isPeriodStartDay(0), isFalse);
    expect(isPeriodStartDay(1), isTrue);
    expect(isPeriodStartDay(28), isTrue);
    expect(isPeriodStartDay(29), isFalse);
  });

  group('CreateHouseholdRequest', () {
    test('trims the name and keeps it out of logs', () {
      final request = CreateHouseholdRequest(
        householdId: 'h1',
        name: '  Nhà Minh ',
        periodStartDay: 5,
        mainCurrency: 'VND',
        language: AppLanguage.vi,
      );
      expect(request.name, 'Nhà Minh');
      expect(request.toString(), isNot(contains('Minh')));
      expect(
        request,
        CreateHouseholdRequest(
          householdId: 'h1',
          name: 'Nhà Minh',
          periodStartDay: 5,
          mainCurrency: 'VND',
          language: AppLanguage.vi,
        ),
      );
    });
  });
}
