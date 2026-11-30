import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/services/home_screen_hint_service.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_connectivity_service.dart';
import '../support/fake_home_screen_hint_service.dart';
import '../support/fake_household_repository.dart';
import '../support/fake_user_settings_repository.dart';

void main() {
  group('staleSyncWarningProvider', () {
    late DateTime now;
    late MemoryPendingChangesRepository pending;

    ProviderContainer container(HomeScreenHintService hint) {
      final created = ProviderContainer(
        overrides: [
          homeScreenHintServiceProvider.overrideWithValue(hint),
          pendingChangesRepositoryProvider.overrideWithValue(pending),
          appClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(created.dispose);
      created.listen(staleSyncWarningProvider, (_, _) {});
      return created;
    }

    setUp(() {
      now = DateTime(2026, 12, 1, 9);
      pending = MemoryPendingChangesRepository(
        count: 4,
        oldestPendingAt: DateTime(
          2026,
          12,
          1,
          9,
        ).toUtc().subtract(const Duration(hours: 23)),
      );
    });

    testWidgets('Safari tab: nothing under 24 hours, the warning right when '
        'the oldest change turns 24 hours old', (tester) async {
      final c = container(FakeHomeScreenHintService());
      await tester.pump();
      expect(c.read(staleSyncWarningProvider), isNull);

      now = now.add(const Duration(minutes: 59));
      await tester.pump(const Duration(minutes: 59));
      expect(c.read(staleSyncWarningProvider), isNull);

      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      expect(c.read(staleSyncWarningProvider), (count: 4, inTab: true));

      // Synced: gone.
      pending
        ..count = 0
        ..oldestPendingAt = null;
      await tester.pump();
      expect(c.read(staleSyncWarningProvider), isNull);
    });

    testWidgets('from the Home Screen: the warning without the tab part', (
      tester,
    ) async {
      now = now.add(const Duration(hours: 2));
      final c = container(
        FakeHomeScreenHintService(
          inIphoneSafariTab: false,
          onIphoneSafari: true,
        ),
      );
      await tester.pump();
      expect(c.read(staleSyncWarningProvider), (count: 4, inTab: false));
    });

    testWidgets('not Safari on an iPhone: never', (tester) async {
      now = now.add(const Duration(days: 3));
      final c = container(const NoHomeScreenHintService());
      await tester.pump();
      expect(c.read(staleSyncWarningProvider), isNull);
    });
  });

  group('outboxSettlerProvider', () {
    late FakeAuthService auth;
    late FakeConnectivityService connectivity;
    late MemoryPendingChangesRepository pending;
    late MemoryLedgerServer server;

    ProviderContainer container({bool withLedger = true}) {
      final created = ProviderContainer(
        overrides: [
          authServiceProvider.overrideWithValue(auth),
          householdRepositoryProvider.overrideWithValue(
            FakeHouseholdRepository.owner(),
          ),
          userSettingsRepositoryProvider.overrideWithValue(
            FakeUserSettingsRepository(),
          ),
          connectivityServiceProvider.overrideWithValue(connectivity),
          pendingChangesRepositoryProvider.overrideWithValue(pending),
          if (withLedger)
            ledgerBackendProvider.overrideWithValue(
              MemoryLedgerBackend(server),
            ),
        ],
      );
      addTearDown(created.dispose);
      created
        ..listen(ledgerStoreProvider, (_, _) {})
        ..listen(outboxSettlerProvider, (_, _) {});
      return created;
    }

    setUp(() {
      auth = FakeAuthService.signedIn(const AuthUser(uid: 'user-a'));
      connectivity = FakeConnectivityService();
      pending = MemoryPendingChangesRepository();
      server = MemoryLedgerServer();
    });

    test('settles once at start, after the open household synced', () async {
      server.reachable = false;
      container();
      await pumpEventQueue();
      expect(pending.settles, 0, reason: 'its channels have not synced yet');

      server.reachable = true;
      await pumpEventQueue();
      expect(pending.settles, 1);

      // Nothing else starts another round.
      await pumpEventQueue();
      expect(pending.settles, 1);
    });

    test(
      'without a ledger, settles once the household shown is known',
      () async {
        container(withLedger: false);
        await pumpEventQueue();
        expect(pending.settles, 1);
      },
    );

    test('settles again each time the device is online again', () async {
      container();
      await pumpEventQueue();
      expect(pending.settles, 1);

      connectivity.online = false;
      await pumpEventQueue();
      expect(pending.settles, 1);
      connectivity.online = true;
      await pumpEventQueue();
      expect(pending.settles, 2);
      // Still online: no new round.
      connectivity.online = true;
      await pumpEventQueue();
      expect(pending.settles, 2);
    });

    test('a store disposed before it synced (another household opened) '
        'hands the start settle over to the new store', () async {
      final households = FakeHouseholdRepository.loading()
        ..emit([
          testHousehold(),
          testHousehold(id: '019b0000-0000-7000-8000-000000000001'),
        ]);
      server.reachable = false;
      final c = ProviderContainer(
        overrides: [
          authServiceProvider.overrideWithValue(auth),
          householdRepositoryProvider.overrideWithValue(households),
          userSettingsRepositoryProvider.overrideWithValue(
            FakeUserSettingsRepository(),
          ),
          connectivityServiceProvider.overrideWithValue(connectivity),
          pendingChangesRepositoryProvider.overrideWithValue(pending),
          ledgerBackendProvider.overrideWithValue(MemoryLedgerBackend(server)),
        ],
      );
      addTearDown(c.dispose);
      c
        ..listen(ledgerStoreProvider, (_, _) {})
        ..listen(outboxSettlerProvider, (_, _) {});
      await pumpEventQueue();
      final first = c.read(ledgerStoreProvider)!;

      c.read(preferredHouseholdIdProvider.notifier).set(testHouseholdId);
      await pumpEventQueue();
      expect(first.isDisposed, isTrue);
      expect(pending.settles, 0);

      server.reachable = true;
      await pumpEventQueue();
      expect(pending.settles, 1);
    });

    test('nobody signed in: never', () async {
      auth = FakeAuthService.signedOut();
      container();
      await pumpEventQueue();
      connectivity
        ..online = false
        ..online = true;
      await pumpEventQueue();
      expect(pending.settles, 0);
    });
  });
}
