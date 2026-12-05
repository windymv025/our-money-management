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
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../../support/ledger_fixtures.dart';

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

/// A Firestore that serves [documents] by path, missing ones as absent,
/// and stamps `users/{uid}/clock/now` with [now] when it is set.
final class _DocumentsFirestore extends Fake implements FirebaseFirestore {
  new(this.documents, this.now);

  final Map<String, Map<String, dynamic>> documents;
  final DateTime now;

  @override
  DocumentReference<Map<String, dynamic>> doc(String path) =>
      _StoredDoc(this, path);
}

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
final class _StoredDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  new(this.store, this.path);

  final _DocumentsFirestore store;
  @override
  final String path;

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    store.documents[path] = {'at': Timestamp.fromDate(store.now)};
  }

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => _StoredSnapshot(store.documents[path]);
}

// Firestore marks its snapshots sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
final class _StoredSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  new(this._data);

  final Map<String, dynamic>? _data;

  @override
  Map<String, dynamic>? data() => _data;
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

    test('a refused move (Story 6.5) is read from the document it moves out '
        'of: edited later there, an older edit; deleted there, '
        'deleted', () async {
      final t0 = DateTime.utc(2026, 12, 1, 8);
      final planner = LedgerWritePlanner(
        householdId: 'h1',
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: (id) => id == 'F'
            ? account(
                'F',
                type: AccountType.fund,
                visibility: const AccountVisibility.private('m1'),
              )
            : account(id),
        clock: () => t0,
        newWriteId: () => 'w1',
      );
      final shared = expense('t1', amount: vnd(5), account: owned('A'));
      final batch = switch (planner.plan([
        LedgerOperation(
          TransactionChange.move(
            before: shared,
            after: (shared as Expense).copyWith(account: owned('F')),
            overTombstone: false,
          ),
        ),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      final refused = OutboxEntry.fromPlanned(
        batch,
        householdId: 'h1',
        uid: 'u1',
        cacheEpoch: 0,
      ).reject(t0);
      const from = 'households/h1/transactions/t1';
      final documents = <String, Map<String, dynamic>>{
        'households/h1/members/u1': {'status': 'active', 'role': 'editor'},
        from: {
          LedgerFields.editedAt: Timestamp.fromDate(
            t0.add(const Duration(minutes: 1)),
          ),
          LedgerFields.deletedAt: null,
        },
      };
      final server = FirestoreOutboxServer(
        firestore: () =>
            _DocumentsFirestore(documents, t0.add(const Duration(minutes: 2))),
      );

      final older = await server.readRejectionFacts(refused);
      expect(older!.canWrite, isTrue);
      expect(older.isUpdate, isTrue);
      expect(classifyRejection(older), RejectReason.olderEdit);

      documents[from]![LedgerFields.deletedAt] = Timestamp.fromDate(t0);
      final deleted = await server.readRejectionFacts(refused);
      expect(classifyRejection(deleted!), RejectReason.deleted);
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
