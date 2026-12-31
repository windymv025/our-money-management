import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_market_prices_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/market_snapshot.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/currency_rates_section.dart';

import '../../support/fake_currency_rates_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/household-settings';

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<FakeCurrencyRatesRepository> pump(
    WidgetTester tester, {
    HouseholdRole role = HouseholdRole.owner,
    Map<String, String> rates = const {},
    MarketSnapshot market = const MarketSnapshot(),
  }) async {
    final fake = FakeCurrencyRatesRepository(rates);
    await pumpShell(
      tester,
      location: _path,
      households: FakeHouseholdRepository.owner(testHousehold(role: role)),
      overrides: [
        currencyRatesRepositoryProvider.overrideWithValue(fake),
        marketPricesRepositoryProvider.overrideWithValue(
          MemoryMarketPricesRepository(market),
        ),
      ],
    );
    return fake;
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the main currency read only and an empty state', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text(vi.householdSettingsMainCurrency), findsOneWidget);
    expect(find.text(vi.householdSettingsMainCurrencyHelper), findsOneWidget);
    expect(find.text(vi.householdSettingsCurrenciesTitle), findsOneWidget);
    expect(
      find.byKey(const ValueKey('household-settings-currencies-empty')),
      findsOneWidget,
    );
    // No tap target on the main currency row.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('household-settings-main-currency')),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
  });

  testWidgets('a currency to add is filled with its market rate', (
    tester,
  ) async {
    final fetchedAt = testNow.subtract(const Duration(hours: 1));
    final fake = await pump(
      tester,
      market: MarketSnapshot(
        fx: {
          'USD': MarketFxRate(
            code: 'USD',
            vndPerUnit: '25760',
            source: 'vietcombank',
            fetchedAt: fetchedAt,
          ),
        },
        updatedAt: fetchedAt,
      ),
    );
    final add = find.byKey(const ValueKey('household-settings-currency-add'));
    await scrollTo(tester, add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(currencyRateFieldKey('USD')))
          .controller!
          .text,
      '25760',
    );
    expect(fake.saves, isEmpty);
    await tester.tap(find.byKey(currencyRatesSaveKey));
    await tester.pumpAndSettle();
    expect(fake.saves, [
      {'USD': '25760'},
    ]);
  });

  testWidgets('the owner adds a currency with its rate; only "Lưu" writes', (
    tester,
  ) async {
    final fake = await pump(tester);
    final add = find.byKey(const ValueKey('household-settings-currency-add'));
    await scrollTo(tester, add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.byKey(currencyRatesDialogKey), findsOneWidget);

    await tester.enterText(find.byKey(currencyRateFieldKey('USD')), '25000,50');
    await tester.pump();
    expect(fake.saves, isEmpty);
    await tester.tap(find.byKey(currencyRatesSaveKey));
    await tester.pumpAndSettle();

    expect(fake.saves, [
      {'USD': '25000.5'},
    ]);
    final value = find.byKey(currencyRateValueKey('USD'));
    await scrollTo(tester, value);
    expect(
      tester.widget<Text>(value).data,
      vi.householdSettingsRateValue('USD', '25000.5', '₫'),
    );
  });

  testWidgets('an invalid rate shows an error and writes nothing', (
    tester,
  ) async {
    final fake = await pump(tester);
    final add = find.byKey(const ValueKey('household-settings-currency-add'));
    await scrollTo(tester, add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(currencyRateFieldKey('USD')), '0');
    await tester.tap(find.byKey(currencyRatesSaveKey));
    await tester.pumpAndSettle();
    expect(find.text(vi.householdSettingsRateInvalid), findsOneWidget);
    expect(find.byKey(currencyRatesDialogKey), findsOneWidget);
    expect(fake.saves, isEmpty);
  });

  testWidgets('"Huỷ" keeps the rate; "Cập nhật mọi tỷ giá" edits all', (
    tester,
  ) async {
    final fake = await pump(tester, rates: {'USD': '25000', 'EUR': '27000'});
    final all = find.byKey(
      const ValueKey('household-settings-currency-update-all'),
    );
    await scrollTo(tester, all);
    await tester.tap(all);
    await tester.pumpAndSettle();
    expect(find.byKey(currencyRateFieldKey('USD')), findsOneWidget);
    expect(find.byKey(currencyRateFieldKey('EUR')), findsOneWidget);

    await tester.tap(find.text(vi.commonCancel));
    await tester.pumpAndSettle();
    expect(fake.saves, isEmpty);

    await tester.tap(all);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(currencyRateFieldKey('USD')), '25100');
    await tester.tap(find.byKey(currencyRatesSaveKey));
    await tester.pumpAndSettle();
    expect(fake.saves, [
      {'USD': '25100'},
    ]);
  });

  testWidgets('"Cập nhật mọi tỷ giá" saves only the rows that changed; '
      'nothing changed writes nothing', (tester) async {
    final fake = await pump(tester, rates: {'USD': '25000', 'EUR': '27000'});
    final all = find.byKey(
      const ValueKey('household-settings-currency-update-all'),
    );
    await scrollTo(tester, all);
    await tester.tap(all);
    await tester.pumpAndSettle();
    // "25000,0" is the same rate once normalized.
    await tester.enterText(find.byKey(currencyRateFieldKey('USD')), '25000,0');
    await tester.tap(find.byKey(currencyRatesSaveKey));
    await tester.pumpAndSettle();
    expect(fake.saves, isEmpty);
    expect(find.byKey(currencyRatesDialogKey), findsNothing);
  });

  testWidgets('tapping a row edits that one rate', (tester) async {
    final fake = await pump(tester, rates: {'USD': '25000', 'EUR': '27000'});
    final row = find.byKey(currencyRateRowKey('EUR'));
    await scrollTo(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(currencyRateFieldKey('USD')), findsNothing);
    await tester.enterText(find.byKey(currencyRateFieldKey('EUR')), '27500');
    await tester.tap(find.byKey(currencyRatesSaveKey));
    await tester.pumpAndSettle();
    expect(fake.saves, [
      {'EUR': '27500'},
    ]);
  });

  testWidgets('a refused save shows the failure', (tester) async {
    final fake = await pump(tester);
    fake.result = const Err(SyncRejectedFailure());
    final add = find.byKey(const ValueKey('household-settings-currency-add'));
    await scrollTo(tester, add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(currencyRateFieldKey('USD')), '25000');
    await tester.tap(find.byKey(currencyRatesSaveKey));
    await tester.pumpAndSettle();
    expect(find.text(vi.failureSyncRejected), findsOneWidget);
  });

  for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
    testWidgets('${role.name} sees the rates but cannot change them', (
      tester,
    ) async {
      await pump(tester, role: role, rates: {'USD': '25000'});
      final value = find.byKey(currencyRateValueKey('USD'));
      await scrollTo(tester, value);
      expect(find.byKey(currencyRateValueKey('USD')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('household-settings-currency-add')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('household-settings-currency-update-all')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(currencyRateRowKey('USD')),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );
    });
  }
}
