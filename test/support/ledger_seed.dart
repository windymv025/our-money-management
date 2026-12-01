import 'package:our_money/data/firestore/ledger_writer/account_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/account_group_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/category_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import 'fake_household_repository.dart';

// Puts ledger documents straight on a MemoryLedgerServer, as another
// device of the owner would have written them, for widget tests.

/// When the seeded documents were written: well before any test write.
final DateTime seededAt = DateTime.utc(2026, 10, 30);

WriteStamp _stamp(String id) => WriteStamp(
  writeOp: WriteOp.create,
  writeId: 'seed-$id',
  editedAt: seededAt,
  updatedBy: 'owner-uid',
);

String _path(String householdId, String collection, String id) =>
    '$householdsPath/$householdId/$collection/$id';

/// Stores [account] in the shared book of [householdId].
void seedAccount(
  MemoryLedgerServer server,
  Account account, {
  String householdId = testHouseholdId,
}) => server.serverWrite(
  _path(householdId, accountsCollection, account.id),
  AccountDto.fromAccount(
    account,
    stamp: _stamp(account.id),
    createdBy: 'owner-uid',
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores [group] in the shared book of [householdId].
void seedGroup(
  MemoryLedgerServer server,
  AccountGroup group, {
  String householdId = testHouseholdId,
}) => server.serverWrite(
  _path(householdId, accountGroupsCollection, group.id),
  AccountGroupDto.fromGroup(
    group,
    stamp: _stamp(group.id),
    createdBy: 'owner-uid',
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores [category] in the shared book of [householdId].
void seedCategory(
  MemoryLedgerServer server,
  Category category, {
  String householdId = testHouseholdId,
}) => server.serverWrite(
  _path(householdId, categoriesCollection, category.id),
  CategoryDto.fromCategory(
    category,
    stamp: _stamp(category.id),
    createdBy: 'owner-uid',
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores [transaction], an income or expense on an owned account, in the
/// shared book of [householdId].
void seedTransaction(
  MemoryLedgerServer server,
  Transaction transaction, {
  String householdId = testHouseholdId,
}) {
  final accountId = switch (transaction) {
    Income(account: Owned(:final accountId)) ||
    Expense(account: Owned(:final accountId)) => accountId,
    _ => throw ArgumentError('an income or expense on an owned account'),
  };
  server.serverWrite(
    _path(householdId, transactionsCollection, transaction.id),
    TransactionDto.fromTransaction(
      transaction,
      accountId: accountId,
      toAccountId: null,
      stamp: _stamp(transaction.id),
    ).toMap()..remove(LedgerFields.serverUpdatedAt),
  );
}
