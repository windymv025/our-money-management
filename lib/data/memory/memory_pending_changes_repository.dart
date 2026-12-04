import 'dart:async';

import 'package:our_money/domain/sync/pending_changes_repository.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// [PendingChangesRepository] held in memory, for tests: nothing waits
/// until a test sets counts ([count], [setCount]), the age of the oldest
/// change ([oldestPendingAt]) and the IDs of the documents waiting
/// ([setPendingIds]) and the transactions not on the server
/// ([unsyncedTransactions]). It counts the calls of [settle], [discard]
/// and [clear]; [discard] and [clear] drop the counts as the outbox does.
class MemoryPendingChangesRepository implements PendingChangesRepository {
  /// Creates the repository with [count] changes waiting in household
  /// [householdId], the oldest made at `oldestPendingAt`.
  new({
    int count = 0,
    this.householdId = someHousehold,
    this._oldestPendingAt,
  }) {
    if (count > 0) _counts[householdId] = count;
  }

  /// The household [count] belongs to by default: one no test opens.
  static const String someHousehold = 'pending-household';

  /// The household [count] reads and writes.
  final String householdId;

  final Map<String, int> _counts = {};
  final Map<String, Set<String>> _ids = {};
  DateTime? _oldestPendingAt;

  final StreamController<PendingChanges> _changes =
      StreamController<PendingChanges>.broadcast();

  /// The transactions of the changes not on the server, by household,
  /// as [unsyncedTransactionsOf] returns them; [discard] and [clear] drop
  /// them.
  final Map<String, List<Transaction>> unsyncedTransactions = {};

  /// How many times [settle] was called.
  int settles = 0;

  /// The household of each [discard] call, in order.
  final List<String> discards = [];

  /// How many times [clear] was called.
  int clears = 0;

  /// Called by [settle], for example to see what is on screen then.
  void Function()? onSettle;

  /// Called by [clear], for example to check the order of the calls.
  void Function()? onClear;

  /// The changes waiting now.
  PendingChanges get current => PendingChanges(
    byHousehold: _counts,
    oldestPendingAt: _oldestPendingAt,
    pendingIdsByHousehold: _ids,
  );

  /// The number of changes waiting in [householdId].
  int get count => _counts[householdId] ?? 0;

  /// Sets the number of changes waiting in [householdId] and tells every
  /// listener.
  set count(int value) => setCount(householdId, value);

  /// Sets the number of changes waiting in household [id] and tells every
  /// listener.
  void setCount(String id, int value) {
    if ((_counts[id] ?? 0) == value) return;
    if (value > 0) {
      _counts[id] = value;
    } else {
      _counts.remove(id);
    }
    _changes.add(current);
  }

  /// Sets the IDs of the documents waiting to sync in household
  /// [householdId] (none when [ids] is empty) and tells every listener.
  void setPendingIds(String householdId, Set<String> ids) {
    final kept = _ids[householdId] ?? const <String>{};
    if (kept.length == ids.length && kept.containsAll(ids)) return;
    if (ids.isEmpty) {
      _ids.remove(householdId);
    } else {
      _ids[householdId] = {...ids};
    }
    _changes.add(current);
  }

  /// When the oldest waiting change was made.
  DateTime? get oldestPendingAt => _oldestPendingAt;

  set oldestPendingAt(DateTime? value) {
    if (value == _oldestPendingAt) return;
    _oldestPendingAt = value;
    _changes.add(current);
  }

  @override
  Stream<PendingChanges> watch() {
    StreamSubscription<PendingChanges>? changes;
    late final StreamController<PendingChanges> controller;
    controller = StreamController<PendingChanges>(
      // Subscribes in the same step as it adds the current changes, so no
      // change can fall between the two.
      onListen: () {
        controller.add(current);
        changes = _changes.stream.listen(controller.add);
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Stream<int> watchCount() =>
      watch().map((changes) => changes.total).distinct();

  @override
  Future<List<Transaction>> unsyncedTransactionsOf(String householdId) async =>
      List.of(unsyncedTransactions[householdId] ?? const <Transaction>[]);

  @override
  Future<void> discard(String householdId) async {
    discards.add(householdId);
    unsyncedTransactions.remove(householdId);
    setCount(householdId, 0);
    setPendingIds(householdId, const {});
  }

  @override
  Future<void> settle() async {
    settles++;
    onSettle?.call();
  }

  @override
  Future<void> clear() async {
    clears++;
    onClear?.call();
    unsyncedTransactions.clear();
    if (_counts.isEmpty && _ids.isEmpty && _oldestPendingAt == null) return;
    _counts.clear();
    _ids.clear();
    _oldestPendingAt = null;
    _changes.add(current);
  }
}
