import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_backend.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_source.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart' show LedgerChannel;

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
final class _EmptyCacheFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _EmptyCollection();
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
final class _EmptyCollection extends Fake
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
  // One collection per channel, each listened to.
  expect(firestore.paths, hasLength(LedgerChannel.values.length));
  return reporter;
}

void main() {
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
        'categories',
        'history',
        'history',
        'templates',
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
