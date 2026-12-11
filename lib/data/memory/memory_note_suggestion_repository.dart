import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/transactions/note_suggestion_repository.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';

/// [NoteSuggestionRepository] in memory: the default of the app before
/// `bootstrap` overrides it, and for tests. Every read counts as from the
/// server.
final class MemoryNoteSuggestionRepository implements NoteSuggestionRepository {
  /// Creates an empty repository.
  new();

  final Map<String, Map<String, NoteSuggestion>> _byUser = {};
  final StreamController<String> _changes = StreamController.broadcast(
    sync: true,
  );

  /// Every [save] call, in order: the user and the suggestions written.
  final List<({String uid, List<NoteSuggestion> suggestions})> saves = [];

  final Map<String, DateTime> _clearedAt = {};
  final StreamController<String> _clearedChanges = StreamController.broadcast(
    sync: true,
  );

  /// Every [clear] call, in order: the user and the cut-off.
  final List<({String uid, DateTime at})> clears = [];

  /// When set, [save] fails with it and writes nothing.
  Failure? failSaves;

  /// Stores [suggestions] of [uid] without counting as a [save].
  void seed(String uid, Iterable<NoteSuggestion> suggestions) {
    final stored = _byUser.putIfAbsent(uid, () => {});
    for (final suggestion in suggestions) {
      stored[suggestion.id] = suggestion;
    }
    _changes.add(uid);
  }

  /// Every stored suggestion of [uid], of every household.
  List<NoteSuggestion> storedOf(String uid) =>
      List.unmodifiable(_byUser[uid]?.values ?? const <NoteSuggestion>[]);

  StoredNoteSuggestions _read(String uid, String householdId) {
    final items =
        (_byUser[uid]?.values ?? const <NoteSuggestion>[])
            .where((suggestion) => suggestion.householdId == householdId)
            .toList()
          ..sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
    return StoredNoteSuggestions(
      items: List.unmodifiable(items.take(noteSuggestionLoadLimit)),
      fromServer: true,
    );
  }

  @override
  Stream<StoredNoteSuggestions> watch(String uid, String householdId) {
    late final StreamController<StoredNoteSuggestions> controller;
    StreamSubscription<String>? changes;
    controller = StreamController<StoredNoteSuggestions>(
      onListen: () {
        controller.add(_read(uid, householdId));
        changes = _changes.stream
            .where((changed) => changed == uid)
            .listen((_) => controller.add(_read(uid, householdId)));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Stream<DateTime?> watchClearedAt(String uid) {
    late final StreamController<DateTime?> controller;
    StreamSubscription<String>? changes;
    controller = StreamController<DateTime?>(
      onListen: () {
        controller.add(_clearedAt[uid]);
        changes = _clearedChanges.stream
            .where((changed) => changed == uid)
            .listen((_) => controller.add(_clearedAt[uid]));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<Result<void, Failure>> clear(String uid, DateTime at) async {
    final failure = failSaves;
    if (failure != null) return Err(failure);
    clears.add((uid: uid, at: at));
    _clearedAt[uid] = at;
    _clearedChanges.add(uid);
    _byUser[uid]?.clear();
    _changes.add(uid);
    return const Ok(null);
  }

  @override
  Future<Result<void, Failure>> save(
    String uid,
    List<NoteSuggestion> suggestions,
  ) async {
    final failure = failSaves;
    if (failure != null) return Err(failure);
    saves.add((uid: uid, suggestions: List.unmodifiable(suggestions)));
    seed(uid, suggestions);
    return const Ok(null);
  }
}
