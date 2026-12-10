import 'dart:async';

import 'package:our_money/domain/core/ids.dart' as ids;
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/transactions/note_suggestion_repository.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';

/// The name of the background task, in its device lock
/// (`ourmoney.{hid}.note_suggestions`).
const String noteSuggestionTaskName = 'note_suggestions';

/// The background task that keeps the note suggestions of one user in one
/// household ([NoteSuggestionRepository]) up to date with the notes of the
/// household's [LedgerStore] (Story 3.15), which holds only what the user
/// sees: the shared book and their own private zone.
///
/// Every change of the ledger or of the stored suggestions starts one run
/// `delay` later (changes in quick succession make one run), through the
/// [BackgroundTaskRunner], so it waits for the server snapshots of every
/// ledger channel and never runs twice at once on the device. A run writes
/// [harvestNoteSuggestions] only while the ledger is loaded and once the
/// stored suggestions came from the server at least once since the
/// harvester started, and the cut-off of the last clearing is known
/// (Story 13.4: notes edited at or before it are not harvested). A session
/// opened offline does not harvest until it is online, so two devices
/// rarely create the same suggestion. What a run
/// saved counts as stored at once, so the next run does not write it again.
final class NoteSuggestionHarvester {
  /// Creates the harvester of user `uid` in household `householdId` and
  /// starts listening. `newId` makes the IDs of new suggestions.
  new({
    required this._store,
    required this._runner,
    required this._repository,
    required this._uid,
    required this._householdId,
    String Function()? newId,
    this._delay = const Duration(seconds: 2),
  }) : _newId = newId ?? ids.newId {
    _storedSubscription = _repository
        .watch(_uid, _householdId)
        .listen(_onStored, onError: (Object _, StackTrace _) {});
    _clearedSubscription = _repository
        .watchClearedAt(_uid)
        // A failed read means no cut-off: harvesting must not stay off.
        .listen(
          _onClearedAt,
          onError: (Object _, StackTrace _) {
            _onClearedAt(null);
          },
        );
    _ledgerSubscription = _store.watch().listen(
      (_) => _schedule(),
      onError: (Object _, StackTrace _) {},
    );
  }

  final LedgerStore _store;
  final BackgroundTaskRunner _runner;
  final NoteSuggestionRepository _repository;
  final String _uid;
  final String _householdId;
  final String Function() _newId;
  final Duration _delay;

  late final StreamSubscription<StoredNoteSuggestions> _storedSubscription;
  late final StreamSubscription<DateTime?> _clearedSubscription;
  late final StreamSubscription<LedgerState> _ledgerSubscription;
  Timer? _timer;
  List<NoteSuggestion>? _stored;
  DateTime? _clearedAt;
  bool _clearedSeen = false;
  bool _serverSeen = false;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;

  void _onStored(StoredNoteSuggestions stored) {
    if (_disposed) return;
    _stored = stored.items;
    if (stored.fromServer) _serverSeen = true;
    _schedule();
  }

  void _onClearedAt(DateTime? clearedAt) {
    if (_disposed) return;
    _clearedAt = clearedAt?.toUtc();
    _clearedSeen = true;
    _schedule();
  }

  void _schedule() {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(_delay, _start);
  }

  void _start() {
    _timer = null;
    if (_disposed) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    unawaited(
      _runner
          .run(
            noteSuggestionTaskName,
            needs: LedgerChannel.values.toSet(),
            task: _harvest,
          )
          .then((outcome) {
            _running = false;
            if (_disposed) return;
            // A change while this run waited, or the lock held elsewhere:
            // run once more.
            if (_again || outcome == BackgroundTaskOutcome.skipped) {
              _again = false;
              _schedule();
            }
          }),
    );
  }

  Future<void> _harvest() async {
    if (_disposed || !_serverSeen || !_clearedSeen) return;
    final stored = _stored;
    final ledger = _store.current;
    if (stored == null || !ledger.loaded) return;
    final writes = harvestNoteSuggestions(
      snapshot: ledger.snapshot,
      stored: stored,
      householdId: _householdId,
      newId: _newId,
      clearedAt: _clearedAt,
    );
    if (writes.isEmpty) return;
    final saved = await _repository.save(_uid, writes);
    if (_disposed || saved is! Ok) return;
    _stored = _merged(_stored ?? stored, writes);
  }

  /// [stored] with [writes] in place of the suggestions with their IDs,
  /// used last first.
  static List<NoteSuggestion> _merged(
    List<NoteSuggestion> stored,
    List<NoteSuggestion> writes,
  ) {
    final byId = {for (final suggestion in stored) suggestion.id: suggestion};
    for (final suggestion in writes) {
      byId[suggestion.id] = suggestion;
    }
    return byId.values.toList()
      ..sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
  }

  /// Stops the timer and both subscriptions; a run going on writes nothing
  /// more. Never throws.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    try {
      await Future.wait([
        _storedSubscription.cancel(),
        _clearedSubscription.cancel(),
        _ledgerSubscription.cancel(),
      ]);
    } on Object {
      // Nothing more to stop.
    }
  }
}
