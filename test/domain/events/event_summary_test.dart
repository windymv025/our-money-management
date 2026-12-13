import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/event_summary.dart';
import 'package:our_money/domain/events/event_totals.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

LedgerSnapshot _snapshot({
  List<Transaction> transactions = const [],
  List<EventGuest> guests = const [],
  Event? e,
}) => LedgerSnapshot(
  accounts: [account('A')],
  categories: [
    category('food'),
    category('hall'),
    category('old', deletedAt: DateTime.utc(2026, 12), replacedBy: 'hall'),
    category('gift', kind: CategoryKind.income),
    category('red', kind: CategoryKind.income),
  ],
  transactions: transactions,
  events: [e ?? event('E')],
  eventGuests: guests,
);

EventTotals _totals(LedgerSnapshot snapshot, {Event? e}) =>
    eventTotals(e ?? event('E'), snapshot, mainCurrency: 'VND');

void main() {
  group('summaryNetState', () {
    test('none without a Thu or a Chi, even with guests', () {
      final snapshot = _snapshot(guests: [eventGuest('g1', gift: vnd(100))]);
      expect(summaryNetState(_totals(snapshot)), SummaryNetState.none);
    });

    test('positive, negative and zero by Thu - Chi', () {
      SummaryNetState state(List<Transaction> transactions) =>
          summaryNetState(_totals(_snapshot(transactions: transactions)));
      expect(
        state([
          income('i', amount: vnd(500), eventId: 'E', categoryId: 'gift'),
        ]),
        SummaryNetState.positive,
      );
      expect(
        state([expense('e', amount: vnd(500), eventId: 'E')]),
        SummaryNetState.negative,
      );
      expect(
        state([
          income('i', amount: vnd(500), eventId: 'E', categoryId: 'gift'),
          expense('e', amount: vnd(500), eventId: 'E'),
        ]),
        SummaryNetState.zero,
      );
    });
  });

  group('splitGiftDifference', () {
    test('no split unless guests gave both cash and by transfer', () {
      final onlyCash = [
        eventGuest('g1', gift: vnd(100), giftVia: GiftVia.cash),
        eventGuest('g2', gift: vnd(50)),
      ];
      expect(splitGiftDifference(onlyCash, vnd(150)), isNull);
      expect(splitGiftDifference(const [], vnd(150)), isNull);
    });

    test('no split for a difference of 0 or less', () {
      final guests = [
        eventGuest('g1', gift: vnd(100), giftVia: GiftVia.cash),
        eventGuest('g2', gift: vnd(50), giftVia: GiftVia.transfer),
      ];
      expect(splitGiftDifference(guests, vnd(0)), isNull);
      expect(splitGiftDifference(guests, vnd(-5)), isNull);
    });

    test('the whole, the cash part and the transfer part, capped', () {
      final guests = [
        eventGuest('g1', gift: vnd(100), giftVia: GiftVia.cash),
        eventGuest('g2', gift: vnd(40), giftVia: GiftVia.cash),
        eventGuest('g3', gift: vnd(300), giftVia: GiftVia.transfer),
        eventGuest('g4', gift: vnd(999), deletedAt: DateTime.utc(2026, 12)),
        eventGuest(
          'g5',
          gift: vnd(777),
          giftVia: GiftVia.transfer,
          deletedAt: DateTime.utc(2026, 12),
        ),
      ];
      final split = splitGiftDifference(guests, vnd(250))!;
      expect(split.whole, vnd(250));
      expect(split.cash, vnd(140));
      expect(split.transfer, vnd(250));
      expect(split.toString(), isNot(contains('250')));
    });
  });

  test('a part equal to the whole is not offered again', () {
    final guests = [
      eventGuest('g1', gift: vnd(100), giftVia: GiftVia.cash),
      eventGuest('g2', gift: vnd(300), giftVia: GiftVia.transfer),
    ];
    final partly = splitGiftDifference(guests, vnd(150))!;
    expect(partly.offersCash, isTrue);
    expect(partly.offersTransfer, isFalse);
    expect(partly.hasChoice, isTrue);
    final capped = splitGiftDifference(guests, vnd(50))!;
    expect(capped.hasChoice, isFalse);
  });

  group('lastGiftCategoryId', () {
    test('the category of the latest income of the event', () {
      final snapshot = _snapshot(
        transactions: [
          income(
            'i1',
            amount: vnd(1),
            eventId: 'E',
            categoryId: 'gift',
            occurredAt: DateTime.utc(2026, 12),
          ),
          income(
            'i2',
            amount: vnd(1),
            eventId: 'E',
            categoryId: 'red',
            occurredAt: DateTime.utc(2026, 12, 2),
          ),
          income(
            'i3',
            amount: vnd(1),
            eventId: 'other',
            categoryId: 'gift',
            occurredAt: DateTime.utc(2026, 12, 3),
          ),
          income(
            'i4',
            amount: vnd(1),
            eventId: 'E',
            categoryId: 'gift',
            occurredAt: DateTime.utc(2026, 12, 4),
            deletedAt: DateTime.utc(2026, 12, 5),
          ),
        ],
      );
      expect(lastGiftCategoryId(snapshot, 'E'), 'red');
    });

    test('null without an income; a deleted category is resolved', () {
      expect(
        lastGiftCategoryId(
          _snapshot(
            transactions: [expense('e', amount: vnd(1), eventId: 'E')],
          ),
          'E',
        ),
        isNull,
      );
      expect(
        lastGiftCategoryId(
          _snapshot(
            transactions: [
              income('i', amount: vnd(1), eventId: 'E', categoryId: 'old'),
            ],
          ),
          'E',
        ),
        'hall',
      );
    });
  });

  group('chartCategoryShares', () {
    test('the largest first with whole percents and chart colours', () {
      final totals = _totals(
        _snapshot(
          transactions: [
            expense('e1', amount: vnd(1000), eventId: 'E'),
            expense('e2', amount: vnd(3000), eventId: 'E', categoryId: 'hall'),
            expense('e3', amount: vnd(-10), eventId: 'E', categoryId: 'old'),
          ],
        ),
      );
      final shares = chartCategoryShares(totals);
      expect([for (final s in shares) s.id], ['hall', 'food']);
      expect([for (final s in shares) s.amount], [2990, 1000]);
      expect(shares.map((s) => s.percent).fold(0, (a, b) => a + b!), 100);
      expect(shares[0].slot, const ChartSlot(0));
      expect(shares[1].slot, const ChartSlot(1));
      expect(shares.first.toString(), isNot(contains('2990')));
    });

    test('empty without a Chi; a category at 0 or less is left out', () {
      expect(chartCategoryShares(_totals(_snapshot())), isEmpty);
      final refund = _totals(
        _snapshot(
          transactions: [expense('e', amount: vnd(-50), eventId: 'E')],
        ),
      );
      expect(chartCategoryShares(refund), isEmpty);
    });

    test('the 9th slice takes chart-1 again, hatched', () {
      final categories = [for (var i = 0; i < 9; i++) category('c$i')];
      final snapshot = LedgerSnapshot(
        accounts: [account('A')],
        categories: categories,
        transactions: [
          for (var i = 0; i < 9; i++)
            expense(
              'e$i',
              amount: vnd(1000 - i),
              eventId: 'E',
              categoryId: 'c$i',
            ),
        ],
        events: [event('E')],
      );
      final shares = chartCategoryShares(_totals(snapshot));
      expect(shares[8].slot, const ChartSlot(0, hatched: true));
    });
  });

  group('relationGiftRows', () {
    test('count and total by relation, the largest first', () {
      final guests = [
        eventGuest('g1', gift: vnd(100)),
        eventGuest('g2', relation: 'họ hàng ', gift: vnd(200)),
        eventGuest('g3', relation: 'Bạn bè', gift: vnd(500)),
        eventGuest('g4', relation: 'Bạn bè', gift: vnd(0)),
        eventGuest('g5', relation: '', gift: vnd(10)),
        eventGuest(
          'g6',
          relation: 'Bạn bè',
          gift: vnd(9),
          deletedAt: DateTime.utc(2026),
        ),
      ];
      final totals = _totals(_snapshot(guests: [for (final g in guests) g]));
      final rows = relationGiftRows(totals, guests);
      expect([for (final r in rows) r.relation], ['Bạn bè', 'Họ hàng', '']);
      expect([for (final r in rows) r.guestCount], [1, 2, 1]);
      expect([for (final r in rows) r.total], [vnd(500), vnd(300), vnd(10)]);
      expect(rows.first.toString(), isNot(contains('Bạn')));
    });

    test('none without gift money', () {
      expect(relationGiftRows(_totals(_snapshot()), const []), isEmpty);
    });
  });

  test('overPlanCount counts the lines whose cost is above the plan', () {
    expect(
      overPlanCount([
        EventBudgetVsActual(categoryId: 'a', planned: vnd(10), actual: vnd(11)),
        EventBudgetVsActual(categoryId: 'b', planned: vnd(10), actual: vnd(10)),
      ]),
      1,
    );
  });

  test('1,000 guests and 200 expenses: eventTotals in under a second', () {
    final guests = [
      for (var i = 0; i < 1000; i++)
        eventGuest(
          'g$i',
          relation: 'r${i % 7}',
          gift: vnd(100000 + i),
          attendance: GuestAttendance.yes,
          companions: i % 3,
        ),
    ];
    final snapshot = _snapshot(
      guests: guests,
      transactions: [
        for (var i = 0; i < 200; i++)
          expense(
            'e$i',
            amount: vnd(1000 + i),
            eventId: 'E',
            categoryId: i.isEven ? 'food' : 'hall',
          ),
      ],
    );
    final watch = Stopwatch()..start();
    final totals = _totals(snapshot);
    final rows = relationGiftRows(totals, guests);
    final shares = chartCategoryShares(totals);
    watch.stop();
    expect(totals.guestCount, 1000);
    expect(rows, hasLength(7));
    expect(shares, hasLength(2));
    expect(watch.elapsedMilliseconds, lessThan(1000));
  });

  group('gift gold (Story 16.5)', () {
    const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
    const pnj = 'XAU-LUONG-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';

    test('goldRecordAccounts lists the gold accounts of the type, the own '
        'private fund in it, and nothing hidden from new transactions', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('cash'),
          account(
            'g1',
            name: 'Vàng nhà',
            type: AccountType.gold,
            initialBalance: const Money(0, sjc),
          ),
          account(
            'fund',
            name: 'Quỹ vàng của tôi',
            type: AccountType.fund,
            initialBalance: const Money(0, sjc),
            visibility: const AccountVisibility.private('m1'),
          ),
          account(
            'other',
            type: AccountType.gold,
            initialBalance: const Money(0, pnj),
          ),
          account(
            'gone',
            type: AccountType.gold,
            initialBalance: const Money(0, sjc),
            deletedAt: DateTime.utc(2026, 12),
          ),
        ],
      );
      expect(
        goldRecordAccounts(snapshot, sjc).map((a) => a.id),
        unorderedEquals(['g1', 'fund']),
      );
      expect(goldRecordAccounts(snapshot, pnj).map((a) => a.id), ['other']);
      expect(goldRecordAccounts(snapshot, 'VND'), isNot(contains('g1')));
    });

    test('goldReconcileRows keeps the codes the guest list holds', () {
      final totals = eventTotals(
        event('E'),
        LedgerSnapshot(
          events: [event('E')],
          eventGuests: [eventGuest('g1', giftGold: const Money(500, sjc))],
        ),
        mainCurrency: 'VND',
      );
      final rows = goldReconcileRows(totals);
      expect(rows.single.code, sjc);
      expect(rows.single.difference, const Money(500, sjc));
    });
  });
}
