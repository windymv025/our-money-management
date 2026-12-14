// The guest use cases (Story 15.4): add, change, delete and restore a guest
// through the app's optimistic writer on a memory backend.

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/event_use_cases.dart';
import 'package:our_money/domain/events/guest_use_cases.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

final class _Env {
  new() {
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    final writer = OptimisticLedgerWriter(
      backend.writer(_scope, (id) => store.current.snapshot.account(id)),
      store,
    );
    events = EventUseCases(writer);
    guests = EventGuestUseCases(writer);
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final EventUseCases events;
  late final EventGuestUseCases guests;

  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  LedgerSnapshot get snapshot => store.current.snapshot;

  Iterable<String> get guestPaths =>
      server.paths.where((path) => path.contains('/event_guests/'));

  Future<String> newEvent() async {
    final result = await events.create(
      EventDraft(
        eventType: EventType.wedding,
        name: 'Cưới Hà',
        startsOn: CalendarDay(2026, 12, 20),
      ),
    );
    return switch (result) {
      Ok(:final value) => value.id,
      Err(:final error) => fail('$error'),
    };
  }
}

EventGuest _created(Result<EventGuest, Failure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('expected Ok, got $error'),
};

GuestDraft _draft({
  String name = '  Nguyễn Văn An ',
  String relation = ' Họ hàng ',
  int gift = 500000,
  String? inKind = ' 1 bộ chén ',
}) => GuestDraft(
  name: name,
  gift: Money(gift, 'VND'),
  relation: relation,
  companions: 2,
  attendance: GuestAttendance.yes,
  giftVia: GiftVia.cash,
  giftInKind: inKind,
  note: ' note ',
);

void main() {
  late _Env env;
  late String eventId;

  setUp(() async {
    env = _Env();
    await env.loaded();
    eventId = await env.newEvent();
  });

  group('CreateGuest', () {
    test('writes one document in the shared book, shown at once', () async {
      final guest = _created(
        await env.guests.create(
          snapshot: env.snapshot,
          eventId: eventId,
          draft: _draft(),
        ),
      );
      expect(env.guestPaths, ['households/h1/event_guests/${guest.id}']);
      final doc = env.server.document(
        'households/h1/event_guests/${guest.id}',
      )!;
      expect(doc['name'], 'Nguyễn Văn An');
      expect(doc['relation'], 'Họ hàng');
      expect(doc['gift_in_kind'], '1 bộ chén');
      expect(doc['note'], 'note');
      expect(doc['write_op'], 'create');
      expect(guest.id[14], '7');
      expect(env.snapshot.eventGuests.single.name, 'Nguyễn Văn An');
    });

    test('stores the gift gold as two fields and keeps it on an update, '
        'and a change to none clears it', () async {
      const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      final guest = _created(
        await env.guests.create(
          snapshot: env.snapshot,
          eventId: eventId,
          draft: const GuestDraft(
            name: 'An',
            gift: Money(0, 'VND'),
            giftGold: Money(200, sjc),
          ),
        ),
      );
      expect(guest.giftGold, const Money(200, sjc));
      final path = 'households/h1/event_guests/${guest.id}';
      expect(env.server.document(path)!['gift_gold_amount'], 200);
      expect(env.server.document(path)!['gift_gold_currency'], sjc);
      expect(GuestDraft.fromGuest(guest).giftGold, const Money(200, sjc));
      await env.guests.update(
        snapshot: env.snapshot,
        id: guest.id,
        draft: const GuestDraft(name: 'An', gift: Money(0, 'VND')),
      );
      expect(env.server.document(path)!['gift_gold_amount'], isNull);
      expect(env.server.document(path)!['gift_gold_currency'], isNull);
    });

    test('refuses gift gold in an ISO currency or with no quantity', () async {
      for (final gold in const [
        Money(5, 'USD'),
        Money(0, 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab'),
      ]) {
        expect(
          await env.guests.create(
            snapshot: env.snapshot,
            eventId: eventId,
            draft: GuestDraft(
              name: 'An',
              gift: const Money(0, 'VND'),
              giftGold: gold,
            ),
          ),
          const Err<EventGuest, Failure>(InvalidDataFailure()),
        );
      }
      expect(env.guestPaths, isEmpty);
    });

    test('a blank gift in kind is stored as none', () async {
      final guest = _created(
        await env.guests.create(
          snapshot: env.snapshot,
          eventId: eventId,
          draft: _draft(inKind: '   '),
        ),
      );
      expect(guest.giftInKind, isNull);
    });

    test('refuses a blank or long name, a long gift text and a missing '
        'event, writing nothing', () async {
      final bad = await Future.wait([
        env.guests.create(
          snapshot: env.snapshot,
          eventId: eventId,
          draft: _draft(name: '  '),
        ),
        env.guests.create(
          snapshot: env.snapshot,
          eventId: eventId,
          draft: _draft(name: 'x' * (eventGuestNameMaxLength + 1)),
        ),
        env.guests.create(
          snapshot: env.snapshot,
          eventId: eventId,
          draft: _draft(inKind: 'x' * (eventGuestGiftInKindMaxLength + 1)),
        ),
      ]);
      for (final result in bad) {
        expect(result, const Err<EventGuest, Failure>(InvalidDataFailure()));
      }
      expect(
        await env.guests.create(
          snapshot: env.snapshot,
          eventId: 'missing',
          draft: _draft(),
        ),
        const Err<EventGuest, Failure>(NotFoundFailure()),
      );
      expect(env.guestPaths, isEmpty);
    });

    test('saves a second guest with the same name', () async {
      for (var i = 0; i < 2; i++) {
        _created(
          await env.guests.create(
            snapshot: env.snapshot,
            eventId: eventId,
            draft: _draft(),
          ),
        );
      }
      expect(env.guestPaths, hasLength(2));
    });

    test('a deleted event takes no guest', () async {
      await env.events.delete(snapshot: env.snapshot, id: eventId);
      expect(
        await env.guests.create(
          snapshot: env.snapshot,
          eventId: eventId,
          draft: _draft(),
        ),
        const Err<EventGuest, Failure>(NotFoundFailure()),
      );
    });
  });

  group('UpdateGuest', () {
    test('changes the same document and keeps its event', () async {
      final guest = _created(
        await env.guests.create(
          snapshot: env.snapshot,
          eventId: eventId,
          draft: _draft(),
        ),
      );
      final result = await env.guests.update(
        snapshot: env.snapshot,
        id: guest.id,
        draft: _draft(gift: 700000),
      );
      expect(result.isOk, isTrue, reason: '$result');
      expect(env.guestPaths, hasLength(1));
      final stored = env.snapshot.eventGuests.single;
      expect(stored.gift, const Money(700000, 'VND'));
      expect(stored.eventId, eventId);
      expect(stored.createdBy, 'u1');
    });

    test('writes nothing when nothing changed and refuses bad data', () async {
      final guest = _created(
        await env.guests.create(
          snapshot: env.snapshot,
          eventId: eventId,
          draft: _draft(),
        ),
      );
      final before = env.server.document(
        'households/h1/event_guests/${guest.id}',
      )!['write_op'];
      expect(
        (await env.guests.update(
          snapshot: env.snapshot,
          id: guest.id,
          draft: GuestDraft.fromGuest(env.snapshot.eventGuests.single),
        )).isOk,
        isTrue,
      );
      expect(
        env.server.document(
          'households/h1/event_guests/${guest.id}',
        )!['write_op'],
        before,
      );
      expect(
        await env.guests.update(
          snapshot: env.snapshot,
          id: guest.id,
          draft: _draft(name: ''),
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.guests.update(
          snapshot: env.snapshot,
          id: 'missing',
          draft: _draft(),
        ),
        const Err<void, Failure>(NotFoundFailure()),
      );
    });
  });

  group('DeleteGuest and RestoreGuest', () {
    test(
      'a soft delete hides the guest and a restore brings it back',
      () async {
        final guest = _created(
          await env.guests.create(
            snapshot: env.snapshot,
            eventId: eventId,
            draft: _draft(),
          ),
        );
        expect(
          (await env.guests.delete(snapshot: env.snapshot, id: guest.id)).isOk,
          isTrue,
        );
        expect(env.snapshot.eventGuests.single.deletedAt, isNotNull);
        expect(
          await env.guests.delete(snapshot: env.snapshot, id: guest.id),
          const Err<void, Failure>(NotFoundFailure()),
        );
        expect(
          (await env.guests.restore(snapshot: env.snapshot, id: guest.id)).isOk,
          isTrue,
        );
        expect(env.snapshot.eventGuests.single.deletedAt, isNull);
        expect(
          await env.guests.restore(snapshot: env.snapshot, id: guest.id),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(
          await env.guests.restore(snapshot: env.snapshot, id: 'missing'),
          const Err<void, Failure>(NotFoundFailure()),
        );
      },
    );
  });
}
