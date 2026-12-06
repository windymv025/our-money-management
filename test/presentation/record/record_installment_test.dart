import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';

const String _cardId = 'acc-visa';
const String _openCardId = 'acc-visa-open';
const ValueKey<String> _installment = ValueKey('record-form-installment');
const ValueKey<String> _installmentSummary = ValueKey(
  'record-form-installment-summary',
);
const ValueKey<String> _installmentMonths = ValueKey(
  'record-form-installment-months',
);
const ValueKey<String> _installmentPreview = ValueKey(
  'record-form-installment-preview',
);

String _vnd(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

/// The stored installment plans of the shared book.
List<Map<String, Object?>> _plans(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/installment_plans/'))
      server.document(path)!,
];

void main() {
  late AppLocalizations vi;
  late MemoryLedgerServer server;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  setUp(() {
    server = MemoryLedgerServer();
    seedRecordLedger(server);
    seedAccount(
      server,
      account(
        _cardId,
        name: 'Visa',
        type: AccountType.creditCard,
        statementDay: 20,
        dueDay: 5,
        sortOrder: 5,
      ),
    );
    seedAccount(
      server,
      account(
        _openCardId,
        name: 'Visa mở',
        type: AccountType.creditCard,
        sortOrder: 6,
      ),
    );
  });

  testWidgets('a non-card account has no Trả góp field', (tester) async {
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await chooseAccount(tester, walletId);
    expect(find.byKey(_installment), findsNothing);
  });

  testWidgets('a card without a statement day has no Trả góp field', (
    tester,
  ) async {
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await chooseAccount(tester, _openCardId);
    expect(find.byKey(_installment), findsNothing);
  });

  testWidgets('an income on a card has no Trả góp field', (tester) async {
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await chooseAccount(tester, _cardId);
    expect(find.byKey(_installment), findsOneWidget);
    await tapShown(tester, find.text(vi.categoryKindIncome));
    await tester.pumpAndSettle();
    expect(find.byKey(_installment), findsNothing);
  });

  testWidgets('on a card the field is collapsed; opened, n=6 and 12.000.000 '
      'show "6 × 2.000.000 ₫" before saving', (tester) async {
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await typeOnKeypad(tester, '12000k');
    await chooseParentOnly(tester, foodId);
    await chooseAccount(tester, _cardId);
    expect(find.byKey(_installment), findsOneWidget);
    expect(find.byKey(_installmentMonths), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(_installmentSummary)).data,
      vi.recordInstallmentNone,
    );

    await tapShown(tester, find.byKey(_installment));
    await tester.enterText(find.byKey(_installmentMonths), '6');
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(_installmentPreview)).data,
      vi.recordInstallmentPreview(6, _vnd(2000000)),
    );
    expect(
      tester.widget<Text>(find.byKey(_installmentSummary)).data,
      vi.recordInstallmentSummary(6),
    );
  });

  testWidgets('a remainder shows the larger first part', (tester) async {
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await typeOnKeypad(tester, '10000k');
    await chooseParentOnly(tester, foodId);
    await chooseAccount(tester, _cardId);
    await tapShown(tester, find.byKey(_installment));
    await tester.enterText(find.byKey(_installmentMonths), '3');
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(_installmentPreview)).data,
      vi.recordInstallmentPreviewFirst(3, _vnd(3333333), _vnd(3333334)),
    );
  });

  testWidgets('fewer than 2 or more than 60 months block the save with a '
      'reason', (tester) async {
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await typeOnKeypad(tester, '12000k');
    await chooseParentOnly(tester, foodId);
    await chooseAccount(tester, _cardId);
    await tapShown(tester, find.byKey(_installment));
    for (final months in ['1', '61', '0']) {
      await tester.enterText(find.byKey(_installmentMonths), months);
      await tester.pumpAndSettle();
      expect(saveEnabled(tester), isFalse, reason: months);
      expect(find.text(vi.recordInstallmentInvalid), findsWidgets);
      expect(find.byKey(_installmentPreview), findsNothing);
    }
    await tester.enterText(find.byKey(_installmentMonths), '2');
    await tester.pumpAndSettle();
    expect(saveEnabled(tester), isTrue);
    await tester.enterText(find.byKey(_installmentMonths), '');
    await tester.pumpAndSettle();
    expect(saveEnabled(tester), isTrue);
  });

  testWidgets('saving writes one expense for the full amount and one plan, '
      'no transaction per part', (tester) async {
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await typeOnKeypad(tester, '12000k');
    await chooseParentOnly(tester, foodId);
    await chooseAccount(tester, _cardId);
    await tapShown(tester, find.byKey(_installment));
    await tester.enterText(find.byKey(_installmentMonths), '6');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();

    final expense = storedTransactions(server).single;
    expect(expense['amount'], 12000000);
    expect(expense['account_id'], _cardId);
    final plan = _plans(server).single;
    expect(plan['transaction_id'], expense['id']);
    expect(plan['card_account_id'], _cardId);
    expect(plan['n'], 6);
    expect(plan['part_amount'], 2000000);
  });

  testWidgets('saving a card expense with the field left closed writes no '
      'plan', (tester) async {
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await typeOnKeypad(tester, '500k');
    await chooseParentOnly(tester, foodId);
    await chooseAccount(tester, _cardId);
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();
    expect(storedTransactions(server), hasLength(1));
    expect(_plans(server), isEmpty);
  });
}
