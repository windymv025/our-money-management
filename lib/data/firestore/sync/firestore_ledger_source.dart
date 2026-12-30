import 'dart:async';
import 'dart:math' show max;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/sync/firestore_values.dart';
import 'package:our_money/data/firestore/sync/ledger_feed.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/services/error_reporter.dart';

/// Fixed `reason` of every [LedgerSyncError] report.
const String ledgerSyncErrorReason = 'ledger sync failed';

/// Reported when a ledger listener stops on an error other than
/// `permission-denied` (which only means the membership ended). Holds only
/// the [collection] name and the error [code] (AD-15).
@immutable
final class LedgerSyncError implements Exception {
  /// Creates the report.
  const new(this.collection, this.code);

  /// `accounts`, `transactions` or `transfer_sides`.
  final String collection;

  /// The `FirebaseException.code`, or `unexpected`.
  final String code;

  @override
  String toString() => 'LedgerSyncError($collection, $code)';
}

/// [LedgerSource] on Firestore (AD-21), one delta listener per
/// [LedgerChannel]:
///
/// 1. the base: the whole collection from the cache (`Source.cache`), which
///    costs no server read;
/// 2. the saved mark ([SyncMarks]), unless the cache holds fewer documents
///    than when it was saved ([usableMark]): then the cache lost data, and
///    with it the SDK's pending writes, so the cache [epoch] moves on
///    (AD-20);
/// 3. a listener with metadata changes on `server_updated_at >= mark` (the
///    whole collection at mark 0), no `limit`. After each snapshot neither
///    from the cache nor with pending writes, the mark and the channel's
///    document count are saved.
///
/// Reconciling: after a channel's first snapshot from the server, then every
/// [reconcileEvery], when the channel's last snapshot had no pending
/// writes, the server's `count()` is compared with the channel's; when they
/// differ the whole collection is read from the server and replaces the
/// channel. Offline or on any error the round is skipped, silently.
///
/// The private zone document ([LedgerChannel.privateZone], Story 6.1) is
/// one document: its listener reads it whole each time
/// (`doc(...).snapshots`), with no mark and no reconciling. A missing
/// document is a snapshot with no document.
final class FirestoreLedgerSource implements PausableLedgerSource {
  /// Creates the source of [scope]; nothing is read before [watch].
  /// `firestore` is called once, at the start.
  new({
    required this._firestore,
    required this.scope,
    required this._marks,
    this._reporter,
    this.epoch,
    this.reconcileEvery = const Duration(hours: 1),
  }) : _feed = LedgerFeed(scope, reporter: _reporter);

  final FirebaseFirestore Function() _firestore;
  final SyncMarks _marks;
  final ErrorReporter? _reporter;
  final LedgerFeed _feed;

  /// Whose ledger this is.
  final LedgerScope scope;

  /// Moved on when a channel finds the cache lost.
  final CacheEpoch? epoch;

  /// How often the channels are reconciled with the server.
  final Duration reconcileEvery;

  final Map<LedgerChannel, StreamSubscription<Object?>> _listeners = {};
  final Map<LedgerChannel, bool> _pendingWrites = {};
  final Set<LedgerChannel> _reconciled = {};

  /// The channels whose cached documents were read: they listen, or will at
  /// [resume].
  final Set<LedgerChannel> _ready = {};
  bool _paused = false;

  /// Where the listener of each channel starts, in microseconds.
  final Map<LedgerChannel, int> _listensFrom = {};

  /// A listener over more documents than this starts again from the mark once
  /// it is in sync: the SDK hands every document of a listener again at each
  /// change, so a wide one (after a first load or an import) makes every
  /// save slow.
  static const int _wideListener = 200;

  /// How far before the mark a listener started again reads, so a write
  /// stamped just before the mark but stored just after it is not missed.
  static const Duration _overlap = Duration(seconds: 10);
  FirebaseFirestore? _instance;
  Timer? _timer;
  bool _started = false;
  bool _closed = false;

  @override
  Stream<LedgerSourceState> watch() {
    _start();
    return _feed.watch();
  }

