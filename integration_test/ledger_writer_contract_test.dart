import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/data/firestore/ledger_writer/firestore_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart';

import '../test/contract/ledger_writer_contract.dart';
import 'support/firestore_rest.dart';

const String _emulatorHostDefine = String.fromEnvironment('EMULATOR_HOST');

/// Always the Emulator Suite (project `demo-ourmoney`), never `dev` or
/// `prod`, as in app_test.dart.
const BackendTarget _emulator = BackendTarget.emulator(
  emulatorHost: _emulatorHostDefine != ''
      ? _emulatorHostDefine
      : (kIsWeb ? webEmulatorHost : androidEmulatorHost),
);

/// The `LedgerWriter` contract on the Firestore Emulator with the real
/// rules: a fresh household per case, its owner signed in on the Auth
/// Emulator, seeded and read back through REST with the rules skipped.
final class _EmulatorHarness implements LedgerWriterHarness {
  new _(this._rest, this.uid, this._householdId)
    : membershipId = newId(),
      otherMembershipId = newId();

  static Future<_EmulatorHarness> create(FirestoreRest rest, String uid) async {
    final harness = _EmulatorHarness._(rest, uid, newId());
    await harness._seed();
    return harness;
  }

  final FirestoreRest _rest;
  final String _householdId;
  final Map<String, Account> _accounts = {};
  DateTime _now = DateTime.now().toUtc();

  @override
  final String uid;

  @override
  final String membershipId;

  @override
  final String otherMembershipId;

  @override
  late final LedgerWriter writer = FirestoreLedgerWriter(
    firestore: FirebaseFirestore.instance,
    householdId: _householdId,
    uid: uid,
    membershipId: membershipId,
    accountLookup: (id) => _accounts[id],
    clock: () => _now,
  );

  String get _household => 'households/$_householdId';

  /// What `createHousehold` would write, plus another active membership.
  Future<void> _seed() async {
    final now = DateTime.now().toUtc();
    await _rest.set(_household, {
      'id': _householdId,
      'name': 'Ledger contract',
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
    // The other member takes transfers into their private funds (Story
    // 6.3): the rules read it on a transfer to their alias.
    final otherUid = 'other-$otherMembershipId';
    await _rest.set('$_household/members/$otherUid', {
      'uid': otherUid,
      'role': 'editor',
      'status': 'active',
      'membership_id': otherMembershipId,
      'write_locked': false,
      'is_child': false,
      'display_name': null,
      'accepts_private_transfers': true,
      'joined_at': now,
      'server_updated_at': now,
    });
  }

  @override
  void registerAccount(Account account) => _accounts[account.id] = account;

  @override
  Future<Map<String, Object?>?> serverDoc(String path) =>
      _rest.get('$_household/$path');

  @override
  Future<void> patchServerDoc(String path, Map<String, Object?> fields) =>
      _rest.merge('$_household/$path', fields);

  @override
  void setClock(DateTime now) => _now = now;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final rest = FirestoreRest(_emulator.emulatorHost!);
  late String uid;

  setUpAll(() async {
    await const FirebaseBackendInitializer().initialize(_emulator);
    final credential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(
          email: 'ledger-${newId()}@example.com',
          password: 'ledger-contract-1',
        );
    uid = credential.user!.uid;
    // The rules read config/app; keep any other field an earlier run set.
    await rest.merge('config/app', {'min_write_schema': 1});
  });

  ledgerWriterContract(
    () => _EmulatorHarness.create(rest, uid),
    define: (description, body) => testWidgets(description, (tester) => body()),
  );
}
