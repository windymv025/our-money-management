import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/outbox/firestore_outbox_server.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_backend.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart';

import '../test/contract/outbox_contract.dart';
import 'support/firestore_rest.dart';

const String _emulatorHostDefine = String.fromEnvironment('EMULATOR_HOST');

/// Always the Emulator Suite (project `demo-ourmoney`), never `dev` or
/// `prod`, as in app_test.dart.
const BackendTarget _emulator = BackendTarget.emulator(
  emulatorHost: _emulatorHostDefine != ''
      ? _emulatorHostDefine
      : (kIsWeb ? webEmulatorHost : androidEmulatorHost),
);

/// The outbox contract on the Firestore Emulator with the real rules: a
/// fresh household per case, its owner signed in on the Auth Emulator,
/// seeded and written by "another device" through REST with the rules
/// skipped. Offline is `disableNetwork()`; closing the app closes the
/// outbox and the store while the SDK keeps its pending writes; losing the
/// cache is `terminate()` + `clearPersistence()` and a new cache epoch.
final class _EmulatorOutboxHarness implements OutboxHarness {
  new _(this._rest, this.uid) : householdId = newId(), _membershipId = newId();

  static Future<_EmulatorOutboxHarness> create(
    FirestoreRest rest,
    String uid,
  ) async {
    final harness = _EmulatorOutboxHarness._(rest, uid);
    await harness._seed();
    harness._open();
    return harness;
  }

  final FirestoreRest _rest;
  final String _membershipId;
  final MemoryCacheEpoch _epoch = MemoryCacheEpoch();
  final MemorySyncMarks _marks = MemorySyncMarks();
  DateTime _now = DateTime.now().toUtc();
  bool _online = true;

  @override
  final String uid;

  @override
  final String householdId;

  @override
  final MemoryOutboxStorage storage = MemoryOutboxStorage();

  @override
  late LedgerOutbox outbox;

  @override
  late LedgerStore store;

  @override
  late LedgerWriter writer;

  String get _household => 'households/$householdId';

  void _open() {
    final opened = LedgerOutbox(
      storage: storage,
      epoch: _epoch,
      server: FirestoreOutboxServer(),
      isOnline: () async => _online,
      clock: () => _now,
    );
    outbox = opened;
    final backend = FirestoreLedgerBackend(
      marks: _marks,
      outbox: opened,
      epoch: _epoch,
      clock: () => _now,
    );
    final scope = LedgerScope(
      householdId: householdId,
      uid: uid,
      membershipId: _membershipId,
    );
    final openedStore = LedgerStore(backend.source(scope));
    store = openedStore;
    writer = OptimisticLedgerWriter(
      backend.writer(scope, (id) => openedStore.current.snapshot.account(id)),
      openedStore,
    );
  }

  /// What `createHousehold` would write.
  Future<void> _seed() async {
    final now = DateTime.now().toUtc();
    await _rest.set(_household, {
      'id': householdId,
      'name': 'Outbox contract',
      'owner_uid': uid,
      'deleted_at': null,
      'server_updated_at': now,
    });
    await _rest.set('$_household/members/$uid', {
      'uid': uid,
      'role': 'owner',
      'status': 'active',
      'membership_id': _membershipId,
      'write_locked': false,
      'is_child': false,
      'display_name': null,
      'joined_at': now,
      'server_updated_at': now,
    });
    await _rest.set('$_household/memberships/$_membershipId', {
      'id': _membershipId,
      'uid': uid,
      'status': 'active',
      'server_updated_at': now,
    });
  }

  @override
  Future<void> goOffline() async {
    _online = false;
    await FirebaseFirestore.instance.disableNetwork();
  }

  @override
  Future<void> goOnline() async {
    await FirebaseFirestore.instance.enableNetwork();
    _online = true;
  }

  @override
  Future<void> reopen() async {
    await outbox.close();
    await store.dispose();
    _open();
  }

  @override
  Future<void> loseCache() async {
    final firestore = FirebaseFirestore.instance;
    await firestore.terminate();
    await firestore.clearPersistence();
    await _epoch.bump();
    // The next instance starts online; keep it offline as this one was.
    await FirebaseFirestore.instance.disableNetwork();
  }

  @override
  Future<void> serverWrite(String path, Map<String, Object?> fields) =>
      _rest.mergeWithServerTime('$_household/$path', fields);

  @override
  Future<Map<String, Object?>?> serverDoc(String path) =>
      _rest.get('$_household/$path');

  @override
  Future<List<String>> serverIds(String collection) =>
      _rest.listIds('$_household/$collection');

  @override
  void setClock(DateTime now) => _now = now;

  @override
  Future<void> setRole(String role) =>
      _rest.merge('$_household/members/$uid', {'role': role});

  @override
  Future<void> setMinWriteSchema(int value) =>
      _rest.merge('config/app', {'min_write_schema': value});

  @override
  Future<void> dispose() async {
    await outbox.close();
    await store.dispose();
    await FirebaseFirestore.instance.enableNetwork();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final rest = FirestoreRest(_emulator.emulatorHost!);
  late String uid;

  setUpAll(() async {
    await const FirebaseBackendInitializer().initialize(_emulator);
    final credential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(
          email: 'outbox-${newId()}@example.com',
          password: 'outbox-contract-1',
        );
    uid = credential.user!.uid;
    // The rules read config/app; keep any other field an earlier run set.
    await rest.merge('config/app', {'min_write_schema': 1});
  });

  outboxContract(
    () => _EmulatorOutboxHarness.create(rest, uid),
    define: (description, body) => testWidgets(description, (tester) => body()),
  );
}
