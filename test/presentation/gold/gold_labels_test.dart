import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';

import '../../support/ledger_fixtures.dart';

const String _code = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';

const GoldType _sjc = GoldType(
  code: _code,
  label: 'SJC miếng',
  unit: GoldUnit.chi,
  fxToMain: '8520000',
  visibility: GoldTypeVisibility.shared(),
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  group('goldTransactionLine', () {
    test('the gold type and the value at the price stored with it', () {
      final line = goldTransactionLine(
        vi,
        AppLanguage.vi,
        income('1', amount: const Money(200, _code), fxToMain: '8520000'),
        _sjc,
        'VND',
      );
      expect(line, 'SJC miếng · ≈ 17.040.000 ₫');
    });

    test('an expense shows the absolute value', () {
      final line = goldTransactionLine(
        vi,
        AppLanguage.vi,
        expense('1', amount: const Money(50, _code), fxToMain: '9000000'),
        _sjc,
        'VND',
      );
      expect(line, 'SJC miếng · ≈ 4.500.000 ₫');
    });

    test('without a type the value shows alone; without either, nothing', () {
      final tx = income(
        '1',
        amount: const Money(100, _code),
        fxToMain: '8000000',
      );
      expect(
        goldTransactionLine(vi, AppLanguage.vi, tx, null, 'VND'),
        '≈ 8.000.000 ₫',
      );
      final noRate = income('2', amount: const Money(100, _code));
      expect(
        goldTransactionLine(vi, AppLanguage.vi, noRate, null, 'VND'),
        isNull,
      );
    });
  });

  test('spokenGoldQuantity reads the unit by name', () {
    expect(
      spokenGoldQuantity(vi, AppLanguage.vi, const Money(1250, _code)),
      '12,50 chỉ',
    );
    expect(
      spokenGoldQuantity(vi, AppLanguage.vi, const Money(-300, _code)),
      vi.amountSpokenNegative('3 chỉ'),
    );
  });

  test('goldQuantityLine trims zeros', () {
    expect(
      goldQuantityLine(const Money(125, _code), AppLanguage.vi),
      '1,25 chỉ',
    );
    expect(goldQuantityLine(const Money(300, _code), AppLanguage.en), '3 chi');
  });
}
