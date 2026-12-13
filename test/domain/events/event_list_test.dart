import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_list.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/trash.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  final today = CalendarDay(2026, 12, 13);

  group('eventTimeStatus', () {
    test('a planned event before, on and after its days', () {
      expect(
        eventTimeStatus(event('a', startsOn: CalendarDay(2026, 12, 20)), today),
        EventTimeStatus.upcoming,
      );
      expect(
        eventTimeStatus(event('a', startsOn: today), today),
        EventTimeStatus.ongoing,
      );
      expect(
        eventTimeStatus(
          event(
            'a',
            startsOn: CalendarDay(2026, 12, 12),
            endsOn: CalendarDay(2026, 12, 14),
          ),
          today,
        ),
        EventTimeStatus.ongoing,
      );
      expect(
        eventTimeStatus(event('a', startsOn: CalendarDay(2026, 12, 12)), today),
        EventTimeStatus.past,
      );
    });

    test('done is done, whatever the days', () {
      expect(
        eventTimeStatus(
          event(
            'a',
            status: EventStatus.done,
            startsOn: CalendarDay(2026, 12, 30),
          ),
          today,
        ),
        EventTimeStatus.done,
      );
    });
  });

  group('groupEvents', () {
    test('upcoming: the nearest first; past: the latest first', () {
      final groups = groupEvents([
        event('far', startsOn: CalendarDay(2027, 1, 10)),
        event('near', startsOn: CalendarDay(2026, 12, 14)),
        event('now', startsOn: today),
        event('old', startsOn: CalendarDay(2026, 6, 1)),
        event('newer', startsOn: CalendarDay(2026, 12, 1)),
        event(
          'done-future',
          status: EventStatus.done,
          startsOn: CalendarDay(2027, 3, 1),
        ),
        event(
          'long',
          startsOn: CalendarDay(2026, 12, 1),
          endsOn: CalendarDay(2026, 12, 12),
        ),
      ], today);
      expect(groups.upcoming.map((e) => e.id), ['now', 'near', 'far']);
      expect(groups.past.map((e) => e.id), [
        'done-future',
        'long',
        'newer',
        'old',
      ]);
    });

    test('a multi-day event stays upcoming until its last day is over', () {
      final groups = groupEvents([
        event(
          'trip',
          startsOn: CalendarDay(2026, 12, 11),
          endsOn: CalendarDay(2026, 12, 13),
        ),
      ], today);
      expect(groups.upcoming.map((e) => e.id), ['trip']);
      expect(groups.past, isEmpty);
    });

    test('equal groups are ==, and toString hides the names', () {
      final a = groupEvents([event('a')], today);
      final b = groupEvents([event('a')], today);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.toString(), isNot(contains('Đám cưới')));
      expect(groupEvents(const [], today).isEmpty, isTrue);
      expect(const EventList(), const EventList());
    });
  });

  group('liveEvents and deletedEvents', () {
    final now = DateTime.utc(2026, 12, 13, 12);
    final snapshot = LedgerSnapshot(
      events: [
        event('live'),
        event('recent', deletedAt: now.subtract(const Duration(days: 1))),
        event('older', deletedAt: now.subtract(const Duration(days: 10))),
        event('expired', deletedAt: now.subtract(const Duration(days: 31))),
      ],
    );

    test('liveEvents leaves out every deleted event', () {
      expect(liveEvents(snapshot).map((e) => e.id), ['live']);
    });

    test('deletedEvents: restorable only, the latest delete first', () {
      expect(deletedEvents(snapshot, now: now).map((e) => e.id), [
        'recent',
        'older',
      ]);
    });
  });

  group('canRestoreEvent and eventRestoreDaysLeft', () {
    final now = DateTime.utc(2026, 12, 13, 12);

    test('30 days right after the delete, 1 with an hour left, then none', () {
      final fresh = event('a', deletedAt: now);
      expect(canRestoreEvent(fresh, now), isTrue);
      expect(eventRestoreDaysLeft(fresh, now), 30);
      final late = now.add(const Duration(days: 29, hours: 23));
      expect(canRestoreEvent(fresh, late), isTrue);
      expect(eventRestoreDaysLeft(fresh, late), 1);
      final over = now.add(const Duration(days: 30));
      expect(canRestoreEvent(fresh, over), isFalse);
      expect(eventRestoreDaysLeft(fresh, over), 0);
    });

    test('an event that is not deleted cannot be restored', () {
      final live = event('a');
      expect(canRestoreEvent(live, now), isFalse);
      expect(eventRestoreDaysLeft(live, now), 0);
    });
  });

  group('linkedTransactionCount', () {
    test('counts the live income and expense linked to the event', () {
      const vnd = Money(1000, 'VND');
      final snapshot = LedgerSnapshot(
        transactions: [
          income('i1', amount: vnd, eventId: 'E'),
          expense('e1', amount: vnd, eventId: 'E'),
          expense('e2', amount: vnd, eventId: 'other'),
          expense('e3', amount: vnd),
          expense('gone', amount: vnd, eventId: 'E', deletedAt: fixedMoment),
        ],
      );
      expect(linkedTransactionCount(snapshot, 'E'), 2);
      expect(linkedTransactionCount(snapshot, 'none'), 0);
    });
  });
}
