import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/data/firestore/ledger_writer/firestore_ledger_writer.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_source.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart';

import '../test/contract/ledger_store_contract.dart';
import '../test/support/ledger_fixtures.dart';
import 'support/firestore_rest.dart';

const String _emulatorHostDefine = String.fromEnvironment('EMULATOR_HOST');

/// Always the Emulator Suite (project `demo-ourmoney`), never `dev` or
/// `prod`, as in app_test.dart.
const BackendTarget _emulator = BackendTarget.emulator(
  emulatorHost: _emulatorHostDefine != ''
      ? _emulatorHostDefine
      : (kIsWeb ? webEmulatorHost : androidEmulatorHost),
);

/// The `LedgerStore` contract on the Firestore Emulator with the real
/// rules: a fresh household per case, its owner signed in on the Auth
/// Emulator, seeded and written by "another device" through REST with the
/// rules skipped. Offline is `disableNetwork()`.
final class _EmulatorStoreHarness implements LedgerStoreHarness {
  new _(this._rest, this.uid, this.householdId, this.marks)
    : membershipId = newId(),
      otherMembershipId = newId();

  static Future<_EmulatorStoreHarness> create(
    FirestoreRest rest,
    String uid, {
    bool startOffline = false,
    SyncMarks? marks,
  }) async {
    final harness = _EmulatorStoreHarness._(
      rest,
      uid,
      newId(),
      marks ?? MemorySyncMarks(),
    );
    await harness._seed();
    if (startOffline) await FirebaseFirestore.instance.disableNetwork();
    harness.open();
    return harness;
  }

  final FirestoreRest _rest;
  DateTime _now = DateTime.now().toUtc();

  /// The household of this case.
  final String householdId;

  /// Where the sources of this case keep their marks.
  final SyncMarks marks;

  @override
  final String uid;

  @override
  final String membershipId;

  @override
  final String otherMembershipId;

  @override
  late LedgerStore store;

  final List<LedgerStore> _others = [];

  @override
  Future<LedgerStore> openSecondStore() async {
    final other = LedgerStore(
      FirestoreLedgerSource(
        firestore: () => FirebaseFirestore.instance,
        scope: scope,
        marks: MemorySyncMarks(),
      ),
    );
    _others.add(other);
    return other;
  }

  @override
  late LedgerWriter writer;

  /// The source of [store].
  late FirestoreLedgerSource source;

  LedgerScope get scope => LedgerScope(
    householdId: householdId,
    uid: uid,
    membershipId: membershipId,
  );

  String get _household => 'households/$householdId';

  /// Starts a new store (and its writer) on the same household and marks,
  /// as the app does when it opens again.
  void open() {
    source = FirestoreLedgerSource(
      firestore: () => FirebaseFirestore.instance,
      scope: scope,
      marks: marks,
    );
    final opened = LedgerStore(source);
    store = opened;
    writer = OptimisticLedgerWriter(
      FirestoreLedgerWriter(
        firestore: FirebaseFirestore.instance,
        householdId: householdId,
        uid: uid,
        membershipId: membershipId,
        accountLookup: (id) => opened.current.snapshot.account(id),
        clock: () => _now,
      ),
      opened,
    );
  }

  /// What `createHousehold` would write, plus another active membership.
  Future<void> _seed() async {
    final now = DateTime.now().toUtc();
    await _rest.set(_household, {
      'id': householdId,
      'name': 'Ledger store contract',
      'owner_uid': uid,
      'deleted_at': null,
      'server_updated_at': now,
    });
    await _rest.set('$_household/members/$uid', {
      'uid': uid,
      'role': 'owner',
      'status': 'active',
      'membership_id': membershipId,
      'write_locked': false,
      'is_child': false,
      'display_name': null,
      'joined_at': now,
      'server_updated_at': now,
    });
    for (final (id, owner) in [
      (membershipId, uid),
      (otherMembershipId, 'other-$otherMembershipId'),
    ]) {
      await _rest.set('$_household/memberships/$id', {
        'id': id,
        'uid': owner,
        'status': 'active',
        'server_updated_at': now,
      });
    }
  }

  @override
  Future<void> goOffline() => FirebaseFirestore.instance.disableNetwork();

  @override
  Future<void> goOnline() => FirebaseFirestore.instance.enableNetwork();

  @override
  Future<void> serverWrite(String path, Map<String, Object?> fields) =>
      _rest.mergeWithServerTime('$_household/$path', fields);

  @override
  Future<Map<String, Object?>?> serverDoc(String path) =>
      _rest.get('$_household/$path');

  @override
  Future<LedgerState> waitFor(
    bool Function(LedgerState state) predicate, {
    Duration timeout = const Duration(seconds: 10),
  }) => waitForLedger(store, predicate, timeout: timeout);

