import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';

void main() {
  test('counts 0 by default', () async {
    final repository = MemoryPendingChangesRepository();

    expect(repository.count, 0);
    expect(await repository.watchCount().first, 0);
  });

  test('a listener gets the current count first, then every change', () async {
    final repository = MemoryPendingChangesRepository(count: 3);
    final seen = <int>[];
    final subscription = repository.watchCount().listen(seen.add);
    await pumpEventQueue();

    repository
      ..count = 1
      ..count = 1
      ..count = 0;
    await pumpEventQueue();

    expect(seen, [3, 1, 0]);
    await subscription.cancel();
  });

  test('a change made right after listening is not missed', () async {
    final repository = MemoryPendingChangesRepository(count: 2);
    final seen = <int>[];
    final subscription = repository.watchCount().listen(seen.add);
    repository.count = 5;
    await pumpEventQueue();

    expect(seen, [2, 5]);
    await subscription.cancel();
  });

  test('each listener starts from the count of its own time', () async {
    final repository = MemoryPendingChangesRepository(count: 1);
    final first = <int>[];
    final a = repository.watchCount().listen(first.add);
    await pumpEventQueue();
    repository.count = 4;
    await pumpEventQueue();
    final second = <int>[];
    final b = repository.watchCount().listen(second.add);
    await pumpEventQueue();

    expect(first, [1, 4]);
    expect(second, [4]);
    await a.cancel();
    await b.cancel();
  });

  group('pending document IDs (Story 3.10)', () {
    test('setPendingIds tells listeners; empty drops the household', () async {
      final repository = MemoryPendingChangesRepository();
      final seen = <PendingChanges>[];
      final subscription = repository.watch().listen(seen.add);
      await pumpEventQueue();

      repository
        ..setPendingIds('h1', {'t1', 't1-fee'})
        ..setPendingIds('h1', {'t1-fee', 't1'})
        ..setPendingIds('h1', const {});
      await pumpEventQueue();

      expect(seen, hasLength(3));
      expect(seen[1].isPending('h1', 't1'), isTrue);
      expect(seen[1].isPending('h1', 't1-fee'), isTrue);
      expect(seen[1].isPending('h2', 't1'), isFalse);
      expect(seen[1].pendingIdsOf('h1'), {'t1', 't1-fee'});
      expect(seen[2].isPending('h1', 't1'), isFalse);
      expect(seen[2].pendingIdsByHousehold, isEmpty);
      await subscription.cancel();
    });

    test('discard and clear drop the IDs too', () async {
      final repository = MemoryPendingChangesRepository()
        ..setPendingIds('h1', {'a'})
        ..setPendingIds('h2', {'b'});

      await repository.discard('h1');
      expect(repository.current.pendingIdsOf('h1'), isEmpty);
      expect(repository.current.pendingIdsOf('h2'), {'b'});

      await repository.clear();
      expect(repository.current.pendingIdsByHousehold, isEmpty);
    });
  });

  group('PendingChanges equality', () {
    test('equal with the same counts, time and IDs, in any order', () {
      final at = DateTime.utc(2026, 12);
      final a = PendingChanges(
        byHousehold: const {'h1': 2},
        oldestPendingAt: at,
        pendingIdsByHousehold: const {
          'h1': {'x', 'y'},
        },
      );
      final b = PendingChanges(
        byHousehold: const {'h1': 2},
        oldestPendingAt: at,
        pendingIdsByHousehold: const {
          'h1': {'y', 'x'},
          'h2': {},
        },
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('different IDs: not equal', () {
      final a = PendingChanges(
        byHousehold: const {'h1': 1},
        pendingIdsByHousehold: const {
          'h1': {'x'},
        },
      );
      final b = PendingChanges(
        byHousehold: const {'h1': 1},
        pendingIdsByHousehold: const {
          'h1': {'y'},
        },
      );
      expect(a, isNot(b));
      expect(PendingChanges(byHousehold: const {'h1': 1}), isNot(a));
    });
  });
}
