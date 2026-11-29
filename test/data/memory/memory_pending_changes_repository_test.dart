import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';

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
}
