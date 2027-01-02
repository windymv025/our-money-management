import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_backend.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_source.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';

import '../../../support/fake_error_reporter.dart';

/// A Firestore with no cache, whose every listener fails with [code].
final class _FailingFirestore extends Fake implements FirebaseFirestore {
  new(this.code);

  final String code;
  final List<String> paths = [];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    paths.add(path);
    return _FailingCollection(code);
  }

  @override
  DocumentReference<Map<String, dynamic>> doc(String path) {
    paths.add(path);
    return _FailingDocument(code);
  }
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
/// The private zone document (Story 6.1), whose listener fails with [code].
final class _FailingDocument extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  new(this.code);

  final String code;

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => Stream.error(FirebaseException(plugin: 'cloud_firestore', code: code));
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
final class _FailingCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  new(this.code);

  final String code;

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([GetOptions? options]) =>
      Future.error(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => Stream.error(FirebaseException(plugin: 'cloud_firestore', code: code));
}

/// A Firestore whose cache holds no document of any collection, and whose
/// listeners never deliver.
base class _EmptyCacheFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _EmptyCollection();

  @override
  DocumentReference<Map<String, dynamic>> doc(String path) => _SilentDocument();
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
/// A document whose listener never delivers.
final class _SilentDocument extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => const Stream.empty();
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
base class _EmptyCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => _EmptySnapshot();

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) => this;

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => const Stream.empty();
}

final class _EmptySnapshot extends Fake
    implements QuerySnapshot<Map<String, dynamic>> {
  @override
  List<QueryDocumentSnapshot<Map<String, dynamic>>> get docs => const [];
}

/// Starts a source with [marks] on a cache with no document, and returns
/// the cache epoch once every channel started.
Future<int> _epochAfterStart(MemorySyncMarks marks) async {
  final epoch = MemoryCacheEpoch();
  final firestore = _EmptyCacheFirestore();
  final source = FirestoreLedgerSource(
    firestore: () => firestore,
    scope: _scope,
    marks: marks,
    epoch: epoch,
    reconcileEvery: const Duration(days: 1),
  );
  addTearDown(source.close);
  final subscription = source.watch().listen((_) {});
  addTearDown(subscription.cancel);
  await pumpEventQueue();
  return epoch.value;
}

/// A Firestore whose collections hold nothing and count their live
/// listeners in [listening], by path.
final class _CountingFirestore extends _EmptyCacheFirestore {
  final Map<String, int> listening = {};

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _CountingCollection(path, listening);
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
final class _CountingCollection extends _EmptyCollection {
  new(this._path, this._listening);

  final String _path;
  final Map<String, int> _listening;

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) {
    void count(int by) => _listening[_path] = (_listening[_path] ?? 0) + by;
    late final StreamController<QuerySnapshot<Map<String, dynamic>>> snapshots;
    snapshots = StreamController(
      onListen: () => count(1),
      onCancel: () => count(-1),
    );
    return snapshots.stream;
  }
}

/// A Firestore whose shared history delivers what [deliver] says to its
/// newest listener and keeps in [from] where each one starts (`null`: at the
/// beginning). Every other collection is silent.
final class _WideFirestore extends _EmptyCacheFirestore {
  final List<Object?> from = [];
  late StreamController<QuerySnapshot<Map<String, dynamic>>> _listener;

  static Timestamp stampOf(int n) => Timestamp(1790000000 + n, 5000);

  void deliver(int count, {bool fromCache = false}) => _listener.add(
    _RowsSnapshot([
      for (var i = 0; i < count; i++) _Row('row-$i', stampOf(i)),
    ], _Metadata(fromCache: fromCache, pending: false)),
  );

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      path == 'households/household-1/history'
      ? _WideCollection(this)
      : _EmptyCollection();
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
final class _WideCollection extends _EmptyCollection {
  new(this._firestore, [this._from]);

  final _WideFirestore _firestore;
  final Object? _from;

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) => _WideCollection(_firestore, isGreaterThanOrEqualTo);

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) {
    _firestore.from.add(_from);
    return (_firestore._listener = StreamController()).stream;
  }
}

