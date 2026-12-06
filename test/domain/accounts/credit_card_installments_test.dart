import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

/// The statement and the progress of a card with installments (Story 7.3):
/// closing day 20, 15/3 a fridge of 12,000,000 in 6 months and a dinner of
/// 500,000.
void main() {
  final visa = account(
    'visa',
    type: AccountType.creditCard,
    statementDay: 20,
    dueDay: 5,
  );
  final bank = account('bank');

  Transaction fridge({DateTime? gone, int minor = 12000000}) => expense(
    'fridge',
    amount: vnd(minor),
    account: owned('visa'),
    occurredOn: CalendarDay(2027, 3, 15),
    deletedAt: gone,
  );

  final dinner = expense(
    'dinner',
    amount: vnd(500000),
    account: owned('visa'),
    occurredOn: CalendarDay(2027, 3, 16),
  );

  InstallmentPlan fridgePlan({
    int n = 6,
    String card = 'visa',
    DateTime? gone,
    CalendarDay? start,
  }) => InstallmentPlan(
    id: 'plan',
    transactionId: 'fridge',
    cardAccountId: card,
    n: n,
    startCycle: start ?? CalendarDay(2027, 3, 20),
    partAmount: installmentPartAmount(vnd(12000000), n),
    deletedAt: gone,
  );

  LedgerSnapshot ledger({
    List<Transaction>? transactions,
    List<InstallmentPlan>? plans,
  }) => LedgerSnapshot(
    accounts: [visa, bank],
    transactions: transactions ?? [fridge(), dinner],
    installmentPlans: plans ?? [fridgePlan()],
  );

  group('creditCardStatement with an installment', () {
    test('canonical: due 2,500,000, debt 12,500,000', () {
      final snapshot = ledger();
      final s = creditCardStatement(visa, snapshot, CalendarDay(2027, 3, 25))!;
      expect(s.cycleEnd, CalendarDay(2027, 3, 20));
      // The fridge leaves the cycle spend; its first part joins it.
      expect(s.spend, vnd(2500000));
      expect(s.amountDue, vnd(2500000));
      expect(creditCardDebt(accountBalance(visa, snapshot)), vnd(12500000));
    });

    test('the same expense without a plan counts in full', () {
      final s = creditCardStatement(
        visa,
        ledger(plans: const []),
        CalendarDay(2027, 3, 25),
      )!;
      expect(s.spend, vnd(12500000));
    });

    test('after a payment of 2,500,000 on 22/3: due 0, debt 10,000,000', () {
      final snapshot = LedgerSnapshot(
        accounts: [visa, bank],
        transactions: [
          fridge(),
          dinner,
          transfer(
            'pay',
            amount: vnd(2500000),
            from: owned('bank'),
            to: owned('visa'),
            occurredOn: CalendarDay(2027, 3, 22),
          ),
        ],
        installmentPlans: [fridgePlan()],
      );
      final s = creditCardStatement(visa, snapshot, CalendarDay(2027, 3, 25))!;
      expect(s.paid, vnd(2500000));
      expect(s.amountDue, vnd(0));
      expect(creditCardDebt(accountBalance(visa, snapshot)), vnd(10000000));
    });

    test('next cycle: 25/4 owes the second part, 2,000,000', () {
      final s = creditCardStatement(visa, ledger(), CalendarDay(2027, 4, 25))!;
      expect(s.cycleEnd, CalendarDay(2027, 4, 20));
      expect(s.spend, vnd(2000000));
      expect(s.amountDue, vnd(2000000));
    });

    test('done: no part is due once every cycle closed', () {
      final s = creditCardStatement(visa, ledger(), CalendarDay(2028, 1, 25))!;
      expect(s.spend, vnd(0));
      expect(s.amountDue, vnd(0));
    });

    test('a purchase after the closing day starts in the next cycle', () {
      final late = expense(
        'fridge',
        amount: vnd(12000000),
        account: owned('visa'),
        occurredOn: CalendarDay(2027, 3, 21),
      );
      final plans = [fridgePlan(start: CalendarDay(2027, 4, 20))];
      final snapshot = ledger(transactions: [late], plans: plans);
      expect(
        creditCardStatement(visa, snapshot, CalendarDay(2027, 3, 25))!.spend,
        vnd(0),
      );
      expect(
        creditCardStatement(visa, snapshot, CalendarDay(2027, 4, 25))!.spend,
        vnd(2000000),
      );
    });

    test('a part is due in a later cycle than the purchase', () {
      // The part of 20/4 joins the April cycle, which holds a dinner too.
      final april = expense(
        'april',
        amount: vnd(300000),
        account: owned('visa'),
        occurredOn: CalendarDay(2027, 4, 2),
      );
      final snapshot = ledger(transactions: [fridge(), dinner, april]);
      final s = creditCardStatement(visa, snapshot, CalendarDay(2027, 4, 25))!;
      expect(s.spend, vnd(2300000));
    });

    test('a deleted expense counts for nothing, plan or not', () {
      final snapshot = ledger(
        transactions: [
          fridge(gone: DateTime.utc(2027, 3, 16)),
          dinner,
        ],
      );
      final s = creditCardStatement(visa, snapshot, CalendarDay(2027, 3, 25))!;
      expect(s.spend, vnd(500000));
    });

    test('a plan on a deleted account counts for nothing', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account(
            'visa',
            type: AccountType.creditCard,
            statementDay: 20,
            dueDay: 5,
            deletedAt: DateTime.utc(2027, 3, 18),
          ),
          bank,
        ],
        transactions: [fridge(), dinner],
        installmentPlans: [fridgePlan()],
      );
      final s = creditCardStatement(
        snapshot.account('visa')!,
        snapshot,
        CalendarDay(2027, 3, 25),
      )!;
      expect(s.spend, vnd(0));
    });

    test('a deleted plan is ignored: the expense counts in full again', () {
      final snapshot = ledger(
        plans: [fridgePlan(gone: DateTime.utc(2027, 3, 18))],
      );
      final s = creditCardStatement(visa, snapshot, CalendarDay(2027, 3, 25))!;
      expect(s.spend, vnd(12500000));
    });

    test('a plan of another card does not count here', () {
      final snapshot = ledger(plans: [fridgePlan(card: 'other')]);
      final s = creditCardStatement(visa, snapshot, CalendarDay(2027, 4, 25))!;
      // The fridge has no plan of this card but its plan hides it from the
      // cycle spend; the part belongs to the other card.
      expect(s.spend, vnd(0));
    });

    test('the amount due never goes above the debt', () {
      final snapshot = LedgerSnapshot(
        accounts: [visa, bank],
        transactions: [
          fridge(),
          transfer(
            'pay',
            amount: vnd(11000000),
            from: owned('bank'),
            to: owned('visa'),
            occurredOn: CalendarDay(2027, 3, 10),
          ),
        ],
        installmentPlans: [fridgePlan()],
      );
      final s = creditCardStatement(visa, snapshot, CalendarDay(2027, 3, 25))!;
      expect(s.amountDue, vnd(1000000));
    });
  });

  group('cardInstallmentOf', () {
    test('canonical: paid 1/6, remaining 10,000,000 of 12,000,000', () {
      final entry = cardInstallmentOf(
        fridgePlan(),
        ledger(),
        CalendarDay(2027, 3, 25),
      )!;
      expect(entry.progress.paid, 1);
      expect(entry.progress.n, 6);
      expect(entry.progress.remaining, vnd(10000000));
      expect(entry.progress.total, vnd(12000000));
      expect(entry.expense.id, 'fridge');
    });

    test('done: 6 of 6 and nothing remains', () {
      final entry = cardInstallmentOf(
        fridgePlan(),
        ledger(),
        CalendarDay(2028, 1, 25),
      )!;
      expect(entry.progress.paid, 6);
      expect(entry.progress.remaining, vnd(0));
      expect(entry.progress.isDone, isTrue);
    });

    test('nothing for a deleted plan, a deleted or missing expense', () {
      final today = CalendarDay(2027, 3, 25);
      expect(
        cardInstallmentOf(
          fridgePlan(gone: DateTime.utc(2027, 3, 18)),
          ledger(),
          today,
        ),
        isNull,
      );
      expect(
        cardInstallmentOf(
          fridgePlan(),
          ledger(transactions: [fridge(gone: DateTime.utc(2027, 3, 16))]),
          today,
        ),
        isNull,
      );
      expect(
        cardInstallmentOf(fridgePlan(), ledger(transactions: [dinner]), today),
        isNull,
      );
    });

    test('nothing when the card has no statement day', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('visa', type: AccountType.creditCard),
          bank,
        ],
        transactions: [fridge()],
        installmentPlans: [fridgePlan()],
      );
      expect(
        cardInstallmentOf(fridgePlan(), snapshot, CalendarDay(2027, 3, 25)),
        isNull,
      );
    });
  });

  group('runningInstallments', () {
    test('lists the plans with a part still to close, newest first', () {
      final newer = expense(
        'phone',
        amount: vnd(6000000),
        account: owned('visa'),
        occurredOn: CalendarDay(2027, 3, 18),
      );
      final phonePlan = InstallmentPlan(
        id: 'plan2',
        transactionId: 'phone',
        cardAccountId: 'visa',
        n: 3,
        startCycle: CalendarDay(2027, 3, 20),
        partAmount: vnd(2000000),
      );
      final snapshot = ledger(
        transactions: [fridge(), newer],
        plans: [fridgePlan(), phonePlan],
      );
      final running = runningInstallments(
        visa,
        snapshot,
        CalendarDay(2027, 3, 25),
      );
      expect([for (final e in running) e.plan.id], ['plan2', 'plan']);
    });

    test('leaves out a finished plan', () {
      final running = runningInstallments(
        visa,
        ledger(),
        CalendarDay(2028, 1, 25),
      );
      expect(running, isEmpty);
    });

    test('leaves out plans of other cards', () {
      final running = runningInstallments(
        bank,
        ledger(),
        CalendarDay(2027, 3, 25),
      );
      expect(running, isEmpty);
    });
  });

  group('LedgerSnapshot installment plans', () {
    test('finds a plan by ID and the live plan of a transaction', () {
      final snapshot = ledger();
      expect(snapshot.installmentPlan('plan'), fridgePlan());
      expect(snapshot.planOfTransaction('fridge'), fridgePlan());
      expect(snapshot.planOfTransaction('dinner'), isNull);
    });

    test('a deleted plan is kept by ID but is no live plan', () {
      final gone = fridgePlan(gone: DateTime.utc(2027, 3, 18));
      final snapshot = ledger(plans: [gone]);
      expect(snapshot.installmentPlan('plan'), gone);
      expect(snapshot.planOfTransaction('fridge'), isNull);
      expect(snapshot.installmentPlans, hasLength(1));
    });
  });
}
