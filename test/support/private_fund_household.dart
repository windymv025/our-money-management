import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/templates/template_use_cases.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/private_transfer_pins.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/services/error_reporter.dart';

import 'book_harness.dart';
import 'fake_household_repository.dart';
import 'fake_members_repository.dart';
import 'ledger_fixtures.dart';
import 'ledger_seed.dart';

// Story 6.4: one household seen from two devices on one memory server.
// Minh (the owner, the signed-in test user) and Lan (an editor with the
// private fund "Quỹ bí mật"), every write of the ledger made through the
// use cases and the real LedgerWriter, so each device's snapshot holds
// exactly what that member may read.

/// Minh's ledger scope: the test user and the membership of the harness.
const LedgerScope minhScope = LedgerScope(
  householdId: testHouseholdId,
  uid: 'test-uid',
  membershipId: testMembershipId,
);

/// Lan's ledger scope: "Lan" of [testMembers].
const LedgerScope lanScope = LedgerScope(
  householdId: testHouseholdId,
  uid: 'uid-lan',
  membershipId: lanMembershipId,
);

/// Lan's private fund, her default receiving fund.
const String secretFundId = 'fund-secret';

/// The name of [secretFundId].
const String secretFundName = 'Quỹ bí mật';

/// The opening balance of "Techcombank" ([bookBankId]).
const int bankOpening = 1000000;

/// The shared income: "Lương chung", into "Techcombank".
const String sharedIncomeId = 'shared-income';

/// The amount of [sharedIncomeId].
const int sharedIncome = 7000000;

/// The note of [sharedIncomeId].
const String sharedIncomeNote = 'Lương chung';

/// The shared expense: "Đi chợ chung", from "Techcombank".
const String sharedExpenseId = 'shared-expense';

/// The amount of [sharedExpenseId].
const int sharedExpense = 250000;

/// The note of [sharedExpenseId].
const String sharedExpenseNote = 'Đi chợ chung';

/// The shared template "Đi chợ" on "Techcombank".
const String sharedTemplateName = 'Đi chợ hằng tuần';

/// Lan's income in [secretFundId].
const int privateIncome = 4321000;

/// The note of Lan's income.
const String privateIncomeNote = 'Lương riêng của Lan';

/// Lan's expense in [secretFundId], once edited from [privateExpenseBefore].
const int privateExpense = 1234000;

/// The amount Lan first recorded her expense with.
const int privateExpenseBefore = 1111000;

/// The note of Lan's expense.
const String privateExpenseNote = 'Mua sắm riêng của Lan';

/// The name of Lan's template on [secretFundId].
const String privateTemplateName = 'Mẫu riêng của Lan';

/// Minh's transfer "Techcombank" → Lan's private funds, once edited from
/// [transferInBefore].
const int transferIn = 200000;

/// The amount Minh first recorded his transfer with.
const int transferInBefore = 150000;

/// Lan's transfer [secretFundId] → "Techcombank".
const int transferOut = 300000;

/// The balance of "Techcombank" for both members: the opening balance,
/// the shared income and expense, both transfers.
const int bankBalance =
    bankOpening + sharedIncome - sharedExpense - transferIn + transferOut;

/// The balance of [secretFundId], for Lan.
const int secretFundBalance =
    privateIncome - privateExpense + transferIn - transferOut;

/// Every name, note and amount of Lan's private fund no one else may see.
const List<String> privateTexts = [
  secretFundName,
  privateIncomeNote,
  privateExpenseNote,
  privateTemplateName,
];

/// The amounts of Lan's private fund no one else may see, in minor units.
const List<int> privateAmounts = [
  privateIncome,
  privateExpense,
  privateExpenseBefore,
  secretFundBalance,
];

/// Totals that would hold Lan's private money if a surface of another
/// member added it in, in minor units: the income and the expense of the
/// period with hers, what remains with hers, and every balance with her
/// fund's.
const List<int> combinedAmounts = [
  sharedIncome + privateIncome,
  sharedExpense + privateExpense,
  sharedIncome + privateIncome - sharedExpense - privateExpense,
  bankBalance + secretFundBalance,
];