final class _RowsSnapshot extends Fake
    implements QuerySnapshot<Map<String, dynamic>> {
  new(this.docs, this.metadata);

  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;

  @override
  final SnapshotMetadata metadata;
}

// Firestore marks its snapshots sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
/// An unreadable document: only its ID and server time matter here.
final class _Row extends Fake
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  new(this.id, this._stamp);

  @override
  final String id;

  final Timestamp _stamp;

  @override
  Map<String, dynamic> data() => {'server_updated_at': _stamp};
}

const LedgerScope _scope = LedgerScope(
  householdId: 'household-1',
  uid: 'uid-1',
  membershipId: 'membership-1',
);

/// Starts a source on a Firestore whose listeners fail with [code], and
/// returns what it reported once every listener failed.
Future<RecordingErrorReporter> _listenFailing(String code) async {
  final reporter = RecordingErrorReporter();
  final firestore = _FailingFirestore(code);
  final source = FirestoreLedgerSource(
    firestore: () => firestore,
    scope: _scope,
    marks: MemorySyncMarks(),
    reporter: reporter,
    reconcileEvery: const Duration(days: 1),
  );
  addTearDown(source.close);
  final subscription = source.watch().listen((_) {});
  addTearDown(subscription.cancel);
  await pumpEventQueue();
  // One collection per channel, and the zone document, each listened to.
  expect(firestore.paths.toSet(), hasLength(LedgerChannel.values.length));
  expect(
    firestore.paths,
    contains('households/household-1/private/membership-1'),
  );
  return reporter;
}

/// A Firestore whose collections hold nothing and never deliver, and whose
/// zone document delivers what the test adds to [zone] (Story 6.1).
final class _ZoneFirestore extends Fake implements FirebaseFirestore {
  final StreamController<DocumentSnapshot<Map<String, dynamic>>> zone =
      StreamController<DocumentSnapshot<Map<String, dynamic>>>();
  final List<String> docPaths = [];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _EmptyCollection();

  @override
  DocumentReference<Map<String, dynamic>> doc(String path) {
    docPaths.add(path);
    return _ZoneDocument(zone.stream);
  }
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
/// A document whose listener delivers [_snapshots].
final class _ZoneDocument extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  new(this._snapshots);

  final Stream<DocumentSnapshot<Map<String, dynamic>>> _snapshots;

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => _snapshots;
}

// Firestore marks its snapshots sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
/// One snapshot of the zone document: [_data], or none when missing.
final class _ZoneSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  new(this._data, {bool fromCache = false, bool pending = false})
    : metadata = _Metadata(fromCache: fromCache, pending: pending);

  final Map<String, dynamic>? _data;

  @override
  String get id => 'membership-1';

  @override
  Map<String, dynamic>? data() => _data;

  @override
  final SnapshotMetadata metadata;
}

final class _Metadata extends Fake implements SnapshotMetadata {
  new({required bool fromCache, required bool pending})
    : isFromCache = fromCache,
      hasPendingWrites = pending;

  @override
  final bool isFromCache;

  @override
  final bool hasPendingWrites;
}

/// The zone document as the server stores it, naming [fundId]; pending
/// (no `server_updated_at` yet) when [serverAt] is `null`.
Map<String, dynamic> _zoneData(String? fundId, {Timestamp? serverAt}) {
  final at = Timestamp.fromDate(DateTime.utc(2026, 12));
  return {
    'id': 'membership-1',
    'default_receiving_fund_id': fundId,
    'created_by': 'uid-1',
    'created_at': at,
    'deleted_at': null,
    'write_op': 'create',
    'write_id': 'w-zone',
    'edited_at': at,
    'updated_by': 'uid-1',
    'schema_version': 1,
    'server_updated_at': serverAt,
  };
}

