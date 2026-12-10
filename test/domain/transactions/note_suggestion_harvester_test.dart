import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_note_suggestion_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/transactions/note_suggestion_harvester.dart';
import 'package:our_money/domain/transactions/note_suggestion_repository.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

const String _uid = 'u-me';
const String _hid = '019a0000-0000-7000-8000-000000000001';
const Duration _delay = Duration(seconds: 2);

/// A [LedgerSource] the test feeds by hand.
final class _FakeSource implements LedgerSource {
  final StreamController<LedgerSourceState> _states =
      StreamController<LedgerSourceState>.broadcast();

  /// Delivers [transactions] with every channel loaded (and from the
  /// server when [synced]).
  void deliver(Iterable<Transaction> transactions, {bool synced = true}) =>
      _states.add(
        LedgerSourceState(
          transactions: {for (final tx in transactions) tx.id: tx},
          loadedChannels: LedgerChannel.values.toSet(),
          serverSyncedChannels: synced ? LedgerChannel.values.toSet() : {},
        ),
      );

  /// Delivers a state where no channel loaded yet, but all synced.
  void deliverNotLoaded(Iterable<Transaction> transactions) => _states.add(
    LedgerSourceState(
      transactions: {for (final tx in transactions) tx.id: tx},
      serverSyncedChannels: LedgerChannel.values.toSet(),
    ),
  );

  @override
  Stream<LedgerSourceState> watch() => _states.stream;

  @override
  Future<void> close() => _states.close();
}

/// A [NoteSuggestionRepository] whose reads the test sends by hand.
final class _ManualRepository implements NoteSuggestionRepository {
  final StreamController<StoredNoteSuggestions> reads =
      StreamController.broadcast();
  final List<List<NoteSuggestion>> saves = [];

  /// The cut-off of the last clearing, sent by hand; none by default.
  final StreamController<DateTime?> clearedReads = StreamController.broadcast();

  /// Whether [watchClearedAt] answers `null` at once. When `false`, the
  /// cut-off is unknown until the test sends it.
  bool clearedKnown = true;

  @override
  Stream<DateTime?> watchClearedAt(String uid) async* {
    if (clearedKnown) yield null;
    yield* clearedReads.stream;
  }

  @override
  Future<Result<void, Failure>> clear(String uid, DateTime at) async =>
      const Ok(null);

  @override
  Stream<StoredNoteSuggestions> watch(String uid, String householdId) =>
      reads.stream;

  @override
  Future<Result<void, Failure>> save(
    String uid,
    List<NoteSuggestion> suggestions,
  ) async {
    saves.add(suggestions);
    return const Ok(null);
  }
}

Transaction _noted(String id, String note, {int minute = 0}) => expense(
  id,
  amount: vnd(10000),
  note: note,
).copyWith(editedAt: DateTime.utc(2026, 12, 1, 8, minute));

