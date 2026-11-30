import 'dart:async';

import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// [OutboxServer] on a [MemoryLedgerServer], for tests (AD-14): its queue
/// plays the SDK's pending writes; while it is not reachable, marks cannot
/// be read ([OutboxUnreachable]) and a batch sent again waits in the queue,
/// as a Firestore commit does offline, for at most [resendTimeout]
/// ([OutboxUnreachable] then).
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
      if (segments.length == 6 && segments[2] == privateCollection) {
        return segments[3];
      }
    }
    return null;
  }
}