/// A member's device on `server`: its store, writer and use cases, its
/// writes stamped by `clock`; `reporter` receives the errors of its sync.
/// [dispose] it when done.
final class MemberDevice {
  new(
    MemoryLedgerServer server,
    this.scope,
    DateTime Function() clock, {
    ErrorReporter? reporter,
  }) {
    final backend = MemoryLedgerBackend(
      server,
      clock: clock,
      reporter: reporter,
    );
    store = LedgerStore(backend.source(scope));
    writer = OptimisticLedgerWriter(
      backend.writer(scope, (id) => store.current.snapshot.account(id)),
      store,
    );
    var transactions = 0;
    var templates = 0;
    final prefix = scope.uid == minhScope.uid ? 'minh' : 'lan';
    useCases = TransactionUseCases(
      writer,
      newId: () => '$prefix-tx${++transactions}',
      membershipId: scope.membershipId,
      uid: scope.uid,
    );
    templateUseCases = TemplateUseCases(
      writer,
      newId: () => '$prefix-tpl${++templates}',
    );
  }

  final LedgerScope scope;
  late final LedgerStore store;
  late final LedgerWriter writer;
  late final TransactionUseCases useCases;
  late final TemplateUseCases templateUseCases;

  LedgerSnapshot get snapshot => store.current.snapshot;

  /// Waits until the store has every channel and [ready] holds.
  Future<void> until(bool Function(LedgerSnapshot snapshot) ready) => store
      .watch()
      .firstWhere((state) => state.loaded && ready(state.snapshot))
      .timeout(const Duration(seconds: 5));

  /// Closes the store.
  Future<void> dispose() => store.dispose();
}

T _value<T>(Result<T, Failure> result) {
  expect(result.isOk, isTrue, reason: '$result');
  return (result as Ok<T, Failure>).value;
}

/// The household of Story 6.4 once every write is on both devices:
/// [minhSnapshot] and [lanSnapshot] are what each device reads.
///
/// - Shared book: "Techcombank" ([bookBankId], [bankOpening]), "Lương"
///   and "Ăn uống", the income [sharedIncomeId] and the expense
///   [sharedExpenseId] on it, the template [sharedTemplateName].
/// - Lan's private zone: [secretFundName], her default receiving fund;
///   through her use cases an income ([privateIncomeNote]) and an expense
///   ([privateExpenseNote], edited once: an edit history entry in her
///   zone) in it, the template [privateTemplateName] on it and a transfer
///   of [transferOut] out of it into "Techcombank".
/// - Through Minh's use cases a transfer of [transferInBefore], edited to
///   [transferIn], "Techcombank" → Lan's private funds, then pinned on
///   Lan's device ([PinIncomingPrivateTransfers]).
final class PrivateFundHousehold {
  new _({
    required this.minhSnapshot,
    required this.lanSnapshot,
    required this.privateIncomeId,
    required this.privateExpenseId,
    required this.transferInId,
    required this.transferOutId,
  });

