import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

import '../../contract/ledger_store_contract.dart';

const String _householdId = 'h1';

/// The contract on a [MemoryLedgerServer] whose time is the real time, like
/// the Emulator's; offline is the server not being reachable.
final class _MemoryStoreHarness implements LedgerStoreHarness {
  new({required bool startOffline}) {
    server.reachable = !startOffline;
    backend = MemoryLedgerBackend(server, clock: () => _now);
    store = LedgerStore(backend.source(scope));
    writer = OptimisticLedgerWriter(
      backend.writer(scope, (id) => store.current.snapshot.account(id)),
      store,
    );
  }

  static const LedgerScope scope = LedgerScope(
    householdId: _householdId,
    uid: 'u1',
    membershipId: 'm1',
  );

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final MemoryLedgerBackend backend;
  final List<LedgerStore> _others = [];
  DateTime _now = DateTime.now().toUtc();

  @override
  Future<LedgerStore> openSecondStore() async {
    final other = LedgerStore(backend.source(scope));
    _others.add(other);
    return other;
  }

  @override
  late final LedgerStore store;

  @override
  late final LedgerWriter writer;

  @override
  String get uid => 'u1';

  @override
  String get membershipId => 'm1';

  @override
  String get otherMembershipId => 'm2';

  @override
  Future<void> goOffline() async => server.reachable = false;

  @override
  Future<void> goOnline() async => server.reachable = true;

  @override
  Future<void> serverWrite(String path, Map<String, Object?> fields) async =>
      server.serverWrite('households/$_householdId/$path', fields);

  @override
  Future<Map<String, Object?>?> serverDoc(String path) async =>
      server.document('households/$_householdId/$path');

  @override
  Future<LedgerState> waitFor(
    bool Function(LedgerState state) predicate, {
    Duration timeout = const Duration(seconds: 10),
  }) => waitForLedger(store, predicate, timeout: timeout);

  @override
  void setClock(DateTime now) => _now = now;

  @override
  Future<void> dispose() async {
    server.reachable = true;
    await store.dispose();
    for (final other in _others) {
      await other.dispose();
    }
  }
}

void main() {
  ledgerStoreContract(
    ({startOffline = false}) async =>
        _MemoryStoreHarness(startOffline: startOffline),
  );
}
