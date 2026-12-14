import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/event_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/event_guest_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';

import '../../../support/ledger_fixtures.dart';

final DateTime _edited = DateTime.utc(2026, 12, 2, 4, 5, 6, 7);

WriteStamp _stamp({WriteOp op = WriteOp.create}) =>
    WriteStamp(writeOp: op, writeId: 'w1', editedAt: _edited, updatedBy: 'u1');

T _ok<T>(Result<T, Failure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('expected Ok, got $error'),
};

void main() {
  final wedding = Event(
    id: 'E',
    eventType: EventType.other,
    eventTypeLabel: 'Thôi nôi',
    name: 'Thôi nôi bé Bin',
    startsOn: CalendarDay(2026, 12, 20),
    endsOn: CalendarDay(2026, 12, 21),
    venue: 'Nhà hàng',
    vendorNotes: 'Thợ chụp ảnh',
    notes: 'Ghi chú',
    budget: const Money(50000000, 'VND'),
    budgetItems: const [
      EventBudgetItem(
        id: 'b1',
        label: 'Tiệc',
        amount: Money(30000000, 'VND'),
        categoryId: 'food',
      ),
      EventBudgetItem(id: 'b2', label: 'Hoa', amount: Money(0, 'VND')),
    ],
    status: EventStatus.done,
    createdBy: 'u1',
    editedAt: _edited,
  );

  group('EventDto', () {
    test('writes every field, created_by and created_at only when known', () {
      final created = EventDto.fromEvent(
        wedding,
        stamp: _stamp(),
        createdBy: 'u1',
        createdAt: _edited,
      ).toMap();
      expect(created, {
        'id': 'E',
        'event_type': 'other',
        'event_type_label': 'Thôi nôi',
        'name': 'Thôi nôi bé Bin',
        'starts_on': '2026-12-20',
        'ends_on': '2026-12-21',
        'venue': 'Nhà hàng',
        'vendor_notes': 'Thợ chụp ảnh',
        'notes': 'Ghi chú',
        'budget_amount': 50000000,
        'currency': 'VND',
        'budget_items': [
          {
            'id': 'b1',
            'label': 'Tiệc',
            'category_id': 'food',
            'amount': 30000000,
          },
          {'id': 'b2', 'label': 'Hoa', 'category_id': null, 'amount': 0},
        ],
        'status': 'done',
        'deleted_at': null,
        'created_by': 'u1',
        'created_at': _edited,
        ..._stamp().toMap(),
      });
      expect(created.containsKey('kind'), isFalse);
      final updated = EventDto.fromEvent(
        wedding,
        stamp: _stamp(op: WriteOp.update),
      ).toMap();
      expect(updated.containsKey('created_by'), isFalse);
      expect(updated.containsKey('created_at'), isFalse);
    });

    test('optional fields are written as null so an update can clear them', () {
      final map = EventDto.fromEvent(event('E'), stamp: _stamp()).toMap();
      for (final key in [
        'event_type_label',
        'ends_on',
        'budget_amount',
        'currency',
        'deleted_at',
      ]) {
        expect(map.containsKey(key), isTrue, reason: key);
        expect(map[key], isNull, reason: key);
      }
      expect(map['budget_items'], isEmpty);
    });

    test('reads back what it writes and keeps unknown fields', () {
      final map = {
        ...EventDto.fromEvent(
          wedding,
          stamp: _stamp(),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
        'later_field': 'x',
      };
      final read = _ok(EventDto.fromMap(map));
      expect(read.extra, {'later_field': 'x'});
      expect(read.toMap(), map);
      expect(read.toEvent(), wedding);
    });

    test('a deleted event keeps its deleted_at', () {
      final deleted = wedding.copyWith(deletedAt: _edited);
      final map = EventDto.fromEvent(deleted, stamp: _stamp()).toMap();
      expect(map['deleted_at'], _edited);
      expect(_ok(EventDto.fromMap(map)).toEvent().deletedAt, _edited);
    });

    test('refuses a missing or wrong field and an invalid event', () {
      final map = EventDto.fromEvent(wedding, stamp: _stamp()).toMap();
      for (final broken in [
        {...map, 'event_type': 'party'},
        {...map, 'event_type': null},
        {...map, 'status': 'x'},
        {...map, 'name': ' '},
        {...map, 'name': 'x' * 81},
        {...map, 'name': 5},
        {...map, 'starts_on': '2026-02-30'},
        {...map, 'starts_on': null},
        {...map, 'ends_on': '2026-12-19'},
        {...map, 'ends_on': 'soon'},
        {...map, 'budget_amount': -1},
        {...map, 'budget_amount': 1.5},
        {...map, 'currency': null},
        {...map, 'currency': 'vnd'},
        {...map, 'budget_items': 'many'},
        {
          ...map,
          'budget_items': [
            for (var i = 0; i < 51; i++)
              {'id': 'b$i', 'label': 'x', 'amount': 1},
          ],
        },
        {...map, 'event_type_label': 5},
        {...map}..remove('id'),
        {...map}..remove('write_id'),
      ]) {
        expect(EventDto.fromMap(broken).isErr, isTrue, reason: '$broken');
      }
      expect(EventFields.all, contains(LedgerFields.createdBy));
    });

    test('leaves a malformed budget item out, the event stays visible', () {
      final map = EventDto.fromEvent(wedding, stamp: _stamp()).toMap();
      final read = _ok(
        EventDto.fromMap({
          ...map,
          'budget_items': [
            {'id': 'b', 'label': 'x', 'amount': '5'},
            'junk',
            {'id': 'c', 'label': 'ok', 'amount': 7},
          ],
        }),
      );
      expect(read.event.budgetItems.map((item) => item.id), ['c']);
    });
  });

  group('EventGuestDto', () {
    final guest = EventGuest(
      id: 'G',
      eventId: 'E',
      name: 'Chú Ba',
      relation: 'Họ hàng',
      gift: const Money(1000000, 'VND'),
      companions: 2,
      attendance: GuestAttendance.yes,
      giftVia: GiftVia.transfer,
      giftInKind: 'Nhẫn vàng 1 chỉ',
      note: 'Đến sớm',
      importBatchId: 'batch-1',
      createdBy: 'u1',
      editedAt: _edited,
    );

    test('writes every field, created_by and created_at only when known', () {
      final created = EventGuestDto.fromGuest(
        guest,
        stamp: _stamp(),
        createdBy: 'u1',
        createdAt: _edited,
      ).toMap();
      expect(created, {
        'id': 'G',
        'event_id': 'E',
        'name': 'Chú Ba',
        'relation': 'Họ hàng',
        'gift_amount': 1000000,
        'currency': 'VND',
        'companions': 2,
        'attendance': 'yes',
        'gift_via': 'transfer',
        'gift_gold_amount': null,
        'gift_gold_currency': null,
        'gift_in_kind': 'Nhẫn vàng 1 chỉ',
        'note': 'Đến sớm',
        'import_batch_id': 'batch-1',
        'deleted_at': null,
        'created_by': 'u1',
        'created_at': _edited,
        ..._stamp().toMap(),
      });
      final updated = EventGuestDto.fromGuest(
        guest,
        stamp: _stamp(op: WriteOp.update),
      ).toMap();
      expect(updated.containsKey('created_by'), isFalse);
      expect(updated.containsKey('created_at'), isFalse);
    });

    test('optional fields are written as null so an update can clear them', () {
      final map = EventGuestDto.fromGuest(
        eventGuest('G'),
        stamp: _stamp(),
      ).toMap();
      for (final key in [
        'gift_via',
        'gift_gold_amount',
        'gift_gold_currency',
        'gift_in_kind',
        'import_batch_id',
      ]) {
        expect(map.containsKey(key), isTrue, reason: key);
        expect(map[key], isNull, reason: key);
      }
    });

    test('reads back what it writes and keeps unknown fields', () {
      final map = {
        ...EventGuestDto.fromGuest(
          guest,
          stamp: _stamp(),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
        'future_field': 5,
      };
      final read = _ok(EventGuestDto.fromMap(map));
      expect(read.extra, {'future_field': 5});
      expect(read.toMap(), map);
      expect(read.toGuest(), guest);
    });

    group('gift gold (Story 16.5)', () {
      const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      final withGold = guest.copyWith(giftGold: const Money(200, sjc));

      test('round trips as gift_gold_amount and gift_gold_currency', () {
        final map = EventGuestDto.fromGuest(withGold, stamp: _stamp()).toMap();
        expect(map['gift_gold_amount'], 200);
        expect(map['gift_gold_currency'], sjc);
        final read = _ok(EventGuestDto.fromMap(map));
        expect(read.toGuest().giftGold, const Money(200, sjc));
        expect(read.toMap(), map);
      });

      test('an update without gold writes both as null to clear them', () {
        final map = EventGuestDto.fromGuest(
          withGold.copyWith(giftGold: null),
          stamp: _stamp(op: WriteOp.update),
        ).toMap();
        expect(map['gift_gold_amount'], isNull);
        expect(map['gift_gold_currency'], isNull);
        expect(map.containsKey('gift_gold_amount'), isTrue);
      });

      test('a document without the fields reads as no gold', () {
        final map = EventGuestDto.fromGuest(guest, stamp: _stamp()).toMap()
          ..remove('gift_gold_amount')
          ..remove('gift_gold_currency');
        expect(_ok(EventGuestDto.fromMap(map)).toGuest().giftGold, isNull);
      });

      test('refuses one field without the other, a bad quantity and a '
          'currency that is not a gold code', () {
        final map = EventGuestDto.fromGuest(withGold, stamp: _stamp()).toMap();
        for (final broken in [
          {...map, 'gift_gold_amount': null},
          {...map, 'gift_gold_currency': null},
          {...map, 'gift_gold_amount': 0},
          {...map, 'gift_gold_amount': -1},
          {...map, 'gift_gold_amount': 1.5},
          {...map, 'gift_gold_amount': '2'},
          {...map, 'gift_gold_currency': 'USD'},
          {...map, 'gift_gold_currency': 7},
        ]) {
          expect(
            EventGuestDto.fromMap(broken).isErr,
            isTrue,
            reason: '$broken',
          );
        }
      });
    });

    test('refuses a missing or wrong field and an invalid guest', () {
      final map = EventGuestDto.fromGuest(guest, stamp: _stamp()).toMap();
      for (final broken in [
        {...map, 'event_id': ''},
        {...map, 'event_id': 'x' * 37},
        {...map, 'event_id': null},
        {...map, 'name': ' '},
        {...map, 'name': 'x' * 101},
        {...map, 'relation': 'x' * 41},
        {...map, 'gift_amount': -1},
        {...map, 'gift_amount': 1.5},
        {...map, 'currency': null},
        {...map, 'companions': 100},
        {...map, 'companions': -1},
        {...map, 'attendance': 'maybe'},
        {...map, 'gift_via': 'gold'},
        {...map, 'gift_in_kind': 'x' * 201},
        {...map, 'gift_in_kind': 5},
        {...map, 'note': 'x' * 501},
        {...map}..remove('id'),
        {...map}..remove('write_id'),
      ]) {
        expect(EventGuestDto.fromMap(broken).isErr, isTrue, reason: '$broken');
      }
      expect(EventGuestFields.all, contains(LedgerFields.createdBy));
    });
  });

  group('TransactionDto and event_id', () {
    AccountRef resolve(String stored) => AccountRef.owned(stored);

    test('an income and an expense write event_id and read it back', () {
      for (final tx in [
        income('i', amount: vnd(5), eventId: 'E'),
        expense('e', amount: vnd(5), eventId: 'E'),
      ]) {
        final map = TransactionDto.fromTransaction(
          tx,
          accountId: 'A',
          toAccountId: null,
          stamp: _stamp(),
        ).toMap();
        expect(map['event_id'], 'E');
        final read = _ok(TransactionDto.fromMap(map));
        expect(read.eventId, 'E');
        expect(
          _ok(read.toTransaction(resolve)),
          tx.copyWith(editedAt: _edited),
        );
      }
    });

    test('no event is written as null, and a transfer never has one', () {
      final plain = TransactionDto.fromTransaction(
        expense('e', amount: vnd(5)),
        accountId: 'A',
        toAccountId: null,
        stamp: _stamp(),
      ).toMap();
      expect(plain.containsKey('event_id'), isTrue);
      expect(plain['event_id'], isNull);
      final moved = TransactionDto.fromTransaction(
        transfer('t', amount: vnd(5)),
        accountId: 'A',
        toAccountId: 'B',
        stamp: _stamp(),
      ).toMap();
      expect(moved['event_id'], isNull);
    });

    test('a document without the field reads as no event', () {
      final map = TransactionDto.fromTransaction(
        expense('e', amount: vnd(5)),
        accountId: 'A',
        toAccountId: null,
        stamp: _stamp(),
      ).toMap()..remove('event_id');
      expect(_ok(TransactionDto.fromMap(map)).eventId, isNull);
    });
  });
}