  /// The channels [pause] stops: the ones an import or its undo writes by the
  /// thousand. The others stay live, so new accounts and categories, or the
  /// end of the membership, are seen at once.
  static const Set<LedgerChannel> _pausable = {
    LedgerChannel.sharedTransactions,
    LedgerChannel.privateTransactions,
    LedgerChannel.privateTransferSides,
    LedgerChannel.sharedHistory,
    LedgerChannel.privateHistory,
    LedgerChannel.sharedEventGuests,
  };

  bool _isPaused(LedgerChannel channel) =>
      _paused && _pausable.contains(channel);

  @override
  void pause() {
    if (_paused || _closed) return;
    _paused = true;
    // Cancelled, not paused: a paused subscription would keep every snapshot
    // of the run in memory and convert them all afterwards.
    for (final channel in _pausable) {
      final listener = _listeners.remove(channel);
      if (listener != null) unawaited(_cancel(listener));
    }
  }

  @override
  void resume() {
    if (!_paused || _closed) return;
    _paused = false;
    // From the mark, so everything written meanwhile comes, by this device
    // or another.
    for (final channel in _pausable.where(_ready.contains)) {
      _listen(channel, from: _beforeMark(channel));
    }
  }

  static Future<void> _cancel(StreamSubscription<Object?> listener) async {
    try {
      await listener.cancel();
    } on Object {
      // Never throws by contract.
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    final listeners = _listeners.values.toList();
    _listeners.clear();
    for (final listener in listeners) {
      await _cancel(listener);
    }
    await _feed.close();
  }

  /// Reconciles every channel now (tests; the timer calls it too).
  Future<void> reconcileNow() async {
    for (final channel in LedgerChannel.values) {
      await _reconcile(channel);
    }
  }

  void _start() {
    if (_started || _closed) return;
    _started = true;
    try {
      _instance = _firestore();
    } on Object {
      // No Firebase app: the backend failed to start, which `bootstrap`
      // reported already. The ledger stays empty.
      return;
    }
    for (final channel in LedgerChannel.values) {
      unawaited(_startChannel(channel));
    }
    _timer = Timer.periodic(reconcileEvery, (_) => unawaited(reconcileNow()));
  }

  CollectionReference<Map<String, dynamic>> _collection(
    LedgerChannel channel,
  ) => _instance!.collection(channelPath(scope, channel));

  String _markKey(LedgerChannel channel) => ledgerMarkKey(
    scope.householdId,
    channel.isPrivate ? scope.membershipId : sharedZone,
    channelCollection(channel),
  );

  Future<void> _startChannel(LedgerChannel channel) async {
    if (channel == LedgerChannel.privateZone) {
      _startZoneDocument();
      return;
    }
    final collection = _collection(channel);
    final saved = await _marks.read(_markKey(channel));
    if (_closed) return;
    var base = const <RawLedgerDoc>[];
    try {
      final cached = await collection.get(
        const GetOptions(source: Source.cache),
      );
      base = _rawDocs(cached.docs);
    } on Object {
      // Nothing cached (or no cache at all): start from the server.
    }
    if (_closed) return;
    final start = usableMark(saved, base.length);
    if (start == 0 && (saved?.micros ?? 0) > 0) {
      // The cache lost documents: the SDK's pending writes went with them.
      try {
        await epoch?.bump();
      } on Object {
        // Never throws by contract.
      }
      if (_closed) return;
    }
    _feed
      ..apply(channel, ChannelSnapshot(base, fromCache: true, base: true))
      ..startFrom(channel, start);
    _ready.add(channel);
    if (!_isPaused(channel)) _listen(channel, from: _feed.mark(channel));
  }

  int _beforeMark(LedgerChannel channel) =>
      max(0, _feed.mark(channel) - _overlap.inMicroseconds);

  /// Listens to [channel] from the server time [from], to everything when 0.
  void _listen(LedgerChannel channel, {required int from}) {
    _listensFrom[channel] = from;
    final collection = _collection(channel);
    final query = from > 0
        ? collection.where(
            LedgerFields.serverUpdatedAt,
            isGreaterThanOrEqualTo: timestampOfMicros(from),
          )
        : collection;
    _listeners[channel] = query
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snapshot) => _onSnapshot(channel, snapshot),
          onError: (Object error) => _onListenError(channel, error),
        );
  }

  void _startZoneDocument() {
    const channel = LedgerChannel.privateZone;
    _listeners[channel] = _instance!
        .doc(channelPath(scope, channel))
        .snapshots(includeMetadataChanges: true)
        .listen((snapshot) {
          if (_closed) return;
          final data = snapshot.data();
          final pending = snapshot.metadata.hasPendingWrites;
          _pendingWrites[channel] = pending;
          _feed.apply(
            channel,
            ChannelSnapshot(
              [if (data != null) _rawDoc(snapshot.id, data)],
              fromCache: snapshot.metadata.isFromCache,
              hasPendingWrites: pending,
              // Each snapshot is the whole channel: a missing document
              // forgets the one read before.
              replaceAll: true,
            ),
          );
        }, onError: (Object error) => _onListenError(channel, error));
  }

  void _onSnapshot(
    LedgerChannel channel,
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    if (_closed) return;
    final fromCache = snapshot.metadata.isFromCache;
    final pending = snapshot.metadata.hasPendingWrites;
    _pendingWrites[channel] = pending;
    _feed.apply(
      channel,
      ChannelSnapshot(
        _rawDocs(snapshot.docs),
        fromCache: fromCache,
        hasPendingWrites: pending,
      ),
    );
    if (fromCache || pending) return;
    _saveMark(channel);
    if (_reconciled.add(channel)) unawaited(_reconcile(channel));
    if (snapshot.docs.length > _wideListener) _narrow(channel);
  }

  /// Starts the listener of [channel] again from just before its mark, when
  /// that is later than where it starts now.
  void _narrow(LedgerChannel channel) {
    final from = _beforeMark(channel);
    if (from <= (_listensFrom[channel] ?? 0)) return;
    final listener = _listeners.remove(channel);
    if (listener == null) return;
    unawaited(_cancel(listener));
    _listen(channel, from: from);
  }

  void _saveMark(LedgerChannel channel) => unawaited(
    _marks.write(
      _markKey(channel),
      SyncMark(_feed.mark(channel), _feed.count(channel)),
    ),
  );

  Future<void> _reconcile(LedgerChannel channel) async {
    if (_closed || _instance == null) return;
    // One document, read whole by its listener.
    if (channel == LedgerChannel.privateZone) return;
    // The feed misses what is written during a pause, on purpose.
    if (_isPaused(channel)) return;
    if (!_feed.isServerSynced(channel)) return;
    if (_pendingWrites[channel] ?? true) return;
    try {
      final collection = _collection(channel);
      final counted = await collection.count().get();
      if (_closed || _isPaused(channel)) return;
      if (counted.count == _feed.count(channel)) return;
      final read = await collection.get(
        const GetOptions(source: Source.server),
      );
      if (_closed || _isPaused(channel)) return;
      _feed.apply(
        channel,
        ChannelSnapshot(_rawDocs(read.docs), replaceAll: true),
      );
      _saveMark(channel);
    } on Object {
      // Offline or refused: skip this round.
    }
  }

  void _onListenError(LedgerChannel channel, Object error) {
    _listeners.remove(channel);
    _ready.remove(channel);
    final code = error is FirebaseException ? error.code : null;
    // The membership ended: the app clears the device next (AD-15).
    if (code == 'permission-denied') return;
    _reportSync(channelCollection(channel), code);
  }

  void _reportSync(String collection, String? code) {
    final sink = _reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              LedgerSyncError(collection, code ?? 'unexpected'),
              StackTrace.current,
              reason: ledgerSyncErrorReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the sync.
    }
  }

  static List<RawLedgerDoc> _rawDocs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) => [for (final doc in docs) _rawDoc(doc.id, doc.data())];

  static RawLedgerDoc _rawDoc(String id, Map<String, dynamic> data) {
    final stamp = data[LedgerFields.serverUpdatedAt];
    return RawLedgerDoc(
      id,
      dataFromFirestore(data),
      serverMicros: stamp is Timestamp ? microsOf(stamp) : null,
    );
  }
}