  @override
  void setClock(DateTime now) => _now = now;

  @override
  Future<void> dispose() async {
    await store.dispose();
    for (final other in _others) {
      await other.dispose();
    }
    await FirebaseFirestore.instance.enableNetwork();
  }
}

/// Polls [check] every 100 ms until it is true, for at most [timeout].
Future<void> _eventually(
  Future<bool> Function() check, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final end = DateTime.now().add(timeout);
  while (!await check()) {
    if (DateTime.now().isAfter(end)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 100));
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
          email: 'ledger-store-${newId()}@example.com',
          password: 'ledger-contract-1',
        );
    uid = credential.user!.uid;
    // The rules read config/app; keep any other field an earlier run set.
    await rest.merge('config/app', {'min_write_schema': 1});
  });

  ledgerStoreContract(
    ({startOffline = false}) =>
        _EmulatorStoreHarness.create(rest, uid, startOffline: startOffline),
    define: (description, body) => testWidgets(description, (tester) => body()),
  );

  group('Firestore only', () {
    /// Writes an expense through the store's writer and waits until the
    /// server took it and the mark of the shared transactions counts it.
    Future<String> writeSynced(_EmulatorStoreHarness h) async {
      final accountBatch = switch (await h.writer.write([
        LedgerOperation(AccountChange.create(account('A'))),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      expect(await accountBatch.confirmed, const Ok<void, Failure>(null));
      final id = newId();
      final batch = switch (await h.writer.write([
        LedgerOperation(
          TransactionChange.create(
            expense(id, amount: vnd(50000), createdBy: h.uid),
          ),
        ),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      expect(await batch.confirmed, const Ok<void, Failure>(null));
      final key = ledgerMarkKey(h.householdId, sharedZone, 'transactions');
      await _eventually(() async {
        final mark = await h.marks.read(key);
        return mark != null && mark.micros > 0 && mark.count == 1;
      });
      return id;
    }

    testWidgets('opens again offline from the cache with the saved mark', (
      tester,
    ) async {
      final h = await _EmulatorStoreHarness.create(rest, uid);
      addTearDown(h.dispose);
      final id = await writeSynced(h);
      await h.store.dispose();

      await h.goOffline();
      h.open();
      final state = await h.waitFor(
        (state) =>
            state.loaded &&
            state.snapshot.transaction(id) != null &&
            state.snapshot.account('A') != null,
      );
      expect(state.snapshot.transactions.map((t) => t.id), [id]);
      // The mark was used: it is still there, unchanged by the cache.
      final mark = await h.marks.read(
        ledgerMarkKey(h.householdId, sharedZone, 'transactions'),
      );
      expect(mark?.count, 1);
    });

    testWidgets('opened again online from a saved mark, the delta listener '
        'still brings writes from another device', (tester) async {
      final h = await _EmulatorStoreHarness.create(rest, uid);
      addTearDown(h.dispose);
      await writeSynced(h);
      await h.store.dispose();

      h.open();
      expect(
        await h.store
            .serverSynced(LedgerChannel.values.toSet())
            .timeout(const Duration(seconds: 10)),
        isTrue,
      );
      final id = newId();
      final other = TransactionDto.fromTransaction(
        expense(id, amount: vnd(392000), createdBy: 'other-device'),
        accountId: 'A',
        toAccountId: null,
        stamp: WriteStamp(
          writeOp: WriteOp.create,
          writeId: newId(),
          editedAt: DateTime.now().toUtc(),
          updatedBy: 'other-device',
        ),
      ).toMap()..remove(LedgerFields.serverUpdatedAt);
      await h.serverWrite('transactions/$id', other);

      // No reconcileNow: only the listener on `server_updated_at >= mark`.
      final state = await h.waitFor(
        (state) => state.snapshot.transaction(id) != null,
        timeout: const Duration(seconds: 5),
      );
      expect(state.snapshot.transaction(id)!.amount, vnd(392000));
    });

    testWidgets('reconciling pulls in a document older than the mark', (
      tester,
    ) async {
      final h = await _EmulatorStoreHarness.create(rest, uid);
      addTearDown(h.dispose);
      await writeSynced(h);
      await h.store.dispose();
      // Offline, so no listener of the old store still running in the SDK
      // can bring the next document into the cache.
      await h.goOffline();

      // A document stamped long before the mark, which no listener saw:
      // the delta listener (>= mark) never asks for it.
      final hiddenId = newId();
      final hidden = TransactionDto.fromTransaction(
        expense(hiddenId, amount: vnd(7000), createdBy: 'other-device'),
        accountId: 'A',
        toAccountId: null,
        stamp: WriteStamp(
          writeOp: WriteOp.create,
          writeId: newId(),
          editedAt: DateTime.utc(2020),
          updatedBy: 'other-device',
        ),
      ).toMap()..[LedgerFields.serverUpdatedAt] = DateTime.utc(2020);
      await rest.set('households/${h.householdId}/transactions/$hiddenId', {
        for (final entry in hidden.entries)
          if (entry.value is! ServerTime) entry.key: entry.value,
      });

      h.open();
      final cached = await h.waitFor((state) => state.loaded);
      expect(cached.snapshot.transaction(hiddenId), isNull);

      // After the first snapshot from the server, the count differs and
      // the whole collection is read again.
      await h.goOnline();
      final state = await h.waitFor(
        (state) => state.snapshot.transaction(hiddenId) != null,
        timeout: const Duration(seconds: 15),
      );
      expect(state.snapshot.transaction(hiddenId)!.amount, vnd(7000));
      final key = ledgerMarkKey(h.householdId, sharedZone, 'transactions');
      await _eventually(() async => (await h.marks.read(key))?.count == 2);
    });

    testWidgets('held during a run of writes, the store still shows them, and '
        'at the end brings what another device wrote', (tester) async {
      final h = await _EmulatorStoreHarness.create(rest, uid);
      addTearDown(h.dispose);
      await writeSynced(h);

      final release = h.store.holdSource();
      final mine = [for (var i = 0; i < 12; i++) newId()];
      final batches = switch (await h.writer.write([
        for (final id in mine)
          LedgerOperation(
            TransactionChange.create(
              expense(id, amount: vnd(1000), createdBy: h.uid),
            ),
          ),
      ])) {
        Ok(:final value) => value,
        Err(:final error) => fail('$error'),
      };
      final theirs = newId();
      await h.serverWrite(
        'transactions/$theirs',
        TransactionDto.fromTransaction(
          expense(theirs, amount: vnd(7000), createdBy: 'other-device'),
          accountId: 'A',
          toAccountId: null,
          stamp: WriteStamp(
            writeOp: WriteOp.create,
            writeId: newId(),
            editedAt: DateTime.now().toUtc(),
            updatedBy: 'other-device',
          ),
        ).toMap()..remove(LedgerFields.serverUpdatedAt),
      );
      for (final batch in batches) {
        expect(await batch.confirmed, const Ok<void, Failure>(null));
      }
      final held = h.store.current.snapshot;
      expect(mine.every((id) => held.transaction(id) != null), isTrue);
      expect(held.transaction(theirs), isNull);

      release();
      final state = await h.waitFor(
        (state) => state.snapshot.transaction(theirs) != null,
      );
      expect(state.snapshot.transactions, hasLength(14));
      final key = ledgerMarkKey(h.householdId, sharedZone, 'transactions');
      await _eventually(() async => (await h.marks.read(key))?.count == 14);
    });

    testWidgets('reconciling offline skips the round; online it runs', (
      tester,
    ) async {
      final h = await _EmulatorStoreHarness.create(rest, uid);
      addTearDown(h.dispose);
      await writeSynced(h);
      // Opened again with the saved mark, so the listener asks only for
      // documents at or after it.
      await h.store.dispose();
      h.open();
      expect(
        await h.store
            .serverSynced(LedgerChannel.values.toSet())
            .timeout(const Duration(seconds: 15)),
        isTrue,
      );

      await h.goOffline();
      final hiddenId = newId();
      final hidden = TransactionDto.fromTransaction(
        expense(hiddenId, amount: vnd(9000), createdBy: 'other-device'),
        accountId: 'A',
        toAccountId: null,
        stamp: WriteStamp(
          writeOp: WriteOp.create,
          writeId: newId(),
          editedAt: DateTime.utc(2020),
          updatedBy: 'other-device',
        ),
      ).toMap()..[LedgerFields.serverUpdatedAt] = DateTime.utc(2020);
      await rest.set('households/${h.householdId}/transactions/$hiddenId', {
        for (final entry in hidden.entries)
          if (entry.value is! ServerTime) entry.key: entry.value,
      });

      // Offline: the round is skipped, without an error.
      await h.source.reconcileNow().timeout(const Duration(seconds: 30));
      expect(h.store.current.snapshot.transaction(hiddenId), isNull);

      // Online again: the delta listener never asks for a document stamped
      // before the mark, the next round pulls it in.
      await h.goOnline();
      await _eventually(() async {
        await h.source.reconcileNow();
        return h.store.current.snapshot.transaction(hiddenId) != null;
      }, timeout: const Duration(seconds: 20));
    });
  });
}
