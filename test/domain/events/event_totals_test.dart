import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/event_summary.dart'
    show goldReconcileRows;
import 'package:our_money/domain/events/event_totals.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final DateTime _gone = DateTime.utc(2026, 12);

EventTotals _totals(
  Event e, {
  List<Transaction> transactions = const [],
  List<EventGuest> guests = const [],
  List<Event>? events,
}) => eventTotals(
  e,
  LedgerSnapshot(
    accounts: [
      account('A'),
      account('B'),
      account('gone', deletedAt: _gone),
    ],
    categories: [
      category('food'),
      category('hall'),
      category('old', deletedAt: _gone, replacedBy: 'hall'),
      category('gift', kind: CategoryKind.income),
    ],
    transactions: transactions,
    events: events ?? [e],
    eventGuests: guests,
  ),
  mainCurrency: 'VND',
);

void main() {
  final wedding = event('E');

  group('Thu, Chi and Tổng', () {
    test('income, spent and net = income - spent, signed', () {
      final totals = _totals(
        wedding,
        transactions: [
          income('i1', amount: vnd(5000000), eventId: 'E', categoryId: 'gift'),
          income('i2', amount: vnd(1000000), eventId: 'E', categoryId: 'gift'),
          expense('e1', amount: vnd(2000000), eventId: 'E'),
          expense('e2', amount: vnd(500000), eventId: 'E'),
        ],
      );
      expect(totals.income, vnd(6000000));
      expect(totals.spent, vnd(2500000));
      expect(totals.net, vnd(3500000));
    });

    test('a negative net is negative, nothing at all is zero', () {
      expect(
        _totals(
          wedding,
          transactions: [expense('e1', amount: vnd(100), eventId: 'E')],
        ).net,
        vnd(-100),
      );
      final empty = _totals(wedding);
      expect(empty.income, vnd(0));
      expect(empty.spent, vnd(0));
      expect(empty.net, vnd(0));
      expect(empty.guestCount, 0);
      expect(empty.attendeeCount, 0);
      expect(empty.spentByCategory, isEmpty);
      expect(empty.giftByRelation, isEmpty);
      expect(empty.budgetVsActual, isEmpty);
    });

    test('a refund (a negative expense) comes off the spent', () {
      final totals = _totals(
        wedding,
        transactions: [
          expense('e1', amount: vnd(2000000), eventId: 'E'),
          expense('e2', amount: vnd(-300000), eventId: 'E'),
        ],
      );
      expect(totals.spent, vnd(1700000));
      expect(totals.spentByCategory, {'food': vnd(1700000)});
    });

    test('a secondary currency goes through the stored fx_to_main', () {
      final totals = _totals(
        wedding,
        transactions: [
          expense(
            'e1',
            amount: usd(1000),
            fxToMain: '25000',
            eventId: 'E',
            account: owned('A'),
          ),
          income(
            'i1',
            amount: usd(200),
            fxToMain: '24000',
            eventId: 'E',
            categoryId: 'gift',
          ),
          // No rate: left out rather than guessed.
          expense('e2', amount: usd(500), eventId: 'E'),
        ],
      );
      expect(totals.spent, vnd(250000));
      expect(totals.income, vnd(48000));
    });

    test('other events, no event, deleted and fee records do not count', () {
      final totals = _totals(
        wedding,
        transactions: [
          expense('e1', amount: vnd(100), eventId: 'E'),
          expense('other', amount: vnd(1000), eventId: 'F'),
          expense('none', amount: vnd(10000)),
          expense('del', amount: vnd(100000), eventId: 'E', deletedAt: _gone),
          expense(
            'on-gone-account',
            amount: vnd(1000000),
            eventId: 'E',
            account: owned('gone'),
          ),
          fee('fee', transferId: 't', amount: vnd(7), account: owned('A')),
          expense(
            'fee2',
            amount: vnd(9),
            eventId: 'E',
            feeOf: 't',
            origin: TransactionOrigin.fee,
          ),
          transfer('t', amount: vnd(50)),
        ],
      );
      expect(totals.spent, vnd(100));
      expect(totals.income, vnd(0));
    });

    test('the category is the one standing for it now', () {
      final totals = _totals(
        wedding,
        transactions: [
          expense('e1', amount: vnd(100), eventId: 'E'),
          expense('e2', amount: vnd(200), eventId: 'E', categoryId: 'old'),
          expense('e3', amount: vnd(300), eventId: 'E', categoryId: 'hall'),
        ],
      );
      expect(totals.spentByCategory, {'food': vnd(100), 'hall': vnd(500)});
    });
  });

  group('budget', () {
    test('no budget: nothing left and nothing over', () {
      final totals = _totals(
        wedding,
        transactions: [expense('e1', amount: vnd(100), eventId: 'E')],
      );
      expect(totals.budgetRemaining, isNull);
      expect(totals.budgetOver, isNull);
    });

    test('within the budget: the rest; above it: the excess', () {
      final within = _totals(
        event('E', budget: vnd(1000)),
        transactions: [expense('e1', amount: vnd(400), eventId: 'E')],
      );
      expect(within.budgetRemaining, vnd(600));
      expect(within.budgetOver, vnd(0));
      final over = _totals(
        event('E', budget: vnd(1000)),
        transactions: [expense('e1', amount: vnd(1300), eventId: 'E')],
      );
      expect(over.budgetRemaining, vnd(0));
      expect(over.budgetOver, vnd(300));
    });

    test('budget against actual per category of the items', () {
      final budgeted = event(
        'E',
        budget: vnd(10000),
        budgetItems: const [
          EventBudgetItem(
            id: 'a',
            label: 'Hall',
            amount: Money(3000, 'VND'),
            categoryId: 'hall',
          ),
          EventBudgetItem(
            id: 'b',
            label: 'Old hall',
            amount: Money(1000, 'VND'),
            categoryId: 'old',
          ),
          EventBudgetItem(
            id: 'c',
            label: 'Food',
            amount: Money(2000, 'VND'),
            categoryId: 'food',
          ),
          EventBudgetItem(id: 'd', label: 'Other', amount: Money(500, 'VND')),
        ],
      );
      final totals = _totals(
        budgeted,
        transactions: [
          expense('e1', amount: vnd(3500), eventId: 'E', categoryId: 'hall'),
          expense('e2', amount: vnd(100), eventId: 'E', categoryId: 'misc'),
        ],
      );
      expect(totals.budgetVsActual, [
        EventBudgetVsActual(
          categoryId: 'hall',
          planned: vnd(4000),
          actual: vnd(3500),
        ),
        EventBudgetVsActual(
          categoryId: 'food',
          planned: vnd(2000),
          actual: vnd(0),
        ),
      ]);
    });
  });

  group('guests and Tiền mừng', () {
    test('gift total, difference with the recorded income, counts', () {
      final totals = _totals(
        wedding,
        transactions: [
          income('i1', amount: vnd(1500000), eventId: 'E', categoryId: 'gift'),
        ],
        guests: [
          eventGuest(
            'g1',
            gift: vnd(1000000),
            attendance: GuestAttendance.yes,
            companions: 2,
          ),
          eventGuest('g2', gift: vnd(2000000), attendance: GuestAttendance.no),
          eventGuest(
            'g3',
            attendance: GuestAttendance.yes,
            companions: 1,
            giftInKind: 'Nhẫn vàng 1 chỉ',
          ),
          eventGuest('g4'),
        ],
      );
      expect(totals.guestGiftTotal, vnd(3000000));
      expect(totals.giftDifference, vnd(1500000));
      expect(totals.guestCount, 4);
      expect(totals.attendeeCount, 5);
    });

    test('an in-kind gift counts in no total', () {
      final totals = _totals(
        wedding,
        guests: [eventGuest('g1', giftInKind: 'Vàng 2 chỉ, trị giá 14 triệu')],
      );
      expect(totals.guestGiftTotal, vnd(0));
      expect(totals.income, vnd(0));
      expect(totals.giftByRelation, isEmpty);
    });

    test('deleted guests, guests of other events and other currencies', () {
      final totals = _totals(
        wedding,
        guests: [
          eventGuest('g1', gift: vnd(100)),
          eventGuest('g2', gift: vnd(200), deletedAt: _gone),
          eventGuest('g3', gift: vnd(400), eventId: 'F'),
          eventGuest('g4', gift: usd(500)),
        ],
      );
      expect(totals.guestGiftTotal, vnd(100));
      expect(totals.guestCount, 2);
    });

    test('the guests of a deleted event do not count', () {
      final deleted = event('E', deletedAt: _gone);
      final totals = _totals(deleted, guests: [eventGuest('g1', gift: vnd(9))]);
      expect(totals.guestGiftTotal, vnd(0));
      expect(totals.guestCount, 0);
      // Deleted in the snapshot, while the caller holds an old copy.
      final stale = _totals(
        wedding,
        events: [deleted],
        guests: [eventGuest('g1', gift: vnd(9))],
      );
      expect(stale.guestCount, 0);
    });

    test('the transactions of a deleted event still count', () {
      final totals = _totals(
        event('E', deletedAt: _gone),
        transactions: [expense('e1', amount: vnd(100), eventId: 'E')],
      );
      expect(totals.spent, vnd(100));
    });

    test('gifts by relation, without case and spaces', () {
      final totals = _totals(
        wedding,
        guests: [
          eventGuest('g1', gift: vnd(100)),
          eventGuest('g2', relation: ' họ hàng ', gift: vnd(200)),
          eventGuest('g3', relation: 'Bạn bè', gift: vnd(50)),
          eventGuest('g4', relation: 'Bạn bè'),
        ],
      );
      expect(totals.giftByRelation, {'Họ hàng': vnd(300), 'Bạn bè': vnd(50)});
    });
  });

  group('gift gold (Story 16.5)', () {
    const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
    const pnj = 'XAU-LUONG-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';

    EventTotals goldTotals({
      List<Transaction> transactions = const [],
      List<EventGuest> guests = const [],
      bool withAccounts = true,
    }) => eventTotals(
      wedding,
      LedgerSnapshot(
        accounts: [
          account('A'),
          if (withAccounts) ...[
            account(
              'Gdel',
              type: AccountType.gold,
              initialBalance: const Money(0, sjc),
              deletedAt: _gone,
            ),
            account(
              'G1',
              type: AccountType.gold,
              initialBalance: const Money(0, sjc),
            ),
            account(
              'G2',
              type: AccountType.gold,
              initialBalance: const Money(0, pnj),
            ),
          ],
        ],
        categories: [category('gift', kind: CategoryKind.income)],
        transactions: transactions,
        events: [wedding],
        eventGuests: guests,
      ),
      mainCurrency: 'VND',
    );

    Transaction goldIncome(
      String id,
      String account,
      Money amount, {
      String rate = '7000000',
      String? eventId = 'E',
    }) => income(
      id,
      amount: amount,
      account: owned(account),
      categoryId: 'gift',
      fxToMain: rate,
      eventId: eventId,
    );

    test('two gold types: listed per code in the order they appear, nothing '
        'recorded', () {
      final totals = goldTotals(
        guests: [
          eventGuest('g1', giftGold: const Money(200, sjc)),
          eventGuest('g2', giftGold: const Money(100, sjc)),
          eventGuest('g3', giftGold: const Money(1000, pnj)),
          eventGuest('g4'),
        ],
      );
      expect(totals.gold.map((row) => row.code), [sjc, pnj]);
      expect(totals.gold[0].listed, const Money(300, sjc));
      expect(totals.gold[0].recorded, const Money(0, sjc));
      expect(totals.gold[0].difference, const Money(300, sjc));
      expect(totals.gold[1].listed, const Money(1000, pnj));
      expect(totals.gold[1].difference, const Money(1000, pnj));
    });

    test('a positive difference: list 5 chi, recorded 3 chi', () {
      final totals = goldTotals(
        guests: [eventGuest('g1', giftGold: const Money(500, sjc))],
        transactions: [goldIncome('i1', 'G1', const Money(300, sjc))],
      );
      expect(totals.gold.single.difference, const Money(200, sjc));
      expect(totals.gold.single.recorded, const Money(300, sjc));
    });

    test('a negative difference: the book holds more than the list', () {
      final totals = goldTotals(
        guests: [eventGuest('g1', giftGold: const Money(200, sjc))],
        transactions: [goldIncome('i1', 'G1', const Money(300, sjc))],
      );
      expect(totals.gold.single.difference, const Money(-100, sjc));
    });

    test('gold income counts in Thu and Tổng at its stored rate, and never '
        'shrinks the cash difference', () {
      final totals = goldTotals(
        guests: [
          eventGuest('g1', gift: vnd(1000000), giftGold: const Money(100, sjc)),
        ],
        transactions: [
          // 1 chi at 7.000.000 per chi.
          goldIncome('i1', 'G1', const Money(100, sjc)),
          income('i2', amount: vnd(400000), categoryId: 'gift', eventId: 'E'),
        ],
      );
      expect(totals.income, vnd(7400000));
      expect(totals.net, vnd(7400000));
      expect(totals.goldIncome, vnd(7000000));
      expect(totals.cashIncome, vnd(400000));
      expect(totals.guestGiftTotal, vnd(1000000));
      expect(totals.giftDifference, vnd(600000));
      expect(totals.gold.single.difference, const Money(0, sjc));
    });

    test('a gold expense or a transfer is not recorded gift gold', () {
      final totals = goldTotals(
        guests: [eventGuest('g1', giftGold: const Money(200, sjc))],
        transactions: [
          expense(
            'e1',
            amount: const Money(50, sjc),
            account: owned('G1'),
            fxToMain: '7000000',
            eventId: 'E',
          ),
        ],
      );
      expect(totals.gold.single.recorded, const Money(0, sjc));
    });

    test('a gold income of another event or of a deleted account '
        'is left out (another member private fund is not in the snapshot)', () {
      final totals = goldTotals(
        guests: [eventGuest('g1', giftGold: const Money(200, sjc))],
        transactions: [
          goldIncome('i1', 'G1', const Money(100, sjc), eventId: 'other'),
          goldIncome('i2', 'Gdel', const Money(100, sjc)),
        ],
      );
      expect(totals.gold.single.recorded, const Money(0, sjc));
      expect(totals.income, vnd(0));
    });

    test('guests that are deleted do not count; cash totals ignore gold', () {
      final totals = goldTotals(
        guests: [
          eventGuest(
            'g1',
            gift: vnd(100),
            giftGold: const Money(200, sjc),
            deletedAt: _gone,
          ),
          eventGuest('g2', gift: vnd(50), giftGold: const Money(100, sjc)),
        ],
      );
      expect(totals.gold.single.listed, const Money(100, sjc));
      expect(totals.guestGiftTotal, vnd(50));
      expect(totals.giftByRelation, {'Họ hàng': vnd(50)});
    });

    test('a gold income with no guest gold is recorded only', () {
      final totals = goldTotals(
        transactions: [goldIncome('i1', 'G1', const Money(100, sjc))],
      );
      expect(totals.gold.single.listed, const Money(0, sjc));
      expect(totals.gold.single.recorded, const Money(100, sjc));
      expect(goldReconcileRows(totals), isEmpty);
    });
  });
}
