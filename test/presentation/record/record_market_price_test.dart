import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_gold_type_repository.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_market_prices_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/market_snapshot.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/record/record_market_price_chip.dart';

import '../../support/fake_currency_rates_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';

// The "Dùng giá thị trường" chip of the record form (Story 16.4): it sets
// the rate of this transaction only and writes nothing to the household.

const String _code = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';
const String _goldId = 'acc-gold';
const ValueKey<String> _rate = ValueKey('record-form-rate');
const ValueKey<String> _rateSummary = ValueKey('record-form-rate-summary');

const GoldType _sjc = GoldType(
  code: _code,
  label: 'SJC miếng',
  unit: GoldUnit.chi,
  fxToMain: '8520000',
  visibility: GoldTypeVisibility.shared(),
  priceKey: 'sjc',
);

MarketSnapshot _snapshot() {
  final taken = testNow.subtract(const Duration(hours: 1));
  return MarketSnapshot(
    gold: {
      'sjc': MarketGoldPrice(
        priceKey: 'sjc',
        labelVi: 'SJC',
        labelEn: 'SJC',
        buy: '8600000',
        sell: '8700000',
        source: 'sjc',
        fetchedAt: taken,
      ),
    },
    updatedAt: taken,
  );
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('a gold income: the chip shows, sets the rate of this '
      'transaction and writes nothing to the household', (tester) async {
    final server = MemoryLedgerServer();
    seedTransferLedger(server);
    seedAccount(
      server,
      account(
        _goldId,
        name: 'Vàng nhà',
        type: AccountType.gold,
        initialBalance: const Money(1000, _code),
        initialFxToMain: '8520000',
      ),
    );
    await MemoryGoldTypeRepository(server)
        .createHouseholdType(testHouseholdId, _sjc);
    final rates = FakeCurrencyRatesRepository();
    seedLastUsed(server, _goldId);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/income',
      overrides: <Override>[
        goldTypeRepositoryProvider.overrideWithValue(
          MemoryGoldTypeRepository(server),
        ),
        currencyRatesRepositoryProvider.overrideWithValue(rates),
        marketPricesRepositoryProvider.overrideWithValue(
          MemoryMarketPricesRepository(_snapshot()),
        ),
      ],
    );
    await typeOnKeypad(tester, '0,5');
    expect(find.byKey(recordMarketPriceChipKey), findsOneWidget);
    expect(find.text(vi.recordUseMarketPrice('8.600.000 ₫')), findsOneWidget);

    await tester.ensureVisible(find.byKey(recordMarketPriceChipKey));
    await tester.tap(find.byKey(recordMarketPriceChipKey));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(_rateSummary)).data,
      vi.recordGoldRateSummary('chỉ', '8600000', '₫'),
    );
    // The rate is now the market rate: no chip.
    expect(find.byKey(recordMarketPriceChipKey), findsNothing);
    expect(find.byKey(_rate), findsOneWidget);
    // Nothing was written to the household's currencies or gold types.
    expect(rates.saves, isEmpty);
    expect(rates.applies, isEmpty);
    final types = await MemoryGoldTypeRepository(server)
        .watchHouseholdTypes(testHouseholdId)
        .first;
    expect(types.single.fxToMain, '8520000');
    expect(types.single.rateSource, RateSource.manual);
  });
}
