import 'dart:async';

import 'package:our_money/domain/sync/local_data_repository.dart';

/// A [LocalDataRepository] for tests: counts [clear] calls, optionally waits
/// for [hold] or throws [error], and adds `clear` to [log]; counts
/// [clearLeftovers] calls, which answer [leftovers].
class FakeLocalDataRepository implements LocalDataRepository {
  /// Creates the fake, adding its calls to [log] when given.
  new({this.log});

  /// A list shared with other fakes, to check the order of calls.
  final List<String>? log;

  /// How many times [clear] was called.
  int clears = 0;

  /// When set, [clear] waits for it.
  Completer<void>? hold;

  /// When set, [clear] throws it (a broken adapter: the port never throws).
  Exception? error;

  /// What [clearLeftovers] returns.
  bool leftovers = false;

  /// How many times [clearLeftovers] was called.
  int leftoverClears = 0;

  @override
  Future<bool> clearLeftovers() async {
    leftoverClears++;
    log?.add('clearLeftovers');
    return leftovers;
  }

  @override
  Future<void> clear() async {
    clears++;
    log?.add('clear');
    await hold?.future;
    final failure = error;
    if (failure != null) throw failure;
  }
}

/// A page reloader for tests: counts the reloads, and adds `reload` to
/// [log]. Pass [call] as the `PageReloader`.
class FakePageReloader {
  /// Creates the fake, adding its calls to [log] when given.
  new({this.log});

  /// A list shared with other fakes, to check the order of calls.
  final List<String>? log;

  /// How many times the page was reloaded.
  int reloads = 0;

  /// Reloads the page.
  void call() {
    reloads++;
    log?.add('reload');
  }
}
