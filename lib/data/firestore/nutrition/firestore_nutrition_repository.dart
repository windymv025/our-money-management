import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_feed.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/firestore/sync/firestore_values.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/services/error_reporter.dart';

/// Fixed `reason` of every [NutritionSyncError] report.
const String nutritionSyncErrorReason = 'nutrition sync failed';

/// Reported when a nutrition listener stops on an error other than
/// `permission-denied` (which only means the membership ended). Holds only
/// the [collection] name and the error [code] (AD-15, AD-35).
@immutable
final class NutritionSyncError implements Exception {
  /// Creates the report.
  const new(this.collection, this.code);

  /// One of [nutritionCollections].
  final String collection;

  /// The `FirebaseException.code`, or `unexpected`.
  final String code;

  @override
  String toString() => 'NutritionSyncError($collection, $code)';
}

/// [NutritionRepository] on Firestore (AD-21, AD-35), one delta listener per
/// collection, in the way of the ledger source:
///
/// 1. the base: the whole collection from the cache (`Source.cache`);
/// 2. the saved mark ([SyncMarks]), unless the cache holds fewer documents
///    than when it was saved ([usableMark]);
/// 3. a listener with metadata changes on `server_updated_at >= mark` (the
///    whole collection at mark 0), with no `limit`: all the household's
///    nutrition data is loaded. After each snapshot neither from the cache
///    nor with pending writes, the mark and the document count are saved.
///
/// After a collection's first snapshot from the server, then every
/// [reconcileEvery], when its last snapshot had no pending writes, the
/// server's `count()` is compared with the collection's; when they differ,
/// the whole collection is read from the server and replaces it. Offline or
/// on any error the round is skipped.
final class FirestoreNutritionRepository implements NutritionRepository {
  /// Creates the repository of [scope]; nothing is read before [watch].
  /// `firestore` is called once, at the start.
  new({
    required this._firestore,
    required this.scope,
    required this._marks,
    this._reporter,
    this.reconcileEvery = const Duration(hours: 1),
  });

  final FirebaseFirestore Function() _firestore;
  final SyncMarks _marks;
  final ErrorReporter? _reporter;
  final NutritionFeed _feed = NutritionFeed();

  /// Whose data this is.
  final NutritionScope scope;

  /// How often the collections are reconciled with the server.
  final Duration reconcileEvery;

  final Map<String, StreamSubscription<Object?>> _listeners = {};
  final Map<String, bool> _pendingWrites = {};
  final Set<String> _reconciled = {};
  FirebaseFirestore? _instance;
  Timer? _timer;
  bool _started = false;
  bool _closed = false;

  @override
  Stream<NutritionState> watch() {
    _start();
    return _feed.watch();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    final listeners = _listeners.values.toList();
    _listeners.clear();
    for (final listener in listeners) {
      try {
        await listener.cancel();
      } on Object {
        // Never throws by contract.
      }
    }
    await _feed.close();
  }

  /// Reconciles every collection now (tests; the timer calls it too).
  Future<void> reconcileNow() async {
    for (final collection in nutritionCollections) {
      await _reconcile(collection);
    }
  }

  void _start() {
    if (_started || _closed) return;
    _started = true;
    try {
      _instance = _firestore();
    } on Object {
      // No Firebase app: the backend failed to start, which `bootstrap`
      // reported already. The state stays empty.
      return;
    }
    for (final collection in nutritionCollections) {
      unawaited(_startCollection(collection));
    }
    _timer = Timer.periodic(reconcileEvery, (_) => unawaited(reconcileNow()));
  }

  CollectionReference<Map<String, dynamic>> _collection(String collection) =>
      _instance!.collection('$householdsPath/${scope.householdId}/$collection');

  String _markKey(String collection) =>
      ledgerMarkKey(scope.householdId, sharedZone, collection);

  Future<void> _startCollection(String collection) async {
    final reference = _collection(collection);
    final saved = await _marks.read(_markKey(collection));
    if (_closed) return;
    var base = const <RawNutritionDoc>[];
    try {
      final cached = await reference.get(
        const GetOptions(source: Source.cache),
      );
      base = _rawDocs(cached.docs);
    } on Object {
      // Nothing cached (or no cache at all): start from the server.
    }
    if (_closed) return;
    final start = usableMark(saved, base.length);
    _feed
      ..apply(collection, NutritionSnapshot(base, fromCache: true, base: true))
      ..startFrom(collection, start);
    final mark = _feed.mark(collection);
    final query = mark > 0
        ? reference.where(
            LedgerFields.serverUpdatedAt,
            isGreaterThanOrEqualTo: timestampOfMicros(mark),
          )
        : reference;
    _listeners[collection] = query
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snapshot) => _onSnapshot(collection, snapshot),
          onError: (Object error) => _onListenError(collection, error),
        );
  }

  void _onSnapshot(
    String collection,
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    if (_closed) return;
    final fromCache = snapshot.metadata.isFromCache;
    final pending = snapshot.metadata.hasPendingWrites;
    _pendingWrites[collection] = pending;
    _feed.apply(
      collection,
      NutritionSnapshot(
        _rawDocs(snapshot.docs),
        fromCache: fromCache,
        hasPendingWrites: pending,
        removedIds: [
          for (final change in snapshot.docChanges)
            if (change.type == DocumentChangeType.removed) change.doc.id,
        ],
      ),
    );
    if (fromCache || pending) return;
    _saveMark(collection);
    if (_reconciled.add(collection)) unawaited(_reconcile(collection));
  }

  void _saveMark(String collection) => unawaited(
    _marks.write(
      _markKey(collection),
      SyncMark(_feed.mark(collection), _feed.count(collection)),
    ),
  );

  Future<void> _reconcile(String collection) async {
    if (_closed || _instance == null) return;
    if (!_feed.isServerSynced(collection)) return;
    if (_pendingWrites[collection] ?? true) return;
    try {
      final reference = _collection(collection);
      final counted = await reference.count().get();
      if (_closed) return;
      if (counted.count == _feed.count(collection)) return;
      final read = await reference.get(const GetOptions(source: Source.server));
      if (_closed) return;
      _feed.apply(
        collection,
        NutritionSnapshot(_rawDocs(read.docs), replaceAll: true),
      );
      _saveMark(collection);
    } on Object {
      // Offline or refused: skip this round.
    }
  }

  void _onListenError(String collection, Object error) {
    _listeners.remove(collection);
    final code = error is FirebaseException ? error.code : null;
    // The membership ended: the app clears the device next (AD-15).
    if (code == 'permission-denied') return;
    final sink = _reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              NutritionSyncError(collection, code ?? 'unexpected'),
              StackTrace.current,
              reason: nutritionSyncErrorReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the sync.
    }
  }

  static List<RawNutritionDoc> _rawDocs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) => [
    for (final doc in docs)
      RawNutritionDoc(
        doc.id,
        dataFromFirestore(doc.data()),
        serverMicros: switch (doc.data()[LedgerFields.serverUpdatedAt]) {
          final Timestamp stamp => microsOf(stamp),
          _ => null,
        },
        hasPendingWrites: doc.metadata.hasPendingWrites,
      ),
  ];
}
