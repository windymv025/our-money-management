import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_outbox_server.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

import '../../contract/outbox_contract.dart';

const String _householdId = 'h1';

/// The outbox contract on a [MemoryLedgerServer] whose time is the real
/// time; offline is the server not being reachable, its queue the SDK's
/// pending writes, and losing the cache drops that queue.
final class _MemoryOutboxHarness implements OutboxHarness {
  new() {
    _open();
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  final MemoryCacheEpoch epoch = MemoryCacheEpoch();
  DateTime _now = DateTime.now().toUtc();

  static const LedgerScope _scope = LedgerScope(
    householdId: _householdId,
    uid: 'u1',
    membershipId: 'm1',
  );

  @override
  final MemoryOutboxStorage storage = MemoryOutboxStorage();

  @override
  late LedgerOutbox outbox;

  @override
  late LedgerStore store;

  @override
  late LedgerWriter writer;

  @override
  String get uid => _scope.uid;

  @override
  String get householdId => _householdId;

  void _open() {
    final opened = LedgerOutbox(
      storage: storage,
      epoch: epoch,
      server: MemoryOutboxServer(server),
      isOnline: () async => server.reachable,
      clock: () => _now,
    );
    outbox = opened;
    final backend = MemoryLedgerBackend(
      server,
      outbox: opened,
      clock: () => _now,
    );
    final openedStore = LedgerStore(backend.source(_scope));
    store = openedStore;
    writer = OptimisticLedgerWriter(
      backend.writer(_scope, (id) => openedStore.current.snapshot.account(id)),
      openedStore,
    );
  }

  @override
  Future<void> goOffline() async => server.reachable = false;

  @override
  Future<void> goOnline() async => server.reachable = true;

  @override
  Future<void> reopen() async {
    await outbox.close();
    await store.dispose();
    _open();
  }

  @override
  Future<void> loseCache() async {
    server.dropQueue();
    await epoch.bump();
  }

  @override
  Future<void> serverWrite(String path, Map<String, Object?> fields) async =>
      server.serverWrite('households/$_householdId/$path', fields);

  @override
  Future<Map<String, Object?>?> serverDoc(String path) async =>
      server.document('households/$_householdId/$path');

  @override
  Future<List<String>> serverIds(String collection) async {
    final prefix = 'households/$_householdId/$collection/';
    return [
      for (final path in server.paths)
        if (path.startsWith(prefix) &&
            !path.substring(prefix.length).contains('/'))
          path.substring(prefix.length),
    ];
  }

  @override
  void setClock(DateTime now) => _now = now;

  @override
  Future<void> setRole(String role) async =>
      server.patch('households/$_householdId/members/${_scope.uid}', {
        'uid': _scope.uid,
        'role': role,
        'status': 'active',
        'membership_id': _scope.membershipId,
      });

  @override
  Future<void> setMinWriteSchema(int value) async =>
      server.minWriteSchema = value;

  @override
  Future<void> dispose() async {
    server.reachable = true;
    await outbox.close();
    await store.dispose();
  }
}

void main() {
  outboxContract(() async => _MemoryOutboxHarness());
}
