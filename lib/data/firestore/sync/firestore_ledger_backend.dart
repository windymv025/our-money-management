import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/data/firestore/ledger_writer/firestore_ledger_writer.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_source.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/services/error_reporter.dart';

/// [LedgerBackend] on Firestore: [FirestoreLedgerSource] and
/// [FirestoreLedgerWriter], with the marks in [marks] (the same store the
/// local data repository clears with the cache, AD-21). Writers keep their
/// batches in [outbox] (AD-20); sources move [epoch] on when they find the
/// cache lost.
final class FirestoreLedgerBackend implements LedgerBackend {
  /// Creates the backend. [firestore] defaults to the instance of the
  /// default Firebase app, read only when a source starts or a writer is
  /// made; `clock` to the device clock.
  new({
    required this.marks,
    this.reporter,
    this.outbox,
    this.epoch,
    FirebaseFirestore? firestore,
    this._clock,
    this.reconcileEvery = const Duration(hours: 1),
  }) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;
  final DateTime Function()? _clock;

  /// Where the sync marks are kept.
  final SyncMarks marks;

  /// Receives the sync's error reports.
  final ErrorReporter? reporter;

  /// Where writers keep their batches until the server answers.
  final LedgerOutbox? outbox;

  /// Moved on by a source that finds the cache lost.
  final CacheEpoch? epoch;

  /// How often each source reconciles its channels with the server.
  final Duration reconcileEvery;

  FirebaseFirestore _firestore() =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  @override
  LedgerSource source(LedgerScope scope) => FirestoreLedgerSource(
    firestore: _firestore,
    scope: scope,
    marks: marks,
    reporter: reporter,
    epoch: epoch,
    reconcileEvery: reconcileEvery,
  );

  @override
  LedgerWriter writer(LedgerScope scope, AccountLookup accounts) =>
      FirestoreLedgerWriter(
        firestore: _firestore(),
        householdId: scope.householdId,
        uid: scope.uid,
        membershipId: scope.membershipId,
        accountLookup: accounts,
        outbox: outbox,
        clock: _clock,
      );
}
