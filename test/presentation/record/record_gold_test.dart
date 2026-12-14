import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_gold_type_repository.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';

// The record form with gold (Story 16.2): a quantity with its unit and the
// conversion price on an income or expense, and buying and selling gold as a
// transfer across currencies shown with a price.

const String _code = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';
const String _goldId = 'acc-gold';

const GoldType _sjc = GoldType(
  code: _code,
  label: 'SJC miếng',
  unit: GoldUnit.chi,
  fxToMain: '8520000',
  visibility: GoldTypeVisibility.shared(),
);

const ValueKey<String> _rate = ValueKey('record-form-rate');
const ValueKey<String> _rateInput = ValueKey('record-form-rate-input');
const ValueKey<String> _rateSummary = ValueKey('record-form-rate-summary');
const ValueKey<String> _crossRate = ValueKey('record-form-cross-rate');
const ValueKey<String> _crossTo = ValueKey('record-form-cross-to-amount');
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

  setUp(() async {
    server = MemoryLedgerServer();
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
  });

  List<Override> overrides() => [
    goldTypeRepositoryProvider.overrideWithValue(
      MemoryGoldTypeRepository(server),
    ),
  ];

  testWidgets('income of 0,5 chỉ: the conversion price is prefilled and '
      'stored as fx_to_main', (tester) async {
    seedLastUsed(server, _goldId);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/income',
      overrides: overrides(),
    );
    await typeOnKeypad(tester, '0,5');
    expect(find.byKey(_rate), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(_rateSummary)).data,
      vi.recordGoldRateSummary('chỉ', '8520000', '₫'),
    );
    expect(find.text(vi.recordGoldRateLabel), findsOneWidget);
    expect(find.textContaining('4.260.000'), findsWidgets);
    await chooseCategory(tester, salaryId);
    await tapShown(tester, find.byKey(_rate));
    expect(_text(tester, _rateInput), '8520000');
    await _enter(tester, _rateInput, '8600000');
    expect(saveEnabled(tester), isTrue);
    await tapShown(tester, find.byKey(recordSave));
    final doc = storedTransactions(server)
        .singleWhere((doc) => doc['fx_to_main'] == '8600000');
    expect(doc['amount'], 50);
    expect(doc['currency'], _code);
  });

  testWidgets('a bad conversion price: "Lưu" is off with its reason', (
    tester,
  ) async {
    seedLastUsed(server, _goldId);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/income',
      overrides: overrides(),
    );
    await typeOnKeypad(tester, '1');
    await chooseCategory(tester, salaryId);
    await tapShown(tester, find.byKey(_rate));
    await _enter(tester, _rateInput, '0');
    expect(saveEnabled(tester), isFalse);
    expect(
      tester.widget<Text>(find.byKey(recordSaveReason)).data,
      vi.recordRateInvalid,
    );
  });

  testWidgets('buying gold: pay 17.040.000 ₫ for the gold account; the '
      'price is prefilled, the quantity follows it, and one transfer is '
      'stored with to_amount and to_fx_to_main', (tester) async {
    seedLastUsed(server, bankId);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/transfer',
      overrides: overrides(),
    );
    await typeOnKeypad(tester, '17040k');
    await chooseTo(tester, _goldId);
    expect(find.byKey(_crossRate), findsOneWidget);
    // The price of one chi, not the inverse rate.
    expect(_text(tester, _crossRate), '8520000');
    expect(_text(tester, _crossTo), '2,00');
    expect(find.text(vi.recordGoldPriceLabel('chỉ', '₫')), findsOneWidget);
    expect(find.text(vi.recordGoldQuantityToLabel('chỉ')), findsOneWidget);
    expect(saveEnabled(tester), isTrue);

    // A new price recalculates the quantity.
    await _enter(tester, _crossRate, '8000000');
    expect(_text(tester, _crossTo), '2,13');
    expect(find.byKey(_recalcTo), findsOneWidget);
    // Typing the quantity recalculates the price.
    await _enter(tester, _crossTo, '2');
    expect(_text(tester, _crossRate), '8520000');

    await tapShown(tester, find.byKey(recordSave));
    final doc = storedTransactions(server)
        .singleWhere((doc) => doc['kind'] == 'transfer');
    expect(doc['amount'], 17040000);
    expect(doc['to_amount'], 200);
    expect(doc['to_currency'], _code);
    expect(doc['to_fx_to_main'], '8520000');
  });

  testWidgets('selling gold: the gold account is the source; the quantity '
      'out times the price is what the bank gets', (tester) async {
    seedLastUsed(server, _goldId);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/transfer',
      overrides: overrides(),
    );
    await typeOnKeypad(tester, '1');
    await chooseTo(tester, bankId);
    expect(_text(tester, _crossRate), '8520000');
    expect(_text(tester, _crossTo), '8.520.000');
    expect(find.text(vi.recordGoldPriceLabel('chỉ', '₫')), findsOneWidget);
    await tapShown(tester, find.byKey(recordSave));
    final doc = storedTransactions(server)
        .singleWhere((doc) => doc['kind'] == 'transfer');
    expect(doc['amount'], 100);
    expect(doc['to_amount'], 8520000);
    expect(doc['fx_to_main'], '8520000');
  });

  testWidgets('opened from the gold difference of an event: the gold account, '
      'the quantity, the event and the category are filled and the stored '
      'price is the one in force; nothing is saved before Save', (
    tester,
  ) async {
    seedEvent(server, event('ev-wedding', name: 'Cưới Hà'));
    final before = storedTransactions(server).length;
    await pumpRecord(
      tester,
      server,
      location: AppRoutes.newTransaction(
        TransactionKind.income,
        eventId: 'ev-wedding',
        eventCategoryId: salaryId,
        eventAmountMinor: 200,
        eventAccountId: _goldId,
      ),
      overrides: overrides(),
    );

    expect(find.text(vi.recordEventNamed('Cưới Hà')), findsOneWidget);
    expect(find.text('Vàng nhà'), findsWidgets);
    expect(find.byKey(_rate), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(_rateSummary)).data,
      vi.recordGoldRateSummary('chỉ', '8520000', '₫'),
    );
    expect(storedTransactions(server), hasLength(before));
    await tapShown(tester, find.byKey(recordSave));
    final doc = storedTransactions(server)
        .singleWhere((doc) => doc['event_id'] == 'ev-wedding');
    expect(doc['amount'], 200);
    expect(doc['currency'], _code);
    expect(doc['account_id'], _goldId);
    expect(doc['category_id'], salaryId);
    expect(doc['fx_to_main'], '8520000');
  });
}
