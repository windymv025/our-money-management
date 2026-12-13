import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart' show maxMinorAmount;
import 'package:our_money/domain/period/calendar_day.dart';

import '../../support/ledger_fixtures.dart';

EventBudgetItem _item(String id, Money amount, {String? categoryId}) =>
    EventBudgetItem(
      id: id,
      label: 'Item $id',
      amount: amount,
      categoryId: categoryId,
    );

void main() {
  group('EventType', () {
    test('has the seven fixed keys and reads them back', () {
      expect(EventType.values.map((t) => t.wireName), [
        'wedding',
        'engagement',
        'birthday',
        'first_month',
        'housewarming',
        'funeral',
        'other',
      ]);
      for (final type in EventType.values) {
        expect(EventType.fromWire(type.wireName), type);
      }
      expect(EventType.fromWire('party'), isNull);
      expect(EventType.fromWire(null), isNull);
    });

    test('status, attendance and gift way keys read back', () {
      expect(EventStatus.fromWire('planned'), EventStatus.planned);
      expect(EventStatus.fromWire('done'), EventStatus.done);
      expect(EventStatus.fromWire('x'), isNull);
      for (final attendance in GuestAttendance.values) {
        expect(GuestAttendance.fromWire(attendance.wireName), attendance);
      }
      expect(GiftVia.fromWire('cash'), GiftVia.cash);
      expect(GiftVia.fromWire('transfer'), GiftVia.transfer);
      expect(GiftVia.fromWire('gold'), isNull);
    });
  });

  group('toString shows the ID only (AD-15)', () {
    test('an event leaks no name, venue, note or amount', () {
      final e = event(
        'E1',
        name: 'Secret wedding',
        venue: 'Secret hall',
        notes: 'Secret note',
        vendorNotes: 'Secret vendor',
        budget: vnd(123456789),
        budgetItems: [_item('i1', vnd(987654321))],
      );
      expect(e.toString(), 'Event(E1)');
      expect(e.budgetItems.single.toString(), 'EventBudgetItem(i1)');
    });

    test('a guest leaks no name, relation, note or amount', () {
      final g = eventGuest(
        'G1',
        name: 'Secret guest',
        relation: 'Secret relation',
        note: 'Secret note',
        gift: vnd(555000),
        giftInKind: 'Secret gold ring',
      );
      expect(g.toString(), 'EventGuest(G1)');
    });
  });

  group('validateEvent', () {
    bool ok(Event e) => validateEvent(e).isOk;

    test('accepts a plain event and one with every field', () {
      expect(ok(event('E')), isTrue);
      expect(
        ok(
          event(
            'E',
            eventType: EventType.other,
            eventTypeLabel: 'Thôi nôi',
            endsOn: CalendarDay(2026, 12, 21),
            budget: vnd(50000000),
            budgetItems: [
              _item('a', vnd(1), categoryId: 'food'),
              _item('b', vnd(0)),
            ],
            status: EventStatus.done,
          ),
        ),
        isTrue,
      );
    });

    test('the name is not blank and at most 80 characters', () {
      expect(ok(event('E', name: '')), isFalse);
      expect(ok(event('E', name: '  \n ')), isFalse);
      expect(ok(event('E', name: 'x' * 81)), isFalse);
      expect(ok(event('E', name: 'x' * 80)), isTrue);
    });

    test('the type label goes only with other, at most 40 characters', () {
      expect(ok(event('E', eventTypeLabel: 'Thôi nôi')), isFalse);
      expect(
        ok(event('E', eventType: EventType.other, eventTypeLabel: 'x' * 41)),
        isFalse,
      );
      expect(
        ok(event('E', eventType: EventType.other, eventTypeLabel: 'x' * 40)),
        isTrue,
      );
    });

    test('the end is not before the start', () {
      expect(ok(event('E', endsOn: CalendarDay(2026, 12, 19))), isFalse);
      expect(ok(event('E', endsOn: CalendarDay(2026, 12, 20))), isTrue);
    });

    test('text limits: venue 200, vendor notes 1000, notes 1000', () {
      expect(ok(event('E', venue: 'x' * 201)), isFalse);
      expect(ok(event('E', venue: 'x' * 200)), isTrue);
      expect(ok(event('E', vendorNotes: 'x' * 1001)), isFalse);
      expect(ok(event('E', notes: 'x' * 1001)), isFalse);
      expect(ok(event('E', notes: 'x' * 1000)), isTrue);
    });

    test('the budget is not negative and in an ISO currency', () {
      expect(ok(event('E', budget: vnd(-1))), isFalse);
      expect(ok(event('E', budget: vnd(0))), isTrue);
      expect(ok(event('E', budget: const Money(5, 'XAU-CHI-abc'))), isFalse);
      expect(ok(event('E', budget: const Money(5, 'vnd'))), isFalse);
    });

    test('at most 50 items, each of the budget currency and not negative', () {
      List<EventBudgetItem> items(int n) => [
        for (var i = 0; i < n; i++) _item('i$i', vnd(1)),
      ];
      expect(ok(event('E', budgetItems: items(50))), isTrue);
      expect(ok(event('E', budgetItems: items(51))), isFalse);
      expect(
        ok(event('E', budget: vnd(5), budgetItems: [_item('a', usd(1))])),
        isFalse,
      );
      expect(ok(event('E', budgetItems: [_item('a', vnd(-1))])), isFalse);
      expect(
        ok(event('E', budgetItems: [_item('a', vnd(1)), _item('b', usd(1))])),
        isFalse,
      );
      expect(
        ok(event('E', budgetItems: [_item('a', vnd(1)), _item('a', vnd(2))])),
        isFalse,
      );
      expect(
        ok(event('E', budgetItems: [_item('a', vnd(1), categoryId: ' ')])),
        isFalse,
      );
    });

    test('an invalid event is InvalidDataFailure', () {
      expect(
        validateEvent(event('E', name: '')),
        const Err<Event, Failure>(InvalidDataFailure()),
      );
    });
  });

  group('validateEventGuest', () {
    bool ok(EventGuest g) => validateEventGuest(g).isOk;

    test('accepts a guest with and without a gift', () {
      expect(ok(eventGuest('G')), isTrue);
      expect(
        ok(
          eventGuest(
            'G',
            gift: vnd(1000000),
            companions: 99,
            attendance: GuestAttendance.yes,
            giftVia: GiftVia.transfer,
            giftInKind: 'x' * 200,
            note: 'x' * 500,
            importBatchId: 'batch',
          ),
        ),
        isTrue,
      );
    });

    test('the event ID is not empty and at most 36 characters', () {
      expect(ok(eventGuest('G', eventId: '')), isFalse);
      expect(ok(eventGuest('G', eventId: 'x' * 37)), isFalse);
      expect(ok(eventGuest('G', eventId: 'x' * 36)), isTrue);
    });

    test('the name is not blank and at most 100 characters', () {
      expect(ok(eventGuest('G', name: ' ')), isFalse);
      expect(ok(eventGuest('G', name: 'x' * 101)), isFalse);
      expect(ok(eventGuest('G', name: 'x' * 100)), isTrue);
    });

    test('relation 40, in-kind gift 200, note 500', () {
      expect(ok(eventGuest('G', relation: 'x' * 41)), isFalse);
      expect(ok(eventGuest('G', giftInKind: 'x' * 201)), isFalse);
      expect(ok(eventGuest('G', note: 'x' * 501)), isFalse);
    });

    test('the gift is not negative and in an ISO currency', () {
      expect(ok(eventGuest('G', gift: vnd(-1))), isFalse);
      expect(ok(eventGuest('G', gift: const Money(1, 'XAU-CHI-abc'))), isFalse);
      expect(ok(eventGuest('G', gift: usd(5))), isTrue);
    });

    test('companions are 0 to 99', () {
      expect(ok(eventGuest('G', companions: -1)), isFalse);
      expect(ok(eventGuest('G', companions: 100)), isFalse);
      expect(ok(eventGuest('G')), isTrue);
    });

    test('gift gold is a gold code with a quantity above 0', () {
      const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      expect(ok(eventGuest('G', giftGold: const Money(200, sjc))), isTrue);
      expect(ok(eventGuest('G', giftGold: const Money(0, sjc))), isFalse);
      expect(ok(eventGuest('G', giftGold: const Money(-1, sjc))), isFalse);
      expect(ok(eventGuest('G', giftGold: vnd(5))), isFalse);
      expect(
        ok(eventGuest('G', giftGold: const Money(5, 'XAU-CHI-x'))),
        isFalse,
      );
      expect(
        ok(eventGuest('G', giftGold: const Money(maxMinorAmount + 1, sjc))),
        isFalse,
      );
    });

    test('an invalid guest is InvalidDataFailure', () {
      expect(
        validateEventGuest(eventGuest('G', name: '')),
        const Err<EventGuest, Failure>(InvalidDataFailure()),
      );
    });
  });
}
