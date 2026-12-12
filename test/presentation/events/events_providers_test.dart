import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_use_cases.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/presentation/events/events_providers.dart' hide event;

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_user_settings_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

/// A container on a memory ledger of the test household; today is
/// 2026-11-24.
Future<ProviderContainer> _container(
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
}) async {
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(FakeAuthService.signedIn()),
      householdRepositoryProvider.overrideWithValue(
        FakeHouseholdRepository.owner(
          testHousehold(role: role, writeLocked: writeLocked),
        ),
      ),
      userSettingsRepositoryProvider.overrideWithValue(
        FakeUserSettingsRepository(),
      ),
      appClockProvider.overrideWithValue(testClock),
      ledgerBackendProvider.overrideWithValue(MemoryLedgerBackend(server)),
    ],
  );
  addTearDown(container.dispose);
  container
    ..listen(currentHouseholdProvider, (_, _) {})
    ..listen(ledgerStateProvider, (_, _) {})
    ..listen(eventsLoadingProvider, (_, _) {});
  for (var i = 0; i < 200; i++) {
    if (container.read(ledgerStateProvider).value?.loaded ?? false) break;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  return container;
}

void main() {
  late MemoryLedgerServer server;

  setUp(() {
    server = MemoryLedgerServer();
    seedEvent(server, event('soon'));
    seedEvent(
      server,
      event('old', startsOn: CalendarDay(2026, 10, 5), name: 'Tân gia'),
    );
    seedEvent(
      server,
      event(
        'removed',
        deletedAt: testNow.subtract(const Duration(days: 3)).toUtc(),
      ),
    );
    seedEvent(
      server,
      event(
        'expired',
        deletedAt: testNow.subtract(const Duration(days: 40)).toUtc(),
      ),
    );
    seedTransaction(
      server,
      expense('t1', amount: const Money(1000, 'VND'), eventId: 'soon'),
    );
    seedTransaction(
      server,
      expense('t2', amount: const Money(1000, 'VND'), eventId: 'soon'),
    );
  });

  test('eventGroups: the live events in the two groups of S48', () async {
    final container = await _container(server);
    container.listen(eventGroupsProvider, (_, _) {});
    final groups = container.read(eventGroupsProvider);
    expect(groups.upcoming.map((e) => e.id), ['soon']);
    expect(groups.past.map((e) => e.id), ['old']);
  });

  test('events leaves out the deleted ones; deletedEventList keeps those that '
      'can be restored', () async {
    final container = await _container(server);
    expect(container.read(eventsProvider).events.map((e) => e.id).toSet(), {
      'soon',
      'old',
    });
    expect(container.read(deletedEventListProvider).events.map((e) => e.id), [
      'removed',
    ]);
  });

  test('event(id) is the live event, and null for a deleted or missing '
      'one', () async {
    final container = await _container(server);
    expect(container.read(eventProvider('soon'))!.name, 'Đám cưới An');
    expect(container.read(eventProvider('removed')), isNull);
    expect(container.read(eventProvider('nope')), isNull);
  });

  test(
    'eventLinkedCount counts the transactions linked to the event',
    () async {
      final container = await _container(server);
      expect(container.read(eventLinkedCountProvider('soon')), 2);
      expect(container.read(eventLinkedCountProvider('old')), 0);
    },
  );

  test('canWriteEvents: the owner and an editor yes; a viewer and a locked '
      'editor no', () async {
    for (final (role, locked, expected) in [
      (HouseholdRole.owner, false, true),
      (HouseholdRole.editor, false, true),
      (HouseholdRole.viewer, false, false),
      (HouseholdRole.editor, true, false),
    ]) {
      final container = await _container(
        server,
        role: role,
        writeLocked: locked,
      );
      container.listen(canWriteEventsProvider, (_, _) {});
      expect(container.read(canWriteEventsProvider), expected, reason: '$role');
    }
  });

  test(
    'a change to another event does not notify event(id) of this one',
    () async {
      final container = await _container(server);
      var calls = 0;
      container.listen(eventProvider('soon'), (_, _) => calls++);
      final writer = container.read(eventUseCasesProvider)!;
      final snapshot = container.read(ledgerStateProvider).value!.snapshot;
      final result = await writer.update(
        snapshot: snapshot,
        id: 'old',
        draft: EventDraft(
          eventType: EventType.wedding,
          name: 'Tân gia lớn',
          startsOn: CalendarDay(2026, 10, 5),
          venue: 'Nhà hàng Hoa Sen',
        ),
      );
      expect(result.isOk, isTrue, reason: '$result');
      await Future<void>.delayed(Duration.zero);
      expect(container.read(eventProvider('old'))!.name, 'Tân gia lớn');
      expect(calls, 0);
    },
  );

  test('the tab of the detail is kept per event', () async {
    final container = await _container(server);
    container
      ..listen(eventDetailTabSelectionProvider('soon'), (_, _) {})
      ..listen(eventDetailTabSelectionProvider('old'), (_, _) {});
    expect(
      container.read(eventDetailTabSelectionProvider('soon')),
      EventDetailTab.overview,
    );
    container
        .read(eventDetailTabSelectionProvider('soon').notifier)
        .select(EventDetailTab.guests);
    expect(
      container.read(eventDetailTabSelectionProvider('soon')),
      EventDetailTab.guests,
    );
    expect(
      container.read(eventDetailTabSelectionProvider('old')),
      EventDetailTab.overview,
    );
  });
}
