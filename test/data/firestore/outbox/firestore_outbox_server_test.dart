import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/outbox/firestore_outbox_server.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_outbox_server.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/sync_issues.dart';

/// A Firestore whose every document read fails with [code], and whose
/// batches never get an answer from the server.
final class _FakeFirestore extends Fake implements FirebaseFirestore {
  new(this.code);

  final String code;

  @override
  DocumentReference<Map<String, dynamic>> doc(String path) => _FakeDoc(code);

  @override
  WriteBatch batch() => _SilentBatch();
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
final class _FakeDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  new(this.code);

  final String code;

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([GetOptions? options]) =>
      Future.error(FirebaseException(plugin: 'cloud_firestore', code: code));
}

/// A batch the server never answers, as on a network that silently drops.
final class _SilentBatch extends Fake implements WriteBatch {
  @override
  void set<T>(DocumentReference<T> document, T data, [SetOptions? options]) {}

  @override
  Future<void> commit() => Completer<void>().future;
}

OutboxEntry _entry(WriteOp op) => OutboxEntry(
  writeId: 'w1',
  householdId: 'h1',
  uid: 'u1',
  editedAt: DateTime.utc(2026, 12, 1, 8),
  cacheEpoch: 0,
  status: OutboxStatus.pending,
  writes: const [
    PlannedWrite(
      path: 'households/h1/transactions/t1',
      data: {LedgerFields.writeId: 'w1'},
      merge: true,
    ),
  ],
  marks: [
    OutboxMark(
      op: op,
      path: 'households/h1/transactions/t1',
      historyPath: op == WriteOp.create ? null : 'households/h1/history/x1',
    ),
  ],
  changeCount: 1,
);

void main() {
  group('FirestoreOutboxServer.readMarks', () {
    test('a read refused with permission-denied: denied', () async {
      final server = FirestoreOutboxServer(
        firestore: () => _FakeFirestore('permission-denied'),
      );
      expect(
        await server.readMarks(_entry(WriteOp.update)),
        isA<OutboxDenied>(),
      );
    });

    test('a read that fails another way: unreachable', () async {
      final server = FirestoreOutboxServer(
        firestore: () => _FakeFirestore('unavailable'),
      );
      expect(
        await server.readMarks(_entry(WriteOp.update)),
        isA<OutboxUnreachable>(),
      );
    });

    test('no Firebase app: unreachable', () async {
      final server = FirestoreOutboxServer(
        firestore: () => throw StateError('no app'),
      );
      expect(
        await server.readMarks(_entry(WriteOp.create)),
        isA<OutboxUnreachable>(),
      );
    });
  });

  group('FirestoreOutboxServer.readRejectionFacts (Story 3.12)', () {
    test('the member document cannot be read: lost permission', () async {
      final server = FirestoreOutboxServer(
        firestore: () => _FakeFirestore('permission-denied'),
      );
      final facts = await server.readRejectionFacts(_entry(WriteOp.update));
      expect(facts, isNotNull);
      expect(facts!.canWrite, isFalse);
      expect(classifyRejection(facts), RejectReason.lostPermission);
    });

    test('a read that fails another way: no facts', () async {
      final server = FirestoreOutboxServer(
        firestore: () => _FakeFirestore('unavailable'),
      );
      expect(await server.readRejectionFacts(_entry(WriteOp.update)), isNull);
    });
  });

  test('FirestoreOutboxServer.resend: no answer within the timeout reads as '
      'unreachable', () async {
    final server = FirestoreOutboxServer(
      firestore: () => _FakeFirestore('unavailable'),
      resendTimeout: const Duration(milliseconds: 20),
    );
    expect(
      await server.resend(_entry(WriteOp.update)),
      isA<OutboxUnreachable>(),
    );
  });

  test('without a Firebase app the outbox keeps data on the device', () {
    expect(firestoreKeepsDataOnDevice(), isTrue);
  });

  group('MemoryOutboxServer', () {
    test('resend while the server stays out of reach: unreachable after the '
        'timeout, the batch still queued', () async {
      final memory = MemoryLedgerServer()..reachable = false;
      final server = MemoryOutboxServer(
        memory,
        resendTimeout: const Duration(milliseconds: 20),
      );
      expect(
        await server.resend(_entry(WriteOp.update)),
        isA<OutboxUnreachable>(),
      );
      expect(memory.hasQueued, isTrue);
    });

    test('a delete: found by deleted_at, or by its history entry once '
        'restored; missing with neither', () async {
      final memory = MemoryLedgerServer();
      final server = MemoryOutboxServer(memory);
      final entry = _entry(WriteOp.delete);

      memory.patch('households/h1/transactions/t1', {'id': 't1'});
      expect(await server.readMarks(entry), isA<OutboxMissing>());

      memory.patch('households/h1/history/x1', {'id': 'x1'});
      expect(await server.readMarks(entry), isA<OutboxFound>());

      final deleted = MemoryLedgerServer()
        ..patch('households/h1/transactions/t1', {
          'id': 't1',
          LedgerFields.deletedAt: DateTime.utc(2026, 12, 2),
        });
      expect(
        await MemoryOutboxServer(deleted).readMarks(entry),
        isA<OutboxFound>(),
      );
    });
  });
}
