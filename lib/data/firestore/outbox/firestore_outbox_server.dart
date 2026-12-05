import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/data/firestore/ledger_writer/firestore_ledger_writer.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/firestore/sync/firestore_values.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/sync_issues.dart';

/// [OutboxServer] on Firestore: marks are read from the server
/// (`Source.server`), a batch is sent again through the writer's own
/// commit ([commitPlannedWrites]), and receipts of a commit come from the
/// cache (`Source.cache`), which costs no server read. A batch sent again
/// that gets no answer within [resendTimeout] reads as [OutboxUnreachable]:
/// the SDK still holds the write, and the settle round ends instead of
/// holding the device lock. A mark read gets the same time.
///
/// The server time is measured by writing `users/{uid}/clock/now` with the
/// server timestamp and reading it back from the server (Story 3.12).
final class FirestoreOutboxServer implements OutboxServer {
  /// Creates the server; [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({
    FirebaseFirestore Function()? firestore,
    this.resendTimeout = const Duration(seconds: 30),
  }) : _firestore = firestore ?? (() => FirebaseFirestore.instance);

  final FirebaseFirestore Function() _firestore;

  /// How long a batch sent again may wait for the server.
  final Duration resendTimeout;

  @override
  Future<bool> waitForPendingWrites(Duration timeout) async {
    try {
      final firestore = _firestore();
      await firestore.waitForPendingWrites().timeout(timeout);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<OutboxCheck> readMarks(OutboxEntry entry) async {
    try {
      final firestore = _firestore();
      final receipts = <OutboxReceipt>[];
      for (final mark in entry.marks) {
        final snapshot = await firestore
            .doc(mark.path)
            .get(const GetOptions(source: Source.server))
            .timeout(resendTimeout);
        final data = snapshot.data();
        final ours = data?[LedgerFields.writeId] == entry.writeId;
        var found = switch (mark.op) {
          WriteOp.create => snapshot.exists,
          WriteOp.delete => data?[LedgerFields.deletedAt] != null,
          _ => ours,
        };
        final historyPath = mark.historyPath;
        if (!found && !_ownTrace.contains(mark.op) && historyPath != null) {
          final history = await firestore
              .doc(historyPath)
              .get(const GetOptions(source: Source.server))
              .timeout(resendTimeout);
          found = history.exists;
        }
        if (!found) return const OutboxMissing();
        receipts.add(_receipt(entry, mark, data));
      }
      return OutboxFound(receipts);
    } on FirebaseException catch (error) {
      return error.code == 'permission-denied'
          ? const OutboxDenied()
          : const OutboxUnreachable();
    } on Object {
      return const OutboxUnreachable();
    }
  }

  @override
  Future<OutboxCheck> resend(OutboxEntry entry) async {
    final FirebaseFirestore firestore;
    try {
      firestore = _firestore();
    } on Object {
      return const OutboxUnreachable();
    }
    final CommitOutcome outcome;
    try {
      outcome = await commitPlannedWrites(
        firestore,
        entry.writes,
      ).timeout(resendTimeout);
    } on TimeoutException {
      return const OutboxUnreachable();
    }
    return switch (outcome) {
      CommitOutcome.taken => OutboxFound(await committedReceipts(entry)),
      CommitOutcome.refused => const OutboxDenied(),
      CommitOutcome.failed => const OutboxUnreachable(),
    };
  }

  @override
  Future<List<OutboxReceipt>> committedReceipts(OutboxEntry entry) async {
    FirebaseFirestore? firestore;
    try {
      firestore = _firestore();
    } on Object {
      firestore = null;
    }
    return [
      for (final mark in entry.marks)
        await () async {
          if (firestore == null) {
            return OutboxReceipt(path: mark.path, editedAt: entry.editedAt);
          }
          try {
            final snapshot = await firestore
                .doc(mark.path)
                .get(const GetOptions(source: Source.cache));
            return _receipt(entry, mark, snapshot.data());
          } on Object {
            return OutboxReceipt(path: mark.path, editedAt: entry.editedAt);
          }
        }(),
    ];
  }

  @override
  Future<RejectionFacts?> readRejectionFacts(OutboxEntry entry) async {
    const server = GetOptions(source: Source.server);
    try {
      final firestore = _firestore();
      var canWrite = true;
      try {
        final member = await firestore
            .doc('$householdsPath/${entry.householdId}/members/${entry.uid}')
            .get(server)
            .timeout(resendTimeout);
        canWrite = memberCanWrite(member.data());
      } on FirebaseException catch (error) {
        if (error.code != _denied) rethrow;
        canWrite = false;
      }
      var minWriteSchema = 1;
      try {
        final config = await firestore
            .doc('config/app')
            .get(server)
            .timeout(resendTimeout);
        final value = config.data()?['min_write_schema'];
        if (value is int) minWriteSchema = value;
      } on FirebaseException catch (error) {
        if (error.code != _denied) rethrow;
      }
      final targets = <String, Map<String, Object?>?>{};
      for (final path in rejectionTargetPaths(entry)) {
        try {
          final snapshot = await firestore
              .doc(path)
              .get(server)
              .timeout(resendTimeout);
          final data = snapshot.data();
          targets[path] = data == null ? null : dataFromFirestore(data);
        } on FirebaseException catch (error) {
          if (error.code != _denied) rethrow;
          // Not readable any more: the membership ended.
          canWrite = false;
          targets[path] = null;
        }
      }
      var now = await serverNow(entry.uid);
      // Without the right to write, the time does not change the reason.
      if (now == null && !canWrite) now = DateTime.now().toUtc();
      if (now == null) return null;
      return rejectionFactsOf(
        entry,
        canWrite: canWrite,
        minWriteSchema: minWriteSchema,
        targets: targets,
        serverNow: now,
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<DateTime?> serverNow(String uid) async {
    try {
      final firestore = _firestore();
      final clock = firestore.doc('users/$uid/clock/now');
      await clock
          .set({'at': FieldValue.serverTimestamp()})
          .timeout(resendTimeout);
      final snapshot = await clock
          .get(const GetOptions(source: Source.server))
          .timeout(resendTimeout);
      final at = snapshot.data()?['at'];
      return at is Timestamp ? at.toDate().toUtc() : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> writeRejectedVersion(
    OutboxEntry entry,
    List<PlannedWrite> writes,
  ) async {
    try {
      final outcome = await commitPlannedWrites(
        _firestore(),
        writes,
      ).timeout(resendTimeout);
      return outcome == CommitOutcome.taken;
    } on Object {
      return false;
    }
  }

  static const String _denied = 'permission-denied';

  /// The operations whose trace is on the document alone: a create's
  /// document exists. A delete's document has `deleted_at`, or, restored
  /// since, the delete's history entry is there.
  static const Set<WriteOp> _ownTrace = {WriteOp.create};

  /// The receipt of [mark]: `server_updated_at` only while the document's
  /// last write is the batch's own.
  static OutboxReceipt _receipt(
    OutboxEntry entry,
    OutboxMark mark,
    Map<String, dynamic>? data,
  ) {
    final stamp = data?[LedgerFields.serverUpdatedAt];
    final ours = data?[LedgerFields.writeId] == entry.writeId;
    return OutboxReceipt(
      path: mark.path,
      editedAt: entry.editedAt,
      serverUpdatedAt: ours && stamp is Timestamp
          ? stamp.toDate().toUtc()
          : null,
    );
  }
}

/// Whether the Firestore instance of the default app keeps its cache on the
/// device: `false` on a shared computer ("Máy dùng chung"), where the cache
/// lives in memory and the outbox keeps nothing on the device either.
/// `true` when it cannot tell.
bool firestoreKeepsDataOnDevice() {
  try {
    return FirebaseFirestore.instance.settings.persistenceEnabled != false;
  } on Object {
    return true;
  }
}
