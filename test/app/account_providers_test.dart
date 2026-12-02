import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_collapsed_groups_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';
import 'package:our_money/domain/auth/auth_user.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_household_repository.dart';
import '../support/fake_user_settings_repository.dart';

const String _otherId = '019b0000-0000-7000-8000-000000000001';

/// A [CollapsedGroupsRepository] whose reads answer only when the test
/// completes them, one [Completer] per read, keyed `{uid}/{householdId}`.
final class _SlowCollapsedGroups implements CollapsedGroupsRepository {
  final Map<String, Completer<Set<String>>> reads = {};
  final List<Set<String>> saved = [];

  @override
  Future<Set<String>> read(String uid, String householdId) =>
      (reads['$uid/$householdId'] = Completer<Set<String>>()).future;

  @override
  Future<void> save(String uid, String householdId, Set<String> keys) async =>
      saved.add(keys);
}

ProviderContainer _container({
  required FakeAuthService auth,
  required FakeHouseholdRepository households,
  required CollapsedGroupsRepository collapsed,
  bool ledger = false,
}) {
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      householdRepositoryProvider.overrideWithValue(households),
      userSettingsRepositoryProvider.overrideWithValue(
        FakeUserSettingsRepository(),
      ),
      collapsedGroupsRepositoryProvider.overrideWithValue(collapsed),
      if (ledger)
        ledgerBackendProvider.overrideWithValue(
          MemoryLedgerBackend(MemoryLedgerServer()),
        ),
    ],
  );
  addTearDown(container.dispose);
  container
    ..listen(collapsedGroupsProvider, (_, _) {})
    ..listen(accountUseCasesProvider, (_, _) {})
    ..listen(ledgerStoreProvider, (_, _) {});
  return container;
}

void main() {
  late FakeAuthService auth;
  late FakeHouseholdRepository households;
  late MemoryCollapsedGroupsRepository collapsed;

  setUp(() {
    auth = FakeAuthService.signedIn(const AuthUser(uid: 'user-a'));
    households = FakeHouseholdRepository.loading()
      ..emit([testHousehold(), testHousehold(id: _otherId, name: 'Nhà B')]);
    collapsed = MemoryCollapsedGroupsRepository();
  });

  group('collapsedGroupsProvider', () {
    test('reads the keys of the user in the open household, and keeps each '
        'toggle on the device', () async {
      collapsed.stored['user-a/$_otherId'] = {'g1'};
      final container = _container(
        auth: auth,
        households: households,
        collapsed: collapsed,
      );
      await pumpEventQueue();
      expect(container.read(collapsedGroupsProvider), {'g1'});

      container.read(collapsedGroupsProvider.notifier)
        ..toggle('g2')
        ..toggle(hiddenSectionKey)
        ..toggle('g1');
      expect(container.read(collapsedGroupsProvider), {'g2', hiddenSectionKey});
      await pumpEventQueue();
      expect(collapsed.stored['user-a/$_otherId'], {'g2', hiddenSectionKey});
    });

    test('another household or user reads its own keys', () async {
      collapsed.stored['user-a/$testHouseholdId'] = {'x'};
      collapsed.stored['user-b/$_otherId'] = {'y'};
      final container = _container(
        auth: auth,
        households: households,
        collapsed: collapsed,
      );
      await pumpEventQueue();
      expect(container.read(collapsedGroupsProvider), isEmpty);

      container
          .read(preferredHouseholdIdProvider.notifier)
          .set(testHouseholdId);
      await pumpEventQueue();
      expect(container.read(collapsedGroupsProvider), {'x'});

      auth.emit(const AuthUser(uid: 'user-b'));
      container.read(preferredHouseholdIdProvider.notifier).set(_otherId);
      await pumpEventQueue();
      expect(container.read(collapsedGroupsProvider), {'y'});
    });

    test('a toggle made before the device answers wins over the late '
        'answer', () async {
      final slow = _SlowCollapsedGroups();
      final container = _container(
        auth: auth,
        households: households,
        collapsed: slow,
      );
      await pumpEventQueue();
      expect(slow.reads.keys, ['user-a/$_otherId']);
      container.read(collapsedGroupsProvider.notifier).toggle('g1');
      slow.reads['user-a/$_otherId']!.complete({'old'});
      await pumpEventQueue();
      expect(container.read(collapsedGroupsProvider), {'g1'});
      expect(slow.saved, [
        {'g1'},
      ]);
    });

    test('a late answer for the household before does not replace the new '
        "household's state", () async {
      final slow = _SlowCollapsedGroups();
      final container = _container(
        auth: auth,
        households: households,
        collapsed: slow,
      );
      await pumpEventQueue();
      final first = slow.reads['user-a/$_otherId']!;
      container
          .read(preferredHouseholdIdProvider.notifier)
          .set(testHouseholdId);
      await pumpEventQueue();
      slow.reads['user-a/$testHouseholdId']!.complete({'new'});
      await pumpEventQueue();
      expect(container.read(collapsedGroupsProvider), {'new'});
      first.complete({'old'});
      await pumpEventQueue();
      expect(container.read(collapsedGroupsProvider), {'new'});
    });

    test('nobody signed in: empty, and a toggle keeps nothing', () async {
      auth.emit(null);
      final container = _container(
        auth: auth,
        households: households,
        collapsed: collapsed,
      );
      await pumpEventQueue();
      container.read(collapsedGroupsProvider.notifier).toggle('g1');
      await pumpEventQueue();
      expect(container.read(collapsedGroupsProvider), isEmpty);
      expect(collapsed.stored, isEmpty);
    });
  });

  test('accountUseCasesProvider follows the ledger writer', () async {
    final none = _container(
      auth: auth,
      households: households,
      collapsed: collapsed,
    );
    await pumpEventQueue();
    expect(none.read(accountUseCasesProvider), isNull);

    final withLedger = _container(
      auth: auth,
      households: households,
      collapsed: collapsed,
      ledger: true,
    );
    await pumpEventQueue();
    expect(withLedger.read(accountUseCasesProvider), isNotNull);
  });
}
