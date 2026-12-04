import 'dart:async';

import 'package:our_money/domain/auth/account_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

/// An [AccountRepository] for tests: the tombstone is set by hand
/// ([emitDeleted]) and shared by every uid; every [deleteAccount] call is
/// kept in [calls] and answers [result] (success by default), after [hold]
/// when set. With [tombstoneOnDelete], a call emits the tombstone before it
/// answers, as the server commits it first.
class FakeAccountRepository implements AccountRepository {
  /// A repository whose account carries the tombstone when [deleted].
  new({this._deleted = false});

  bool _deleted;
  final StreamController<bool> _changes = StreamController<bool>.broadcast();

  /// The new owners of every [deleteAccount] call, in order.
  final List<Map<String, String>> calls = [];

  /// The answer of each [deleteAccount] call, given the number of calls so
  /// far (1 for the first); success by default.
  Result<void, Failure> Function(int call) result = (_) => const Ok(null);

  /// Whether a [deleteAccount] call emits the tombstone before it answers.
  bool tombstoneOnDelete = false;

  /// When set, every [deleteAccount] call waits for it before answering.
  Completer<void>? hold;

  /// Whether the account carries the tombstone now.
  bool get deleted => _deleted;

  /// Sets the tombstone (or takes it off) and tells the listeners.
  void emitDeleted({bool deleted = true}) {
    _deleted = deleted;
    _changes.add(deleted);
  }

  @override
  Stream<bool> watchAccountDeleted(String uid) async* {
    yield _deleted;
    yield* _changes.stream;
  }

  @override
  Future<Result<void, Failure>> deleteAccount(
    Map<String, String> newOwners,
  ) async {
    calls.add(Map.of(newOwners));
    await hold?.future;
    if (tombstoneOnDelete && !_deleted) {
      emitDeleted();
      // Lets the listeners hear it before the answer.
      await Future<void>.delayed(Duration.zero);
    }
    return result(calls.length);
  }

  /// Closes the stream.
  Future<void> dispose() => _changes.close();
}