void main() {
  late _FakeSource source;
  late LedgerStore store;
  late BackgroundTaskRunner runner;
  var ids = 0;

  String newId() => 'id-${++ids}';

  // Built inside each fakeAsync zone, so every stream and timer runs on
  // its fake clock.
  void start() {
    ids = 0;
    source = _FakeSource();
    store = LedgerStore(source);
    runner = BackgroundTaskRunner(
      store: store,
      lock: InProcessDeviceLock(),
      householdId: _hid,
    );
  }

  NoteSuggestionHarvester harvester(NoteSuggestionRepository repository) =>
      NoteSuggestionHarvester(
        store: store,
        runner: runner,
        repository: repository,
        uid: _uid,
        householdId: _hid,
        newId: newId,
      );

  test('harvests the notes of the ledger once it is loaded and synced', () {
    fakeAsync((async) {
      start();
      final repository = MemoryNoteSuggestionRepository();
      final task = harvester(repository);
      source.deliver([
        _noted('t1', 'Học phí Bin', minute: 1),
        _noted('t2', 'Đi chợ', minute: 2),
      ]);
      async.elapse(_delay);

      expect(repository.saves, hasLength(1));
      expect(repository.saves.single.uid, _uid);
      expect(
        repository.storedOf(_uid).map((s) => (s.id, s.text, s.householdId)),
        unorderedEquals([
          ('id-1', 'Đi chợ', _hid),
          ('id-2', 'Học phí Bin', _hid),
        ]),
      );
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('changes in quick succession make one run, after the delay', () {
    fakeAsync((async) {
      start();
      final repository = MemoryNoteSuggestionRepository();
      final task = harvester(repository);
      source.deliver([_noted('t1', 'Một')]);
      async.elapse(const Duration(seconds: 1));
      source.deliver([_noted('t1', 'Một'), _noted('t2', 'Hai')]);
      async.elapse(const Duration(seconds: 1));
      source.deliver([
        _noted('t1', 'Một'),
        _noted('t2', 'Hai'),
        _noted('t3', 'Ba'),
      ]);
      async.elapse(const Duration(milliseconds: 1999));
      expect(repository.saves, isEmpty);

      async.elapse(const Duration(milliseconds: 1));
      expect(repository.saves, hasLength(1));
      expect(repository.saves.single.suggestions, hasLength(3));
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('does not write again what it saved, nor what is stored', () {
    fakeAsync((async) {
      start();
      final repository = MemoryNoteSuggestionRepository()
        ..seed(_uid, [
          NoteSuggestion(
            id: 'stored',
            householdId: _hid,
            text: 'Đi chợ',
            lastUsedAt: DateTime.utc(2026, 12, 1, 8, 2),
          ),
        ]);
      final task = harvester(repository);
      final ledger = [
        _noted('t1', 'Đi chợ', minute: 2),
        _noted('t2', 'Cà phê', minute: 3),
      ];
      source.deliver(ledger);
      async.elapse(_delay * 3);
      expect(repository.saves, hasLength(1));
      expect(repository.saves.single.suggestions.single.text, 'Cà phê');

      // The ledger changes without a new note: nothing more to write.
      source.deliver([...ledger, _noted('t3', '')]);
      async.elapse(_delay * 3);
      expect(repository.saves, hasLength(1));

      // A note used again later updates the stored suggestion.
      source.deliver([...ledger, _noted('t4', 'đi chợ', minute: 9)]);
      async.elapse(_delay * 3);
      expect(repository.saves, hasLength(2));
      final update = repository.saves.last.suggestions.single;
      expect((update.id, update.text), ('stored', 'đi chợ'));
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('saved suggestions count as stored before the next read comes', () {
    fakeAsync((async) {
      start();
      final repository = _ManualRepository();
      final task = harvester(repository);
      repository.reads.add(
        const StoredNoteSuggestions(items: [], fromServer: true),
      );
      source.deliver([_noted('t1', 'Đi chợ')]);
      async.elapse(_delay);
      expect(repository.saves, hasLength(1));

      // The ledger changes again before the store reads the write back.
      source.deliver([_noted('t1', 'Đi chợ'), _noted('t2', '')]);
      async.elapse(_delay);
      expect(repository.saves, hasLength(1));
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('does not harvest notes edited before the clearing cut-off', () {
    fakeAsync((async) {
      start();
      final repository = _ManualRepository()..clearedKnown = false;
      final task = harvester(repository);
      async.flushMicrotasks();
      repository.reads.add(
        const StoredNoteSuggestions(items: [], fromServer: true),
      );
      repository.clearedReads.add(DateTime.utc(2026, 12, 1, 8, 5));
      source.deliver([
        _noted('t1', 'Cũ', minute: 1),
        _noted('t2', 'Mới', minute: 9),
      ]);
      async.elapse(_delay);

      expect(repository.saves, hasLength(1));
      expect(repository.saves.single.map((s) => s.text), ['Mới']);
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('waits until the clearing cut-off is known', () {
    fakeAsync((async) {
      start();
      final repository = _ManualRepository()..clearedKnown = false;
      final task = harvester(repository);
      repository.reads.add(
        const StoredNoteSuggestions(items: [], fromServer: true),
      );
      source.deliver([_noted('t1', 'Đi chợ')]);
      async.elapse(_delay * 2);
      expect(repository.saves, isEmpty);

      repository.clearedReads.add(null);
      async.elapse(_delay);
      expect(repository.saves, hasLength(1));
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('a failed read of the cut-off counts as no cut-off', () {
    fakeAsync((async) {
      start();
      final repository = _ManualRepository()..clearedKnown = false;
      final task = harvester(repository);
      repository.reads.add(
        const StoredNoteSuggestions(items: [], fromServer: true),
      );
      source.deliver([_noted('t1', 'Đi chợ')]);
      async.elapse(_delay * 2);
      expect(repository.saves, isEmpty);

      repository.clearedReads.addError(StateError('denied'));
      async.elapse(_delay);
      expect(repository.saves, hasLength(1));
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('waits for a server read of the stored suggestions', () {
    fakeAsync((async) {
      start();
      final repository = _ManualRepository();
      final task = harvester(repository);
      repository.reads.add(
        const StoredNoteSuggestions(items: [], fromServer: false),
      );
      source.deliver([_noted('t1', 'Đi chợ')]);
      async.elapse(_delay * 2);
      expect(repository.saves, isEmpty);

      repository.reads.add(
        const StoredNoteSuggestions(items: [], fromServer: true),
      );
      async.elapse(_delay);
      expect(repository.saves, hasLength(1));

      // Later reads from the cache do not stop it.
      repository.reads.add(
        const StoredNoteSuggestions(items: [], fromServer: false),
      );
      source.deliver([_noted('t1', 'Đi chợ'), _noted('t2', 'Xăng')]);
      async.elapse(_delay);
      expect(repository.saves, hasLength(2));
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('a failed read of the stored suggestions writes nothing and throws '
      'nothing', () {
    final uncaught = <Object>[];
    runZonedGuarded(() {
      fakeAsync((async) {
        start();
        final repository = _ManualRepository();
        final task = harvester(repository);
        // For example the index is not deployed yet.
        repository.reads.addError(StateError('failed-precondition'));
        source.deliver([_noted('t1', 'Đi chợ')]);
        async.elapse(_delay * 2);
        expect(repository.saves, isEmpty);
        unawaited(task.dispose());
        unawaited(store.dispose());
        async.flushMicrotasks();
      });
    }, (error, _) => uncaught.add(error));
    expect(uncaught, isEmpty);
  });

  test('waits until the ledger is loaded and synced from the server', () {
    fakeAsync((async) {
      start();
      final repository = MemoryNoteSuggestionRepository();
      final task = harvester(repository);
      source.deliverNotLoaded([_noted('t1', 'Đi chợ')]);
      async.elapse(_delay * 2);
      expect(repository.saves, isEmpty);

      source.deliver([_noted('t1', 'Đi chợ')], synced: false);
      async.elapse(_delay * 2);
      expect(repository.saves, isEmpty);

      source.deliver([_noted('t1', 'Đi chợ')]);
      async.elapse(_delay);
      expect(repository.saves, hasLength(1));
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('runs under the device lock ourmoney.{hid}.note_suggestions', () {
    fakeAsync((async) {
      start();
      final lock = InProcessDeviceLock();
      runner = BackgroundTaskRunner(
        store: store,
        lock: lock,
        householdId: _hid,
      );
      final repository = MemoryNoteSuggestionRepository();
      final task = harvester(repository);
      final release = Completer<void>();
      // Another tab (here: another task) holds the lock.
      unawaited(
        lock.tryRun(
          runner.lockName(noteSuggestionTaskName),
          () => release.future,
        ),
      );
      source.deliver([_noted('t1', 'Đi chợ')]);
      async.elapse(_delay);
      expect(repository.saves, isEmpty);

      // Once the lock is free, it runs again by itself.
      release.complete();
      async.elapse(_delay);
      expect(repository.saves, hasLength(1));
      expect(
        runner.lockName(noteSuggestionTaskName),
        'ourmoney.$_hid.note_suggestions',
      );
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('a failed save is tried again on the next change', () {
    fakeAsync((async) {
      start();
      final repository = MemoryNoteSuggestionRepository()
        ..failSaves = const SyncRejectedFailure();
      final task = harvester(repository);
      source.deliver([_noted('t1', 'Đi chợ')]);
      async.elapse(_delay);
      expect(repository.storedOf(_uid), isEmpty);

      repository.failSaves = null;
      source.deliver([_noted('t1', 'Đi chợ'), _noted('t2', '')]);
      async.elapse(_delay);
      expect(repository.storedOf(_uid).single.text, 'Đi chợ');
      unawaited(task.dispose());
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });

  test('dispose stops the timer and the listeners', () {
    fakeAsync((async) {
      start();
      final repository = _ManualRepository();
      final task = harvester(repository);
      repository.reads.add(
        const StoredNoteSuggestions(items: [], fromServer: true),
      );
      source.deliver([_noted('t1', 'Đi chợ')]);
      async.flushMicrotasks();
      expect(async.pendingTimers, isNotEmpty);
      expect(repository.reads.hasListener, isTrue);

      unawaited(task.dispose());
      async.flushMicrotasks();
      expect(async.pendingTimers, isEmpty);
      expect(repository.reads.hasListener, isFalse);

      source.deliver([_noted('t1', 'Đi chợ'), _noted('t2', 'Xăng')]);
      async.elapse(_delay * 2);
      expect(repository.saves, isEmpty);
      unawaited(store.dispose());
      async.flushMicrotasks();
    });
  });
}
