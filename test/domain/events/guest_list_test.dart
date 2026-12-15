// The guest list of an event (Story 15.4): filter, sort, summary, defaults,
// duplicate names, name suggestions and the guest lookup of the event list.

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/guest_list.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import '../../support/ledger_fixtures.dart';

LedgerSnapshot _snapshot({
  required List<Event> events,
  required List<EventGuest> guests,
}) => LedgerSnapshot(events: events, eventGuests: guests);

List<String> _ids(List<EventGuest> guests) => [
  for (final guest in guests) guest.id,
];

void main() {
  final guests = [
    eventGuest(
      'g1',
      name: 'Nguyễn Văn An',
      gift: vnd(500000),
      attendance: GuestAttendance.yes,
      companions: 2,
    ),
    eventGuest(
      'g2',
      name: 'Bùi Thị Ánh',
      relation: 'bạn bè',
      gift: vnd(1000000),
      attendance: GuestAttendance.no,
      note: 'Đi xa',
    ),
    eventGuest(
      'g3',
      name: 'Đỗ Minh',
      relation: 'Bạn bè',
      gift: vnd(0),
      giftInKind: '1 bộ chén',
    ),
  ];

  group('filterAndSortGuests', () {
    test('searches name, relation and note without case or diacritics', () {
      List<String> find(String query) =>
          _ids(filterAndSortGuests(guests, filter: GuestFilter(query: query)));
      expect(find('nguyen van'), ['g1']);
      expect(find('ANH'), ['g2']);
      expect(find('do minh'), ['g3']);
      expect(find('ho hang'), ['g1']);
      expect(find('di xa'), ['g2']);
      expect(find('  '), hasLength(3));
      expect(find('zzz'), isEmpty);
    });

    test('keeps one relation (without case) and one attendance', () {
      expect(
        _ids(
          filterAndSortGuests(
            guests,
            filter: GuestFilter(relation: 'BẠN BÈ'.toLowerCase()),
          ),
        ),
        ['g2', 'g3'],
      );
      expect(
        _ids(
          filterAndSortGuests(
            guests,
            filter: const GuestFilter(attendance: GuestAttendance.yes),
          ),
        ),
        ['g1'],
      );
      expect(
        _ids(
          filterAndSortGuests(
            guests,
            filter: const GuestFilter(
              relation: 'Bạn bè',
              attendance: GuestAttendance.no,
            ),
          ),
        ),
        ['g2'],
      );
    });

    test('sorts by name, gift, relation and newest', () {
      List<String> sorted(GuestSort sort) =>
          _ids(filterAndSortGuests(guests, sort: sort));
      // Bùi, Đỗ, Nguyễn without diacritics: bui, do, nguyen.
      expect(sorted(GuestSort.name), ['g2', 'g3', 'g1']);
      expect(sorted(GuestSort.gift), ['g2', 'g1', 'g3']);
      // "ban be" (g2, g3, by name) before "ho hang".
      expect(sorted(GuestSort.relation), ['g2', 'g3', 'g1']);
      expect(sorted(GuestSort.newest), ['g3', 'g2', 'g1']);
    });

    test('equal keys keep a stable order (by ID)', () {
      final same = [
        eventGuest('b', name: 'An', gift: vnd(1)),
        eventGuest('a', name: 'An', gift: vnd(1)),
      ];
      expect(_ids(filterAndSortGuests(same)), ['a', 'b']);
      expect(_ids(filterAndSortGuests(same, sort: GuestSort.gift)), ['a', 'b']);
    });

    test('1,000 guests filter and sort at once', () {
      final many = [
        for (var i = 0; i < 1000; i++)
          eventGuest(
            'g${i.toString().padLeft(4, '0')}',
            name: 'Khách $i',
            gift: vnd(i * 1000),
          ),
      ];
      final watch = Stopwatch()..start();
      final result = filterAndSortGuests(
        many,
        filter: const GuestFilter(query: 'khach 99'),
        sort: GuestSort.gift,
      );
      watch.stop();
      expect(result, hasLength(11));
      expect(watch.elapsedMilliseconds, lessThan(500));
    });
  });

  test('GuestFilter.toString shows no search text', () {
    expect(const GuestFilter(query: 'Nguyễn').toString(), isNot(contains('N')));
    expect(const GuestFilter().isEmpty, isTrue);
    expect(const GuestFilter(query: 'a').isEmpty, isFalse);
  });

  test('toString of the list classes shows no name, relation or amount', () {
    final suggestion = GuestNameSuggestion(
      name: 'Nguyễn Văn An',
      relation: 'Họ hàng',
      gift: vnd(500000),
      eventName: 'Cưới Hà',
    );
    expect(suggestion.toString(), 'GuestNameSuggestion()');
    expect(
      guestSummary(guests, mainCurrency: 'VND').toString(),
      isNot(contains('1500000')),
    );
  });

  test('relationsOf lists each relation once, sorted without case', () {
    expect(relationsOf(guests), ['bạn bè', 'Họ hàng']);
    expect(relationsOf([eventGuest('x', relation: '  ')]), isEmpty);
  });

  group('guestSummary', () {
    test('counts guests, attendees with companions and the gift money', () {
      final summary = guestSummary(guests, mainCurrency: 'VND');
      expect(summary.guestCount, 3);
      // g1 comes with 2 companions; g2 does not come; g3 unknown.
      expect(summary.attendeeCount, 3);
      expect(summary.giftTotal, vnd(1500000));
    });

    test('sums the gift gold per gold code in the order the codes appear, '
        'and cash totals ignore it', () {
      const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      const pnj = 'XAU-LUONG-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
      final summary = guestSummary([
        eventGuest('a', gift: vnd(100), giftGold: const Money(200, sjc)),
        eventGuest('b', giftGold: const Money(1000, pnj)),
        eventGuest('c', giftGold: const Money(100, sjc)),
        eventGuest('d'),
      ], mainCurrency: 'VND');
      expect(summary.goldTotals, const [Money(300, sjc), Money(1000, pnj)]);
      expect(summary.giftTotal, vnd(100));
      expect(guestSummary(guests, mainCurrency: 'VND').goldTotals, isEmpty);
    });

    test('an in-kind gift and another currency count for nothing', () {
      final summary = guestSummary([
        eventGuest('a', giftInKind: '2 chỉ vàng'),
        eventGuest('b', gift: const Money(5000, 'USD')),
      ], mainCurrency: 'VND');
      expect(summary.giftTotal, vnd(0));
    });
  });

  test('attendance starts unknown before the event day and yes from it', () {
    final wedding = event('E', startsOn: CalendarDay(2026, 12, 20));
    expect(
      defaultGuestAttendance(wedding, CalendarDay(2026, 12, 19)),
      GuestAttendance.unknown,
    );
    expect(
      defaultGuestAttendance(wedding, CalendarDay(2026, 12, 20)),
      GuestAttendance.yes,
    );
    expect(
      defaultGuestAttendance(wedding, CalendarDay(2027, 1, 1)),
      GuestAttendance.yes,
    );
  });

  test('Bạn cô dâu and Bạn chú rể only for weddings and engagements', () {
    expect(
      fixedRelationsFor(EventType.wedding),
      contains(FixedRelation.brideFriend),
    );
    expect(
      fixedRelationsFor(EventType.engagement),
      contains(FixedRelation.groomFriend),
    );
    for (final type in [
      EventType.birthday,
      EventType.firstMonth,
      EventType.housewarming,
      EventType.funeral,
      EventType.other,
    ]) {
      final relations = fixedRelationsFor(type);
      expect(relations, isNot(contains(FixedRelation.brideFriend)));
      expect(relations, isNot(contains(FixedRelation.groomFriend)));
      expect(relations, contains(FixedRelation.relative));
    }
  });

  group('with a ledger', () {
    final snapshot = _snapshot(
      events: [
        event('E1', name: 'Cưới Hà', startsOn: CalendarDay(2027, 3, 20)),
        event('E2', name: 'Sinh nhật', startsOn: CalendarDay(2026, 5, 1)),
        event(
          'E3',
          name: 'Đã xoá',
          startsOn: CalendarDay(2026, 9, 1),
          deletedAt: DateTime.utc(2026, 10),
        ),
      ],
      guests: [
        eventGuest(
          'a1',
          eventId: 'E1',
          name: 'Nguyễn Văn An',
          relation: 'Bạn chú rể',
          gift: vnd(500000),
        ),
        eventGuest(
          'a2',
          eventId: 'E2',
          name: 'Nguyen van an',
          gift: vnd(200000),
        ),
        eventGuest('a3', eventId: 'E3', name: 'Nguyễn Văn An', gift: vnd(1)),
        eventGuest(
          'a4',
          eventId: 'E1',
          name: 'Gone',
          deletedAt: DateTime.utc(2026, 11),
        ),
        eventGuest('b1', eventId: 'E2', name: 'Lê Bình'),
      ],
    );

    test('liveGuestsOf hides deleted guests and every guest of a deleted '
        'event', () {
      expect(_ids(liveGuestsOf(snapshot, 'E1')), ['a1']);
      expect(liveGuestsOf(snapshot, 'E3'), isEmpty);
      expect(liveGuestsOf(snapshot, 'missing'), isEmpty);
    });

    test('hasGuestNamed ignores case, diacritics and the guest itself', () {
      expect(hasGuestNamed(snapshot, 'E1', ' nguyen VAN an '), isTrue);
      expect(
        hasGuestNamed(snapshot, 'E1', 'Nguyễn Văn An', exceptId: 'a1'),
        isFalse,
      );
      expect(hasGuestNamed(snapshot, 'E1', 'Lê Bình'), isFalse);
      expect(hasGuestNamed(snapshot, 'E1', '  '), isFalse);
      expect(hasGuestNamed(snapshot, 'E1', 'Gone'), isFalse);
    });

    test('lookupGuests finds live guests of live events, latest event '
        'first, without diacritics', () {
      final hits = lookupGuests(snapshot, 'nguyen van an');
      expect([for (final hit in hits) hit.guest.id], ['a1', 'a2']);
      expect(hits.first.event.name, 'Cưới Hà');
      expect(lookupGuests(snapshot, ''), isEmpty);
      expect(lookupGuests(snapshot, 'gone'), isEmpty);
      expect(hits.first.toString(), 'GuestLookupHit()');
    });

    test('guestNameSuggestions offers guests of other events once per name '
        'with what they gave', () {
      final suggestions = guestNameSuggestions(
        snapshot,
        'nguyen',
        exceptEventId: 'E3',
      );
      expect(suggestions, hasLength(1));
      // The event that started last wins.
      expect(suggestions.single.eventName, 'Cưới Hà');
      expect(suggestions.single.gift, vnd(500000));
      expect(
        guestNameSuggestions(
          snapshot,
          'nguyen',
          exceptEventId: 'E1',
        ).single.eventName,
        'Sinh nhật',
      );
      expect(guestNameSuggestions(snapshot, '', exceptEventId: 'E1'), isEmpty);
      expect(
        guestNameSuggestions(snapshot, 'le', exceptEventId: 'E2'),
        isEmpty,
      );
      expect(
        guestNameSuggestions(snapshot, 'n', exceptEventId: 'x', limit: 1),
        hasLength(1),
      );
    });
  });
}
