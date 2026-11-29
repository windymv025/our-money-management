import 'dart:async';

import 'package:our_money/domain/sync/pending_changes_repository.dart';

/// [PendingChangesRepository] held in memory: 0 until the outbox connects
/// its real count (Epic 3). Tests set [count] to any number.
class MemoryPendingChangesRepository implements PendingChangesRepository {
  /// Creates the repository with [count] changes waiting.
  new({this._count = 0});

  int _count;

  final StreamController<int> _changes = StreamController<int>.broadcast();

  /// The number of changes waiting to sync.
  int get count => _count;

  /// Sets the number of changes waiting and tells every listener.
  set count(int value) {
    if (value == _count) return;
    _count = value;
    _changes.add(value);
  }

  @override
  Stream<int> watchCount() {
    StreamSubscription<int>? changes;
    late final StreamController<int> controller;
    controller = StreamController<int>(
      // Subscribes in the same step as it adds the current count, so no
      // change can fall between the two.
      onListen: () {
        controller.add(_count);
        changes = _changes.stream.listen(controller.add);
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }
}