  /// Seeds the server, writes through both devices and waits until both
  /// have read everything; the stores are closed when it returns.
  static Future<PrivateFundHousehold> build() async {
    final server = MemoryLedgerServer();
    seedAccount(
      server,
      account(
        bookBankId,
        name: 'Techcombank',
        initialBalance: vnd(bankOpening),
      ),
    );
    for (final item in [
      category(bookSalaryId, name: 'Lương', kind: CategoryKind.income),
      category(bookFoodId, name: 'Ăn uống'),
    ]) {
      seedCategory(server, item);
    }
    seedTransaction(
      server,
      income(
        sharedIncomeId,
        amount: vnd(sharedIncome),
        categoryId: bookSalaryId,
        account: owned(bookBankId),
        occurredOn: bookToday,
        occurredAt: localAt(bookToday, 8),
        note: sharedIncomeNote,
        createdBy: minhScope.uid,
      ),
    );
    seedTransaction(
      server,
      expense(
        sharedExpenseId,
        amount: vnd(sharedExpense),
        categoryId: bookFoodId,
        account: owned(bookBankId),
        occurredOn: bookToday,
        occurredAt: localAt(bookToday, 9),
        note: sharedExpenseNote,
        createdBy: minhScope.uid,
      ),
    );
    seedTemplate(
      server,
      template(
        'shared-template',
        name: sharedTemplateName,
        accountId: bookBankId,
        categoryId: bookFoodId,
      ),
    );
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
    seedPrivateZone(server, secretFundId, membershipId: lanMembershipId);

    // Every write a millisecond later than the one before, from a moment
    // before the test clock (testNow), so an edit is newer than its create.
    var now = localAt(bookToday, 7);
    DateTime tick() => now = now.add(const Duration(milliseconds: 1));
    final minh = MemberDevice(server, minhScope, tick);
    final lan = MemberDevice(server, lanScope, tick);
    try {
      await minh.until((snapshot) => snapshot.account(bookBankId) != null);
      await lan.until((snapshot) => snapshot.account(secretFundId) != null);

      // Lan, inside her private fund.
      final salary = _value(
        await lan.useCases.record(
          snapshot: lan.snapshot,
          draft: TransactionDraft(
            kind: TransactionKind.income,
            amount: vnd(privateIncome),
            categoryId: bookSalaryId,
            accountId: secretFundId,
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 7, 30),
            note: privateIncomeNote,
          ),
        ),
      );
      final recorded = _value(
        await lan.useCases.record(
          snapshot: lan.snapshot,
          draft: TransactionDraft(
            kind: TransactionKind.expense,
            amount: vnd(privateExpenseBefore),
            categoryId: bookFoodId,
            accountId: secretFundId,
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 10),
            note: privateExpenseNote,
          ),
        ),
      );
      await lan.until((snapshot) => snapshot.transaction(recorded.id) != null);
      _value(
        await lan.useCases.update(
          snapshot: lan.snapshot,
          before: lan.snapshot.transaction(recorded.id)!,
          draft: TransactionDraft(
            kind: TransactionKind.expense,
            amount: vnd(privateExpense),
            categoryId: bookFoodId,
            accountId: secretFundId,
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 10),
            note: privateExpenseNote,
          ),
        ),
      );
      _value(
        await lan.templateUseCases.save(
          snapshot: lan.snapshot,
          draft: const TemplateDraft(
            kind: TransactionKind.expense,
            name: privateTemplateName,
            accountId: secretFundId,
            categoryId: bookFoodId,
          ),
        ),
      );
      final out = _value(
        await lan.useCases.recordTransfer(
          snapshot: lan.snapshot,
          draft: TransferDraft(
            amount: vnd(transferOut),
            fromAccountId: secretFundId,
            to: owned(bookBankId),
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 9, 45),
          ),
        ),
      );

      // Minh, into Lan's private funds.
      final sent = _value(
        await minh.useCases.recordTransfer(
          snapshot: minh.snapshot,
          draft: TransferDraft(
            amount: vnd(transferInBefore),
            fromAccountId: bookBankId,
            to: const AccountRef.privateFundOf(lanMembershipId),
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 9, 30),
          ),
        ),
      );
      await minh.until((snapshot) => snapshot.transaction(sent.id) != null);
      _value(
        await minh.useCases.updateTransfer(
          snapshot: minh.snapshot,
          before: minh.snapshot.transaction(sent.id)! as Transfer,
          draft: TransferDraft(
            amount: vnd(transferIn),
            fromAccountId: bookBankId,
            to: const AccountRef.privateFundOf(lanMembershipId),
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 9, 30),
          ),
        ),
      );
      await lan.until(
        (snapshot) => snapshot.transaction(sent.id)?.amount == vnd(transferIn),
      );
      _value(
        await PinIncomingPrivateTransfers(
          lan.writer,
          lan.store,
          membershipId: lanMembershipId,
          mainCurrency: 'VND',
        )(),
      );

      await lan.until(
        (snapshot) =>
            (snapshot.transaction(sent.id)! as Transfer).to ==
                owned(secretFundId) &&
            snapshot.history.isNotEmpty &&
            snapshot.templates.length == 2 &&
            snapshot.transaction(out.id) != null,
      );
      await minh.until(
        (snapshot) =>
            snapshot.transaction(out.id) != null &&
            snapshot.transaction(sent.id)?.amount == vnd(transferIn),
      );
      return PrivateFundHousehold._(
        minhSnapshot: minh.snapshot,
        lanSnapshot: lan.snapshot,
        privateIncomeId: salary.id,
        privateExpenseId: recorded.id,
        transferInId: sent.id,
        transferOutId: out.id,
      );
    } finally {
      await minh.store.dispose();
      await lan.store.dispose();
    }
  }

  /// What Minh's device reads.
  final LedgerSnapshot minhSnapshot;

  /// What Lan's device reads.
  final LedgerSnapshot lanSnapshot;

  /// Lan's income [privateIncomeNote] in [secretFundName].
  final String privateIncomeId;

  /// Lan's expense [privateExpenseNote] in [secretFundName].
  final String privateExpenseId;

  /// Minh's transfer "Techcombank" → Lan's private funds.
  final String transferInId;

  /// Lan's transfer [secretFundName] → "Techcombank".
  final String transferOutId;
}
