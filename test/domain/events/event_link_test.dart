import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_link.dart';
import 'package:our_money/domain/events/event_totals.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _today = CalendarDay(2026, 12, 13);
final DateTime _gone = DateTime.utc(2026, 12, 10);

Event _upcoming(String id, int day, {String? name}) => event(
  id,
  name: name ?? 'Sắp tới $id',
  startsOn: CalendarDay(2026, 12, day),
);

Event _past(String id, int day, {String? name}) =>
    event(id, name: name ?? 'Đã qua $id', startsOn: CalendarDay(2026, 11, day));

List<String> _ids(List<Event> events) => [for (final e in events) e.id];

void main() {
  group('pickableEvents', () {
    test('upcoming first (nearest first), then the 5 latest past ones, none '
        'deleted', () {
      final snapshot = LedgerSnapshot(
        events: [
          _upcoming('u-late', 30),
          _upcoming('u-soon', 15),
          for (var day = 1; day <= 7; day++) _past('p$day', day),
          _past('p-del', 28).copyWith(deletedAt: _gone),
        ],
      );

      expect(_ids(pickableEvents(snapshot, _today)), [
        'u-soon',
        'u-late',
        'p7',
        'p6',
        'p5',
        'p4',
        'p3',
      ]);
    });

    test('a household without events has an empty list', () {
      expect(pickableEvents(LedgerSnapshot(), _today), isEmpty);
    });
  });

  group('searchPickableEvents', () {
    final snapshot = LedgerSnapshot(
      events: [
        _upcoming('a', 15, name: 'Đám cưới Hà'),
        for (var day = 1; day <= 7; day++) _past('p$day', day),
        _past('old', 1, name: 'Tân gia chú Ba'),
        _past('gone', 2, name: 'Cưới đã xoá').copyWith(deletedAt: _gone),
      ],
    );

    test('an empty query gives the usual list', () {
      expect(
        _ids(searchPickableEvents(snapshot, _today, '  ')),
        _ids(pickableEvents(snapshot, _today)),
      );
    });

    test('finds without case or diacritics, over every live event', () {
      expect(_ids(searchPickableEvents(snapshot, _today, 'CUOI')), ['a']);
      expect(_ids(searchPickableEvents(snapshot, _today, 'tan gia')), ['old']);
      expect(searchPickableEvents(snapshot, _today, 'xoá'), isEmpty);
    });
  });

  group('pickableEventsForFilter', () {
    test('lists live events, then the deleted ones that are chosen', () {
      final snapshot = LedgerSnapshot(
        events: [
          _upcoming('live', 20),
          _past('del-chosen', 3).copyWith(deletedAt: _gone),
          _past('del-other', 4).copyWith(deletedAt: _gone),
        ],
      );

      expect(_ids(pickableEventsForFilter(snapshot, _today, {'del-chosen'})), [
        'live',
        'del-chosen',
      ]);
    });
  });

  group('eventLabelOf', () {
    final snapshot = LedgerSnapshot(
      events: [
        event('live', name: 'Cưới Hà'),
        event('dead', name: 'Cũ', deletedAt: _gone),
      ],
    );

    test('names the event, also a deleted one', () {
      final live = eventLabelOf(
        snapshot,
        expense('x', amount: vnd(1), eventId: 'live'),
      );
      final dead = eventLabelOf(
        snapshot,
        income('y', amount: vnd(1), eventId: 'dead'),
      );

      expect(
        live,
        const EventLabel(id: 'live', name: 'Cưới Hà', deleted: false),
      );
      expect(dead, const EventLabel(id: 'dead', name: 'Cũ', deleted: true));
    });

    test('is null without an event, for a transfer and for an unknown ID', () {
      expect(eventLabelOf(snapshot, expense('x', amount: vnd(1))), isNull);
      expect(eventLabelOf(snapshot, transfer('t', amount: vnd(1))), isNull);
      expect(
        eventLabelOf(snapshot, expense('x', amount: vnd(1), eventId: 'nope')),
        isNull,
      );
    });

    test('toString holds no name', () {
      expect(
        const EventLabel(id: 'e', name: 'Cưới Hà', deleted: false).toString(),
        isNot(contains('Cưới')),
      );
    });
  });

  group('plannedUnrecordedCosts', () {
    final planned = event(
      'E',
      budgetItems: const [
        EventBudgetItem(
          id: 'i1',
          label: 'Tiệc',
          amount: Money(30000000, 'VND'),
          categoryId: 'hall',
        ),
        EventBudgetItem(
          id: 'i2',
          label: 'Hoa',
          amount: Money(2000000, 'VND'),
          categoryId: 'flowers',
        ),
        EventBudgetItem(
          id: 'i3',
          label: 'Lì xì',
          amount: Money(1000000, 'VND'),
        ),
      ],
    );

    EventTotals totalsOf(List<Transaction> transactions) {
      final snapshot = _snapshot(planned, transactions);
      return eventTotals(planned, snapshot, mainCurrency: 'VND');
    }

    test('every item is unrecorded while the event has no expense', () {
      final snapshot = _snapshot(planned, const []);
      final costs = plannedUnrecordedCosts(
        planned,
        totalsOf(const []),
        snapshot,
      );

      expect([for (final c in costs) c.itemId], ['i1', 'i2', 'i3']);
      expect(costs.first.label, 'Tiệc');
      expect(costs.first.amount, vnd(30000000));
      expect(costs.first.categoryId, 'hall');
    });

    test("an expense of the item's category records it; one without a "
        'category stays planned', () {
      final transactions = [
        expense('x', amount: vnd(31000000), categoryId: 'hall', eventId: 'E'),
      ];
      final snapshot = _snapshot(planned, transactions);

      final costs = plannedUnrecordedCosts(
        planned,
        totalsOf(transactions),
        snapshot,
      );

      expect([for (final c in costs) c.itemId], ['i2', 'i3']);
    });

    test('an expense of another event, or none linked, does not count', () {
      final transactions = [
        expense('x', amount: vnd(1), categoryId: 'hall'),
        expense('y', amount: vnd(1), categoryId: 'hall', eventId: 'other'),
      ];
      final snapshot = _snapshot(planned, transactions);

      expect(
        plannedUnrecordedCosts(planned, totalsOf(transactions), snapshot),
        hasLength(3),
      );
    });

    test('a category that took over a deleted one counts as the same', () {
      final transactions = [
        expense('x', amount: vnd(5), categoryId: 'old-flowers', eventId: 'E'),
      ];
      final snapshot = LedgerSnapshot(
        accounts: [account('A')],
        categories: [
          category('hall'),
          category('flowers'),
          category('old-flowers', deletedAt: _gone, replacedBy: 'flowers'),
        ],
        transactions: transactions,
        events: [planned],
      );

      final costs = plannedUnrecordedCosts(
        planned,
        eventTotals(planned, snapshot, mainCurrency: 'VND'),
        snapshot,
      );

      expect([for (final c in costs) c.itemId], ['i1', 'i3']);
    });
  });
}

LedgerSnapshot _snapshot(Event e, List<Transaction> transactions) =>
    LedgerSnapshot(
      accounts: [account('A')],
      categories: [category('hall'), category('flowers'), category('food')],
      transactions: transactions,
      events: [e],
    );
