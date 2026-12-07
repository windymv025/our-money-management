import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

import '../../support/fake_currency_rates_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';

// The record form with a secondary currency (Story 7.9): a rate on an
// income or expense, and the rate and destination amount of a transfer
// across currencies.

const String _usdId = 'acc-usd';

const ValueKey<String> _rate = ValueKey('record-form-rate');
const ValueKey<String> _rateInput = ValueKey('record-form-rate-input');
const ValueKey<String> _rateSummary = ValueKey('record-form-rate-summary');
const ValueKey<String> _approx = ValueKey('record-form-rate-approx');
const ValueKey<String> _crossRate = ValueKey('record-form-cross-rate');
const ValueKey<String> _crossTo = ValueKey('record-form-cross-to-amount');
const ValueKey<String> _recalcRate = ValueKey(
  'record-form-cross-rate-recalculated',
);
const ValueKey<String> _recalcTo = ValueKey(
  'record-form-cross-to-amount-recalculated',
);

String _text(WidgetTester tester, Key key) =>
    tester.widget<TextField>(find.byKey(key)).controller!.text;

Future<void> _enter(WidgetTester tester, Key key, String text) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.enterText(find.byKey(key), text);
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  late MemoryLedgerServer server;
  late FakeCurrencyRatesRepository rates;

  setUp(() {
    server = MemoryLedgerServer();
    seedTransferLedger(server);
    seedAccount(
      server,
      account(_usdId, name: 'Chase', initialBalance: const Money(0, 'USD')),
    );
    rates = FakeCurrencyRatesRepository({'USD': '25000'});
  });

  testWidgets('an expense on a USD account: the current rate is prefilled, '
      '"≈ X ₫" shows, and the rate is stored', (tester) async {
    seedLastUsed(server, _usdId);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/expense',
      overrides: [currencyRatesRepositoryProvider.overrideWithValue(rates)],
    );
    await typeOnKeypad(tester, '10');
    expect(find.byKey(_rate), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(_rateSummary)).data,
      vi.recordRateSummary('USD', '25000', '₫'),
    );
    expect(tester.widget<Text>(find.byKey(_approx)).data, contains('250.000'));
    await chooseCategory(tester, travelId);
    await tapShown(tester, find.byKey(_rate));
    expect(_text(tester, _rateInput), '25000');
    await _enter(tester, _rateInput, '26000');
    expect(tester.widget<Text>(find.byKey(_approx)).data, contains('260.000'));
    expect(saveEnabled(tester), isTrue);
    await tapShown(tester, find.byKey(recordSave));
    final doc = storedTransactions(server)
        .singleWhere((doc) => doc['fx_to_main'] == '26000');
    expect(doc['fx_to_main'], '26000');
    expect(doc['currency'], 'USD');
  });

  testWidgets('an account in the main currency has no rate field', (
    tester,
  ) async {
    seedLastUsed(server, bankId);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/expense',
      overrides: [currencyRatesRepositoryProvider.overrideWithValue(rates)],
    );
    await typeOnKeypad(tester, '10');
    expect(find.byKey(_rate), findsNothing);
    expect(find.byKey(_approx), findsNothing);
  });

  testWidgets('a rate that is not above 0: "Lưu" is off with its reason', (
    tester,
  ) async {
    seedLastUsed(server, _usdId);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/expense',
      overrides: [currencyRatesRepositoryProvider.overrideWithValue(rates)],
    );
    await typeOnKeypad(tester, '10');
    await chooseCategory(tester, travelId);
    await tapShown(tester, find.byKey(_rate));
    await _enter(tester, _rateInput, '0');
    expect(saveEnabled(tester), isFalse);
    expect(
      tester.widget<Text>(find.byKey(recordSaveReason)).data,
      vi.recordRateInvalid,
    );
  });

  testWidgets('a transfer VND to USD: the destination amount follows the '
      'rate, then the rate follows the destination amount, each with its '
      '"đã tính lại" label; the transfer is stored with both', (tester) async {
    seedLastUsed(server, bankId);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/transfer',
      overrides: [currencyRatesRepositoryProvider.overrideWithValue(rates)],
    );
    await typeOnKeypad(tester, '2500k');
    await chooseTo(tester, _usdId);
    expect(find.byKey(_crossRate), findsOneWidget);
    expect(_text(tester, _crossRate), '0.00004');
    expect(_text(tester, _crossTo), '100,00');
    expect(find.byKey(_recalcRate), findsNothing);
    expect(find.byKey(_recalcTo), findsNothing);
    expect(saveEnabled(tester), isTrue);

    await _enter(tester, _crossRate, '0.0000385');
    expect(_text(tester, _crossTo), '96,25');
    expect(find.byKey(_recalcTo), findsOneWidget);
    expect(find.byKey(_recalcRate), findsNothing);

    await _enter(tester, _crossTo, '98');
    expect(_text(tester, _crossRate), '0.0000392');
    expect(find.byKey(_recalcRate), findsOneWidget);
    expect(find.byKey(_recalcTo), findsNothing);

    await tapShown(tester, find.byKey(recordSave));
    final doc = storedTransactions(server)
        .singleWhere((doc) => doc['kind'] == 'transfer');
    expect(doc['amount'], 2500000);
    expect(doc['to_amount'], 9800);
    expect(doc['to_fx_to_main'], '25510.2040816327');
    expect(doc['fx_to_main'], isNull);
  });

  testWidgets('a destination amount of 0: "Lưu" is off with its reason', (
    tester,
  ) async {
    seedLastUsed(server, bankId);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/transfer',
      overrides: [currencyRatesRepositoryProvider.overrideWithValue(rates)],
    );
    await typeOnKeypad(tester, '2500k');
    await chooseTo(tester, _usdId);
    await _enter(tester, _crossTo, '0');
    expect(saveEnabled(tester), isFalse);
    expect(
      tester.widget<Text>(find.byKey(recordSaveReason)).data,
      vi.recordToAmountInvalid,
    );
  });
}
