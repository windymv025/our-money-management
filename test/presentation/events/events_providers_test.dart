import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/event_summary.dart';
import 'package:our_money/domain/events/event_use_cases.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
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

  group('eventCosts (Story 15.3)', () {
    MemoryLedgerServer costsServer() {
      final server = MemoryLedgerServer();
      seedAccount(server, account('A'));
      seedCategory(server, category('hall'));
      seedCategory(server, category('food'));
      seedCategory(server, category('gift', kind: CategoryKind.income));
      seedEvent(
        server,
        event(
          'E',
          budgetItems: const [
            EventBudgetItem(
              id: 'b1',
              label: 'Tiệc',
              amount: Money(30000000, 'VND'),
              categoryId: 'hall',
            ),
            EventBudgetItem(
              id: 'b2',
              label: 'Lì xì',
              amount: Money(1000, 'VND'),
            ),
          ],
        ),
      );
      seedEvent(server, event('other'));
      seedTransaction(
        server,
        expense(
          'hall-paid',
          amount: const Money(28000000, 'VND'),
          categoryId: 'hall',
          eventId: 'E',
        ),
      );
      seedTransaction(
        server,
        income(
          'gift-in',
          amount: const Money(5000000, 'VND'),
          categoryId: 'gift',
          eventId: 'E',
        ),
      );
      seedTransaction(
        server,
        expense('elsewhere', amount: const Money(100, 'VND'), eventId: 'other'),
      );
      seedTransaction(
        server,
        expense('plain', amount: const Money(200, 'VND')),
      );
      return server;
    }

    test('the linked transactions as days, Thu, Chi and the planned costs '
        'left', () async {
      final container = await _container(costsServer());
      container.listen(eventCostsProvider('E'), (_, _) {});

      final view = container.read(eventCostsProvider('E'))!;

      expect(view.income, const Money(5000000, 'VND'));
      expect(view.spent, const Money(28000000, 'VND'));
      expect(
        <dynamic>{
          for (final day in view.days)
            ...day.entries.map((e) => e.transaction.id),
        },
        {'hall-paid', 'gift-in'},
      );
      expect([for (final cost in view.planned) cost.itemId], ['b2']);
      expect(view.isEmpty, isFalse);
      expect(view.toString(), isNot(contains('Tiệc')));
    });

    test(
      'an event with nothing is empty; a missing or deleted one is null',
      () async {
        final container = await _container(costsServer());
        container
          ..listen(eventCostsProvider('other'), (_, _) {})
          ..listen(eventCostsProvider('nope'), (_, _) {});

        expect(container.read(eventCostsProvider('other'))!.days, hasLength(1));
        expect(container.read(eventCostsProvider('nope')), isNull);
      },
    );

    test(
      'a change to a transaction of another event does not notify',
      () async {
        final container = await _container(costsServer());
        var calls = 0;
        container.listen(eventCostsProvider('E'), (_, _) => calls++);
        final useCases = container.read(transactionUseCasesProvider)!;
        final snapshot = container.read(ledgerStateProvider).value!.snapshot;
        final before = snapshot.transaction('elsewhere')!;

        final result = await useCases.update(
          snapshot: snapshot,
          before: before,
          draft: TransactionDraft(
            kind: TransactionKind.expense,
            amount: const Money(150, 'VND'),
            categoryId: 'food',
            accountId: 'A',
            occurredOn: before.occurredOn,
            occurredAt: before.occurredAt,
            eventId: 'other',
          ),
        );
        expect(result.isOk, isTrue, reason: '$result');
        await Future<void>.delayed(Duration.zero);

        expect(calls, 0);
      },
    );
  });

  group('eventTotalsView and eventNetTotals (Story 15.5)', () {
    MemoryLedgerServer totalsServer() {
      final server = MemoryLedgerServer();
      seedAccount(server, account('A'));
      seedCategory(server, category('hall', name: 'Tiệc'));
      seedCategory(server, category('gift', kind: CategoryKind.income));
      seedEvent(
        server,
        event(
          'E',
          budget: const Money(50000000, 'VND'),
          budgetItems: const [
            EventBudgetItem(
              id: 'b1',
              label: 'Tiệc',
              amount: Money(30000000, 'VND'),
              categoryId: 'hall',
            ),
          ],
        ),
      );
      seedEvent(server, event('quiet'));
      seedTransaction(
        server,
        expense(
          'hall-paid',
          amount: const Money(28000000, 'VND'),
          categoryId: 'hall',
          eventId: 'E',
        ),
      );
      seedTransaction(
        server,
        income(
          'gift-in',
          amount: const Money(5000000, 'VND'),
          categoryId: 'gift',
          eventId: 'E',
        ),
      );
      seedEventGuest(
        server,
        eventGuest(
          'g1',
          relation: 'Bạn bè',
          gift: const Money(9000000, 'VND'),
          giftVia: GiftVia.cash,
        ),
      );
      seedEventGuest(
        server,
        eventGuest(
          'g2',
          gift: const Money(4000000, 'VND'),
          giftVia: GiftVia.transfer,
        ),
      );
      return server;
    }

    test(
      'every number from eventTotals, the charts and the proposal',
      () async {
        final container = await _container(totalsServer());
        container.listen(eventTotalsViewProvider('E'), (_, _) {});

        final view = container.read(eventTotalsViewProvider('E'))!;

        expect(view.totals.net, const Money(-23000000, 'VND'));
        expect(view.netState, SummaryNetState.negative);
        expect(view.totals.giftDifference, const Money(8000000, 'VND'));
        expect([for (final s in view.categoryShares) s.id], ['hall']);
        expect(view.categoryNames['hall'], 'Tiệc');
        expect(
          [for (final r in view.relationRows) r.relation],
          ['Bạn bè', 'Họ hàng'],
        );
        expect(view.giftSplit!.cash, const Money(8000000, 'VND'));
        expect(view.giftSplit!.transfer, const Money(4000000, 'VND'));
        expect(view.lastGiftCategoryId, 'gift');
        expect(view.toString(), isNot(contains('Tiệc')));
        expect(container.read(eventTotalsViewProvider('nope')), isNull);
      },
    );

    test(
      'Tổng of every event that has a Thu or a Chi, none for the rest',
      () async {
        final container = await _container(totalsServer());
        container.listen(eventNetTotalsProvider, (_, _) {});

        expect(container.read(eventNetTotalsProvider), {
          'E': const Money(-23000000, 'VND'),
        });
      },
    );

    test('another members private fund is left out; the owner of the fund '
        'counts it', () async {
      final server = totalsServer();
      void seedPrivate(
        String membershipId,
        String fundId,
        Transaction transaction,
      ) {
        seedPrivateAccount(
          server,
          account(fundId, type: AccountType.fund),
          membershipId: membershipId,
        );
        server.serverWrite(
          '${ledgerZonePath(testHouseholdId, membershipId)}/'
          '$transactionsCollection/${transaction.id}',
          TransactionDto.fromTransaction(
            transaction,
            accountId: fundId,
            toAccountId: null,
            stamp: WriteStamp(
              writeOp: WriteOp.create,
              writeId: 'seed-${transaction.id}',
              editedAt: seededAt,
              updatedBy: 'owner-uid',
            ),
          ).toMap()..remove(LedgerFields.serverUpdatedAt),
        );
      }

      // Lan's private fund (another membership): never in Minh's numbers.
      seedPrivate(
        'm-lan',
        'fundLan',
        expense(
          'lan-spent',
          amount: const Money(500000, 'VND'),
          eventId: 'E',
          account: owned('fundLan'),
        ),
      );
      seedPrivate(
        'm-lan',
        'fundLan',
        income(
          'lan-in',
          amount: const Money(700000, 'VND'),
          categoryId: 'gift',
          eventId: 'E',
          account: owned('fundLan'),
        ),
      );
      // The member's own private fund: included.
      seedPrivate(
        testMembershipId,
        'fundMinh',
        expense(
          'minh-spent',
          amount: const Money(200000, 'VND'),
          eventId: 'E',
          account: owned('fundMinh'),
        ),
      );
      final container = await _container(server);
      container
        ..listen(eventTotalsViewProvider('E'), (_, _) {})
        ..listen(eventNetTotalsProvider, (_, _) {});

      final totals = container.read(eventTotalsViewProvider('E'))!.totals;
      expect(totals.income, const Money(5000000, 'VND'));
      expect(totals.spent, const Money(28200000, 'VND'));
      expect(totals.net, const Money(-23200000, 'VND'));
      expect(container.read(eventNetTotalsProvider)['E'], totals.net);
    });
  });
}
