import 'dart:async';

import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/sync_issues.dart';

/// [OutboxServer] on a [MemoryLedgerServer], for tests (AD-14): its queue
/// plays the SDK's pending writes; while it is not reachable, marks cannot
/// be read ([OutboxUnreachable]) and a batch sent again waits in the queue,
/// as a Firestore commit does offline, for at most [resendTimeout]
/// ([OutboxUnreachable] then).
///
/// The server time is the server's [MemoryLedgerServer.clock]. A writer
/// without a member document at `households/{hid}/members/{uid}` may
/// write, as on the memory server.
final class MemoryOutboxServer implements OutboxServer {
  /// Creates the server side of [server].
  new(this.server, {this.resendTimeout = const Duration(seconds: 30)});

  /// The server the batches go to.
  final MemoryLedgerServer server;

  /// How long a batch sent again may wait for the server.
  final Duration resendTimeout;

  @override
  Future<bool> waitForPendingWrites(Duration timeout) async {
    try {
      await server.whenQueueEmpty().timeout(timeout);
      return true;
    } on TimeoutException {
      return false;
    }
  }

  @override
  Future<OutboxCheck> readMarks(OutboxEntry entry) async {
    if (!server.reachable) return const OutboxUnreachable();
    final receipts = <OutboxReceipt>[];
    for (final mark in entry.marks) {
      final document = server.document(mark.path);
      final ours = document?[LedgerFields.writeId] == entry.writeId;
      final historyPath = mark.historyPath;
      bool hasHistory() =>
          historyPath != null && server.document(historyPath) != null;
      final found = switch (mark.op) {
        WriteOp.create => document != null,
        WriteOp.delete =>
          document?[LedgerFields.deletedAt] != null || hasHistory(),
        _ => ours || hasHistory(),
      };
      if (!found) return const OutboxMissing();
      receipts.add(_receipt(entry, mark));
    }
    return OutboxFound(receipts);
  }

  @override
  Future<OutboxCheck> resend(OutboxEntry entry) async {
    final CommitOutcome outcome;
    try {
      outcome = await sendToMemoryServer(
        server,
        entry.writes,
        uid: entry.uid,
        membershipId: _membershipOf(entry) ?? '',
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
  Future<List<OutboxReceipt>> committedReceipts(OutboxEntry entry) async => [
    for (final mark in entry.marks) _receipt(entry, mark),
  ];

  @override
  Future<RejectionFacts?> readRejectionFacts(OutboxEntry entry) async {
    if (!server.reachable) return null;
    final member = server.document(
      '$householdsPath/${entry.householdId}/members/${entry.uid}',
    );
    return rejectionFactsOf(
      entry,
      canWrite: member == null || memberCanWrite(member),
      minWriteSchema: server.minWriteSchema,
      targets: {
        for (final path in rejectionTargetPaths(entry))
          path: server.document(path),
      },
      serverNow: server.clock(),
    );
  }

  @override
  Future<DateTime?> serverNow(String uid) async =>
      server.reachable ? server.clock().toUtc() : null;

  @override
  Future<bool> writeRejectedVersion(
    OutboxEntry entry,
    List<PlannedWrite> writes,
  ) async {
    if (!server.reachable) return false;
    final outcome = await sendToMemoryServer(
      server,
      writes,
      uid: entry.uid,
      membershipId: _membershipOf(entry) ?? '',
    );
    return outcome == CommitOutcome.taken;
  }

  OutboxReceipt _receipt(OutboxEntry entry, OutboxMark mark) {
    final document = server.document(mark.path);
    final stamp = document?[LedgerFields.serverUpdatedAt];
    final ours = document?[LedgerFields.writeId] == entry.writeId;
    return OutboxReceipt(
      path: mark.path,
      editedAt: entry.editedAt,
      serverUpdatedAt: ours && stamp is DateTime ? stamp : null,
    );
  }

  /// The membership of the private zone [entry] writes to, if any: the
  /// memory server lets a caller write only their own zone.
  static String? _membershipOf(OutboxEntry entry) {
    for (final write in entry.writes) {
      final segments = write.path.split('/');
      // A zone collection document, or the zone document itself.
      if ((segments.length == 6 || segments.length == 4) &&
          segments[2] == privateCollection) {
        return segments[3];
      }
    }
    return null;
  }
}
