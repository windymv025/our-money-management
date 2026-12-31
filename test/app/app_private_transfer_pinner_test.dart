import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/transactions/account_ref.dart';

import '../support/auth_harness.dart';
import '../support/fake_auth_service.dart';
import '../support/fake_household_repository.dart';
import '../support/ledger_fixtures.dart';
import '../support/ledger_seed.dart';

// Story 6.3: the root widget keeps the pinner of incoming private transfers
// alive, so a transfer another member makes into the user's private funds
// gets pinned to their default receiving fund on the user's device.
void main() {
  testWidgets("the app pins a transfer into the user's private funds to "
      'their default receiving fund', (tester) async {
    final server = MemoryLedgerServer();
    seedAccount(server, account('acc-bank', name: 'Techcombank'));
    seedPrivateAccount(
      server,
      account(
        'acc-fund',
        name: 'Tài khoản riêng',
        type: AccountType.fund,
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    seedPrivateZone(server, 'acc-fund');
    seedTransaction(
      server,
      transfer(
        'tx-in',
        amount: vnd(200000),
        from: owned('acc-bank'),
        to: const AccountRef.privateFundOf(testMembershipId),
        createdBy: 'uid-lan',
      ),
    );

    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      ledger: MemoryLedgerBackend(server),
    );
    // The pinner runs a moment after the ledger changes.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    final side = server.document(
      '${ledgerZonePath(testHouseholdId, testMembershipId)}/'
      '$transferSidesCollection/tx-in',
    );
    expect(side, isNotNull);
    expect(side![LedgerFields.createdBy], testUser.uid);
    expect(side['fund_id'], 'acc-fund');
  });
}
