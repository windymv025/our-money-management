import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_source.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';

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
  expect(firestore.paths, hasLength(5));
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
    expect(reporter.recorded, hasLength(5));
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
      ]),
    );
  });
}
