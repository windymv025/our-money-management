import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_list.dart';
import 'package:our_money/domain/events/event_use_cases.dart';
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

/// The use cases on a memory backend, through the app's optimistic writer.
final class _Env {
  new() {
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    useCases = EventUseCases(
      OptimisticLedgerWriter(
        backend.writer(_scope, (id) => store.current.snapshot.account(id)),
        store,
      ),
    );
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final EventUseCases useCases;

  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  LedgerSnapshot get snapshot => store.current.snapshot;

  Iterable<String> get eventPaths =>
      server.paths.where((path) => path.contains('/events/'));
}

Event _created(Result<Event, Failure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('expected Ok, got $error'),
};

EventDraft _draft({
  String name = '  Đám cưới An  ',
  CalendarDay? endsOn,
  List<EventBudgetItem> items = const [],
  EventType type = EventType.wedding,
  String? label,
  EventStatus status = EventStatus.planned,
}) => EventDraft(
  eventType: type,
  eventTypeLabel: label,
  name: name,
  startsOn: CalendarDay(2026, 12, 20),
  endsOn: endsOn,
  venue: ' Nhà hàng Hoa Sen ',
  budget: const Money(50000000, 'VND'),
  budgetItems: items,
  status: status,
);

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await env.loaded();
  });

  group('CreateEvent', () {
    test('writes one document in the shared book, shown at once', () async {
      final event = _created(await env.useCases.create(_draft()));
      expect(env.eventPaths, ['households/h1/events/${event.id}']);
      final doc = env.server.document('households/h1/events/${event.id}')!;
      expect(doc['name'], 'Đám cưới An');
      expect(doc['venue'], 'Nhà hàng Hoa Sen');
      expect(doc['starts_on'], '2026-12-20');
      expect(doc['created_by'], 'u1');
      expect(doc['write_op'], 'create');
      expect(env.snapshot.event(event.id)!.name, 'Đám cưới An');
      expect(event.id[14], '7');
    });

    test('keeps the label of a typed kind only with Other', () async {
      final other = _created(
        await env.useCases.create(
          _draft(type: EventType.other, label: ' Họp lớp '),
        ),
      );
      expect(other.eventTypeLabel, 'Họp lớp');
      final wedding = _created(
        await env.useCases.create(_draft(label: 'Họp lớp')),
      );
      expect(wedding.eventTypeLabel, isNull);
    });

    test('refuses a blank name, an end before the start and 51 items, '
        'writing nothing', () async {
      final items = [
        for (var i = 0; i < eventBudgetItemsMax + 1; i++)
          EventBudgetItem(
            id: 'i$i',
            label: 'Khoản $i',
            amount: const Money(1000, 'VND'),
          ),
      ];
      final bad = [
        env.useCases.create(_draft(name: '   ')),
        env.useCases.create(_draft(endsOn: CalendarDay(2026, 12, 19))),
        env.useCases.create(_draft(items: items)),
        env.useCases.create(_draft(name: 'x' * (eventNameMaxLength + 1))),
      ];
      for (final result in await Future.wait(bad)) {
        expect(result, const Err<Event, Failure>(InvalidDataFailure()));
      }
      expect(env.eventPaths, isEmpty);
    });
  });

  group('UpdateEvent', () {
    test('changes the same document, and marks it done and planned', () async {
      final event = _created(await env.useCases.create(_draft()));
      final result = await env.useCases.update(
        snapshot: env.snapshot,
        id: event.id,
        draft: _draft(name: 'Đám cưới Bình', status: EventStatus.done),
      );
      expect(result.isOk, isTrue, reason: '$result');
      expect(env.eventPaths, hasLength(1));
      final doc = env.server.document('households/h1/events/${event.id}')!;
      expect(doc['name'], 'Đám cưới Bình');
      expect(doc['status'], 'done');
      expect(doc['write_op'], 'update');
      expect(doc['created_by'], 'u1');
      expect(env.snapshot.event(event.id)!.status, EventStatus.done);
      final reopened = await env.useCases.update(
        snapshot: env.snapshot,
        id: event.id,
        draft: _draft(name: 'Đám cưới Bình'),
      );
      expect(reopened.isOk, isTrue);
      expect(env.snapshot.event(event.id)!.status, EventStatus.planned);
    });

    test('nothing changed writes nothing', () async {
      final event = _created(await env.useCases.create(_draft()));
      final writeId = env.server.document(
        'households/h1/events/${event.id}',
      )!['write_id'];
      final result = await env.useCases.update(
        snapshot: env.snapshot,
        id: event.id,
        draft: EventDraft.fromEvent(env.snapshot.event(event.id)!),
      );
      expect(result.isOk, isTrue);
      expect(
        env.server.document('households/h1/events/${event.id}')!['write_id'],
        writeId,
      );
    });

    test(
      'a missing or deleted event is not found; bad data is invalid',
      () async {
        final missing = await env.useCases.update(
          snapshot: env.snapshot,
          id: 'nope',
          draft: _draft(),
        );
        expect(missing, const Err<void, Failure>(NotFoundFailure()));
        final event = _created(await env.useCases.create(_draft()));
        final blank = await env.useCases.update(
          snapshot: env.snapshot,
          id: event.id,
          draft: _draft(name: ' '),
        );
        expect(blank, const Err<void, Failure>(InvalidDataFailure()));
        await env.useCases.delete(snapshot: env.snapshot, id: event.id);
        final deleted = await env.useCases.update(
          snapshot: env.snapshot,
          id: event.id,
          draft: _draft(name: 'b'),
        );
        expect(deleted, const Err<void, Failure>(NotFoundFailure()));
      },
    );
  });

  group('DeleteEvent and RestoreEvent', () {
    test(
      'delete is a soft delete of one document; restore brings it back',
      () async {
        final event = _created(await env.useCases.create(_draft()));
        final result = await env.useCases.delete(
          snapshot: env.snapshot,
          id: event.id,
        );
        expect(result.isOk, isTrue, reason: '$result');
        final doc = env.server.document('households/h1/events/${event.id}')!;
        expect(doc['deleted_at'], isNotNull);
        expect(doc['write_op'], 'delete');
        expect(env.eventPaths, hasLength(1));
        expect(liveEvents(env.snapshot), isEmpty);
        expect(
          await env.useCases.delete(snapshot: env.snapshot, id: event.id),
          const Err<void, Failure>(NotFoundFailure()),
        );

        final now = DateTime.now().toUtc();
        final restored = await env.useCases.restore(
          snapshot: env.snapshot,
          id: event.id,
          now: now,
        );
        expect(restored.isOk, isTrue, reason: '$restored');
        expect(liveEvents(env.snapshot).map((e) => e.id), [event.id]);
        expect(
          env.server.document(
            'households/h1/events/${event.id}',
          )!['deleted_at'],
          isNull,
        );
      },
    );

    test('restore refuses an event past 30 days, a live one, and a missing '
        'one', () async {
      final event = _created(await env.useCases.create(_draft()));
      await env.useCases.delete(snapshot: env.snapshot, id: event.id);
      final late = DateTime.now().toUtc().add(const Duration(days: 31));
      expect(
        await env.useCases.restore(
          snapshot: env.snapshot,
          id: event.id,
          now: late,
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      final live = _created(await env.useCases.create(_draft()));
      expect(
        await env.useCases.restore(
          snapshot: env.snapshot,
          id: live.id,
          now: DateTime.now().toUtc(),
        ),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.useCases.restore(
          snapshot: env.snapshot,
          id: 'nope',
          now: DateTime.now().toUtc(),
        ),
        const Err<void, Failure>(NotFoundFailure()),
      );
    });
  });
}
