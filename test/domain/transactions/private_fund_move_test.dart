import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';

import '../../support/book_harness.dart';
import '../../support/fake_error_reporter.dart';
import '../../support/fake_members_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/private_fund_household.dart';

// Story 6.5 on two devices of one memory server: Lan moves an expense she
// recorded on the shared "Techcombank" into her private fund and back;
// Minh's device loses it and gets it back, with no read error.

int _bank(LedgerSnapshot snapshot) =>
    accountBalance(snapshot.account(bookBankId)!, snapshot).minor;

void main() {
  test("a shared expense Lan moves into her private fund leaves Minh's "
      'book and balances; moved back, it shows again', () async {
    final server = MemoryLedgerServer();
    seedAccount(
      server,
      account(
        bookBankId,
        name: 'Techcombank',
        initialBalance: vnd(bankOpening),
      ),
    );
    seedCategory(server, category(bookFoodId, name: 'Ăn uống'));
    seedPrivateAccount(
      server,
      account(
        secretFundId,
        name: secretFundName,
        type: AccountType.fund,
        visibility: const AccountVisibility.private(lanMembershipId),
      ),
      membershipId: lanMembershipId,
    );
    var now = localAt(bookToday, 7);
    DateTime tick() => now = now.add(const Duration(milliseconds: 1));
    final reporter = RecordingErrorReporter();
    final minh = MemberDevice(server, minhScope, tick, reporter: reporter);
    final lan = MemberDevice(server, lanScope, tick, reporter: reporter);
    addTearDown(minh.dispose);
    addTearDown(lan.dispose);
    await minh.until((snapshot) => snapshot.account(bookBankId) != null);
    await lan.until((snapshot) => snapshot.account(secretFundId) != null);

    TransactionDraft draft(String accountId, {String note = 'Chợ'}) =>
        TransactionDraft(
          kind: TransactionKind.expense,
          amount: vnd(sharedExpense),
          categoryId: bookFoodId,
          accountId: accountId,
          occurredOn: bookToday,
          occurredAt: localAt(bookToday, 9),
          note: note,
        );

    /// The history entries of [id] stored under [zone] on the server.
    List<Map<String, Object?>> entriesIn(String zone, String id) => [
      for (final path in server.paths)
        if (path.startsWith('$zone/history/') &&
            server.document(path)!['transaction_id'] == id)
          server.document(path)!,
    ];
    final shared = 'households/${minhScope.householdId}';
    final lanZone = '$shared/private/${lanScope.membershipId}';

    final recorded = await lan.useCases.record(
      snapshot: lan.snapshot,
      draft: draft(bookBankId),
    );
    final id = (recorded as Ok<Transaction, Failure>).value.id;
    await lan.until((snapshot) => snapshot.transaction(id) != null);
    // One edit in the shared book before the move: its entry is there.
    final edited = await lan.useCases.update(
      snapshot: lan.snapshot,
      before: lan.snapshot.transaction(id)!,
      draft: draft(bookBankId, note: sharedExpenseNote),
    );
    expect(edited.isOk, isTrue, reason: '$edited');
    await minh.until(
      (snapshot) =>
          snapshot.transaction(id)?.note == sharedExpenseNote &&
          snapshot.historyOf(id).isNotEmpty,
    );
    expect(_bank(minh.snapshot), bankOpening - sharedExpense);
    final sharedEntry = minh.snapshot.historyOf(id).single;
    expect(entriesIn(shared, id), hasLength(1));

    await lan.until(
      (snapshot) => snapshot.transaction(id)?.note == sharedExpenseNote,
    );
    final moved = await lan.useCases.update(
      snapshot: lan.snapshot,
      before: lan.snapshot.transaction(id)!,
      draft: draft(secretFundId, note: sharedExpenseNote),
    );
    expect(moved.isOk, isTrue, reason: '$moved');
    await minh.until((snapshot) => snapshot.transaction(id) == null);
    expect(_bank(minh.snapshot), bankOpening);
    // The history from before the move stays in the shared book (AD-22);
    // the move writes none there, and its entry is in Lan's zone.
    expect(minh.snapshot.historyOf(id), [sharedEntry]);
    expect(entriesIn(shared, id), hasLength(1));
    final moveEntry = entriesIn(lanZone, id).single;
    expect(moveEntry['write_op'], 'create');
    expect((moveEntry['before']! as Map)['account_id'], bookBankId);
    await lan.until(
      (snapshot) =>
          snapshot.transaction(id) is Expense &&
          (snapshot.transaction(id)! as Expense).account == owned(secretFundId),
    );
    expect(
      accountBalance(lan.snapshot.account(secretFundId)!, lan.snapshot).minor,
      -sharedExpense,
    );

    final back = await lan.useCases.update(
      snapshot: lan.snapshot,
      before: lan.snapshot.transaction(id)!,
      draft: draft(bookBankId, note: sharedExpenseNote),
    );
    expect(back.isOk, isTrue, reason: '$back');
    await minh.until(
      (snapshot) =>
          snapshot.transaction(id) != null &&
          snapshot.historyOf(id).length == 2,
    );
    expect(_bank(minh.snapshot), bankOpening - sharedExpense);
    // What Minh reads of the move back holds nothing of the private
    // version: the new entry has no `before`.
    final backEntry = minh.snapshot
        .historyOf(id)
        .singleWhere((entry) => entry.id != sharedEntry.id);
    expect(backEntry.before, isNull);
    expect(entriesIn(lanZone, id), hasLength(1));

    await pumpEventQueue();
    expect(reporter.recorded, isEmpty);
  });
}