void main() {
  test('the zone document (Story 6.1): a pending version from the cache, '
      'then the server version, then a missing document forgets it', () async {
    final firestore = _ZoneFirestore();
    final source = FirestoreLedgerSource(
      firestore: () => firestore,
      scope: _scope,
      marks: MemorySyncMarks(),
      reconcileEvery: const Duration(days: 1),
    );
    addTearDown(source.close);
    late LedgerSourceState state;
    final subscription = source.watch().listen((value) => state = value);
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    expect(firestore.docPaths, ['households/household-1/private/membership-1']);

    firestore.zone.add(
      _ZoneSnapshot(_zoneData('F1'), fromCache: true, pending: true),
    );
    await pumpEventQueue();
    expect(state.privateZone?.defaultReceivingFundId, 'F1');
    expect(state.loadedChannels, contains(LedgerChannel.privateZone));
    expect(
      state.serverSyncedChannels,
      isNot(contains(LedgerChannel.privateZone)),
    );

    firestore.zone.add(
      _ZoneSnapshot(
        _zoneData('F2', serverAt: Timestamp.fromMicrosecondsSinceEpoch(500)),
      ),
    );
    await pumpEventQueue();
    expect(state.privateZone?.membershipId, 'membership-1');
    expect(state.privateZone?.defaultReceivingFundId, 'F2');
    expect(
      state.privateZoneStamp,
      EntryStamp('w-zone', DateTime.utc(2026, 12)),
    );
    expect(state.serverSyncedChannels, contains(LedgerChannel.privateZone));

    // Gone on the server (a Command deleted the zone).
    firestore.zone.add(_ZoneSnapshot(null));
    await pumpEventQueue();
    expect(state.privateZone, isNull);
    expect(state.privateZoneStamp, isNull);
  });

  test('a missing zone document still loads and syncs the channel', () async {
    final firestore = _ZoneFirestore();
    final source = FirestoreLedgerSource(
      firestore: () => firestore,
      scope: _scope,
      marks: MemorySyncMarks(),
      reconcileEvery: const Duration(days: 1),
    );
    addTearDown(source.close);
    late LedgerSourceState state;
    final subscription = source.watch().listen((value) => state = value);
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    firestore.zone.add(_ZoneSnapshot(null, fromCache: true));
    await pumpEventQueue();
    expect(state.loadedChannels, contains(LedgerChannel.privateZone));
    firestore.zone.add(_ZoneSnapshot(null));
    await pumpEventQueue();
    expect(state.serverSyncedChannels, contains(LedgerChannel.privateZone));
    expect(state.privateZone, isNull);
  });

  group('pause and resume', () {
    const shared = 'households/household-1/transactions';
    const accounts = 'households/household-1/accounts';

    (FirestoreLedgerSource, Map<String, int>) start() {
      final firestore = _CountingFirestore();
      final source = FirestoreLedgerSource(
        firestore: () => firestore,
        scope: _scope,
        marks: MemorySyncMarks(),
        reconcileEvery: const Duration(days: 1),
      );
      addTearDown(source.close);
      final subscription = source.watch().listen((_) {});
      addTearDown(subscription.cancel);
      return (source, firestore.listening);
    }

    test('stops the row listeners only, then listens once again', () async {
      final (source, listening) = start();
      await pumpEventQueue();
      expect(listening[shared], 1);

      source
        ..pause()
        ..pause();
      await pumpEventQueue();
      expect(listening[shared], 0);
      expect(listening[accounts], 1);

      source
        ..resume()
        ..resume();
      await pumpEventQueue();
      expect(listening[shared], 1);
      expect(listening[accounts], 1);
    });

    test('paused while it starts, it listens at the resume', () async {
      final (source, listening) = start();
      source.pause();
      await pumpEventQueue();
      expect(listening[shared], isNull);
      expect(listening[accounts], 1);

      source.resume();
      await pumpEventQueue();
      expect(listening[shared], 1);
    });

    test('closed during a pause, it does not listen again', () async {
      final (source, listening) = start();
      await pumpEventQueue();
      source.pause();
      await source.close();
      source.resume();
      await pumpEventQueue();
      expect(listening[shared], 0);
    });
  });

  test('a listener over many documents starts again from just before the '
      'mark once in sync, and only once for the same mark', () async {
    final firestore = _WideFirestore();
    final source = FirestoreLedgerSource(
      firestore: () => firestore,
      scope: _scope,
      marks: MemorySyncMarks(),
      reconcileEvery: const Duration(days: 1),
    );
    addTearDown(source.close);
    final subscription = source.watch().listen((_) {});
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    expect(firestore.from, [null]);

    // Still from the cache: nothing starts again.
    firestore.deliver(300, fromCache: true);
    await pumpEventQueue();
    expect(firestore.from, [null]);

    firestore.deliver(300);
    await pumpEventQueue();
    final mark = _WideFirestore.stampOf(299);
    final from = Timestamp(mark.seconds - 10, mark.nanoseconds);
    expect(firestore.from, [null, from]);

    // As wide, with nothing newer: the same listener stays.
    firestore.deliver(300);
    await pumpEventQueue();
    expect(firestore.from, [null, from]);
  });

  test('a listener refused with permission-denied is not reported', () async {
    final reporter = await _listenFailing('permission-denied');
    expect(reporter.recorded, isEmpty);
  });

  test('a listener stopped by another error is reported once, with the '
      'collection and the code only', () async {
    final reporter = await _listenFailing('unavailable');

    // One report per channel: each listener stops once.
    expect(reporter.recorded, hasLength(LedgerChannel.values.length));
    for (final report in reporter.recorded) {
      expect(report.reason, ledgerSyncErrorReason);
      expect(report.fatal, isFalse);
      expect(report.error, isA<LedgerSyncError>());
      final error = report.error as LedgerSyncError;
      expect(error.code, 'unavailable');
      // No household, membership or document ID.
      expect('$error', isNot(contains('household-1')));
      expect('$error', isNot(contains('membership-1')));
    }
    expect(
      reporter.recorded.map((r) => (r.error as LedgerSyncError).collection),
      unorderedEquals([
        'accounts',
        'transactions',
        'accounts',
        'transactions',
        'transfer_sides',
        'account_groups',
        'account_groups',
        'categories',
        'history',
        'history',
        'templates',
        'templates',
        'recurring_rules',
        'recurring_rules',
        'installment_plans',
        'budgets',
        'day_notes',
        'events',
        'event_guests',
        'attachments',
        'attachments',
        'private',
      ]),
    );
  });

  group('cache epoch (AD-20)', () {
    test('a channel whose cache holds fewer documents than its saved mark '
        'moves the epoch on: the cache was lost', () async {
      final marks = MemorySyncMarks();
      await marks.write(
        ledgerMarkKey('household-1', sharedZone, 'transactions'),
        const SyncMark(500, 3),
      );
      expect(await _epochAfterStart(marks), 1);
    });

    test('no saved mark, or a mark of 0, or as many documents: the epoch '
        'stays', () async {
      expect(await _epochAfterStart(MemorySyncMarks()), 0);
      final zero = MemorySyncMarks();
      await zero.write(
        ledgerMarkKey('household-1', sharedZone, 'accounts'),
        const SyncMark(0, 3),
      );
      expect(await _epochAfterStart(zero), 0);
      final empty = MemorySyncMarks();
      await empty.write(
        ledgerMarkKey('household-1', sharedZone, 'accounts'),
        const SyncMark(500, 0),
      );
      expect(await _epochAfterStart(empty), 0);
    });

    test('a source of FirestoreLedgerBackend moves the epoch of the backend '
        'on when it finds the cache lost', () async {
      final marks = MemorySyncMarks();
      await marks.write(
        ledgerMarkKey('household-1', sharedZone, 'transactions'),
        const SyncMark(500, 3),
      );
      final epoch = MemoryCacheEpoch();
      final backend = FirestoreLedgerBackend(
        marks: marks,
        epoch: epoch,
        firestore: _EmptyCacheFirestore(),
        reconcileEvery: const Duration(days: 1),
      );
      final source = backend.source(_scope);
      addTearDown(source.close);
      final subscription = source.watch().listen((_) {});
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      expect(epoch.value, 1);
    });
  });
}
