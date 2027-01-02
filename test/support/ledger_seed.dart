import 'package:our_money/data/firestore/ledger_writer/account_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/account_group_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/attachment_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/budget_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/category_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/day_note_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/event_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/event_guest_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/history_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/installment_plan_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/private_zone_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/recurring_rule_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/template_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/templates/template.dart';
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

/// The membership of the test user in [testHouseholdId] (the harness's
/// ledger scope).
const String testMembershipId = 'm-$testHouseholdId';

/// Stores private fund [account] in the private zone of [membershipId]
/// (Story 6.1), as another device of its owner would have written it.
void seedPrivateAccount(
  MemoryLedgerServer server,
  Account account, {
  String membershipId = testMembershipId,
  String householdId = testHouseholdId,
}) => server.serverWrite(
  '${ledgerZonePath(householdId, membershipId)}/$accountsCollection/'
  '${account.id}',
  AccountDto.fromAccount(
    account,
    stamp: _stamp(account.id),
    createdBy: 'test-uid',
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores the zone document of [membershipId] naming [fundId] as the
/// default receiving fund (Story 6.1).
void seedPrivateZone(
  MemoryLedgerServer server,
  String? fundId, {
  String membershipId = testMembershipId,
  String householdId = testHouseholdId,
}) => server.serverWrite(
  ledgerZonePath(householdId, membershipId),
  PrivateZoneDto(
    id: membershipId,
    defaultReceivingFundId: fundId,
    createdBy: 'test-uid',
    createdAt: seededAt,
    stamp: _stamp(membershipId),
  ).createMap()..remove(LedgerFields.serverUpdatedAt),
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

/// Stores the private [group] of [membershipId] (Story 24.19).
void seedPrivateGroup(
  MemoryLedgerServer server,
  AccountGroup group, {
  String membershipId = testMembershipId,
  String householdId = testHouseholdId,
}) => server.serverWrite(
  '${ledgerZonePath(householdId, membershipId)}/$accountGroupsCollection/'
  '${group.id}',
  AccountGroupDto.fromGroup(
    group,
    stamp: _stamp(group.id),
    createdBy: 'test-uid',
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

/// Stores [transaction], on owned accounts, in the shared book of
/// [householdId]; a side of a transfer may also be the private fund of a
/// member (its `pf:` alias).
void seedTransaction(
  MemoryLedgerServer server,
  Transaction transaction, {
  String householdId = testHouseholdId,
}) {
  String stored(AccountRef side) => switch (side) {
    Owned(:final accountId) => accountId,
    PrivateFundOf(:final membershipId) => '$privateFundPrefix$membershipId',
  };
  final (accountId, toAccountId) = switch (transaction) {
    Income(account: Owned(:final accountId)) ||
    Expense(account: Owned(:final accountId)) => (accountId, null),
    Transfer(:final from, :final to) => (stored(from), stored(to)),
    _ => throw ArgumentError('a transaction on owned accounts'),
  };
  server.serverWrite(
    _path(householdId, transactionsCollection, transaction.id),
    TransactionDto.fromTransaction(
      transaction,
      accountId: accountId,
      toAccountId: toAccountId,
      stamp: _stamp(transaction.id),
    ).toMap()..remove(LedgerFields.serverUpdatedAt),
  );
}

/// Stores the edit history entry [id] of [after] (from [before]) in the
/// shared book of [householdId], written by [by] at [at] as operation [op]
/// (Story 3.12); with [rejectedVersion], a version the server did not keep.
void seedHistory(
  MemoryLedgerServer server,
  String id, {
  required Transaction after,
  required String by,
  required DateTime at,
  Transaction? before,
  WriteOp op = WriteOp.update,
  bool rejectedVersion = false,
  String householdId = testHouseholdId,
}) {
  Map<String, Object?> content(Transaction transaction) {
    final (accountId, toAccountId) = switch (transaction) {
      Income(account: Owned(:final accountId)) ||
      Expense(account: Owned(:final accountId)) => (accountId, null),
      Transfer(
        from: Owned(accountId: final from),
        to: Owned(accountId: final to),
      ) =>
        (from, to),
      _ => throw ArgumentError('a transaction on owned accounts'),
    };
    return TransactionDto.fromTransaction(
      transaction,
      accountId: accountId,
      toAccountId: toAccountId,
      stamp: _stamp(transaction.id),
    ).content();
  }

  server.serverWrite(
    _path(householdId, historyCollection, id),
    HistoryDto(
      id: id,
      transactionId: after.id,
      before: before == null ? null : content(before),
      after: content(after),
      createdBy: by,
      createdAt: at,
      stamp: WriteStamp(
        writeOp: op,
        writeId: 'seed-$id',
        editedAt: at,
        updatedBy: by,
      ),
      extra: {if (rejectedVersion) HistoryFields.rejectedVersion: true},
    ).toMap()..remove(LedgerFields.serverUpdatedAt),
  );
}

/// Stores [template] in the shared book of [householdId] (Story 3.14).
void seedTemplate(
  MemoryLedgerServer server,
  TransactionTemplate template, {
  String householdId = testHouseholdId,
}) => server.serverWrite(
  _path(householdId, templatesCollection, template.id),
  TemplateDto.fromTemplate(
    template,
    stamp: _stamp(template.id),
    createdBy: 'owner-uid',
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores [rule] in the shared book of [householdId], or in the private zone
/// of [membershipId] when given (Story 8.1).
void seedRecurringRule(
  MemoryLedgerServer server,
  RecurringRule rule, {
  String householdId = testHouseholdId,
  String? membershipId,
}) => server.serverWrite(
  membershipId == null
      ? _path(householdId, recurringRulesCollection, rule.id)
      : 'households/$householdId/private/$membershipId/'
            '$recurringRulesCollection/${rule.id}',
  RecurringRuleDto.fromRule(
    rule,
    stamp: _stamp(rule.id),
    createdBy: rule.createdBy.isEmpty ? 'owner-uid' : rule.createdBy,
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores [plan] in the shared book of [householdId] (Story 7.3).
void seedInstallmentPlan(
  MemoryLedgerServer server,
  InstallmentPlan plan, {
  String householdId = testHouseholdId,
}) => server.serverWrite(
  _path(householdId, installmentPlansCollection, plan.id),
  InstallmentPlanDto.fromPlan(
    plan,
    stamp: _stamp(plan.id),
    createdBy: 'owner-uid',
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores [budget] in the shared book of [householdId] (Story 10.1).
void seedBudget(
  MemoryLedgerServer server,
  Budget budget, {
  String householdId = testHouseholdId,
}) => server.serverWrite(
  _path(householdId, budgetsCollection, budget.id),
  BudgetDto.fromBudget(
    budget,
    stamp: _stamp(budget.id),
    createdBy: 'owner-uid',
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores [note] in the shared book of [householdId] (Story 11.3).
void seedDayNote(
  MemoryLedgerServer server,
  DayNote note, {
  String householdId = testHouseholdId,
}) => server.serverWrite(
  _path(householdId, dayNotesCollection, note.id),
  DayNoteDto.fromNote(
    note,
    stamp: _stamp(note.id),
    createdBy: note.createdBy.isEmpty ? 'owner-uid' : note.createdBy,
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores [event] in the shared book of [householdId] (Story 15.1).
void seedEvent(
  MemoryLedgerServer server,
  Event event, {
  String householdId = testHouseholdId,
}) => server.serverWrite(
  _path(householdId, eventsCollection, event.id),
  EventDto.fromEvent(
    event,
    stamp: _stamp(event.id),
    createdBy: event.createdBy.isEmpty ? 'owner-uid' : event.createdBy,
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores [guest] in the shared book of [householdId] (Story 15.1).
void seedEventGuest(
  MemoryLedgerServer server,
  EventGuest guest, {
  String householdId = testHouseholdId,
}) => server.serverWrite(
  _path(householdId, eventGuestsCollection, guest.id),
  EventGuestDto.fromGuest(
    guest,
    stamp: _stamp(guest.id),
    createdBy: guest.createdBy.isEmpty ? 'owner-uid' : guest.createdBy,
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);

/// Stores [photo] in the shared book of [householdId], or in the private zone
/// of its `membershipId` (Story 11.4).
void seedAttachment(
  MemoryLedgerServer server,
  Attachment photo, {
  String householdId = testHouseholdId,
}) => server.serverWrite(
  '${ledgerZonePath(householdId, photo.membershipId)}/$attachmentsCollection/'
  '${photo.id}',
  AttachmentDto.fromAttachment(
    photo,
    stamp: _stamp(photo.id),
    createdBy: photo.createdBy.isEmpty ? 'owner-uid' : photo.createdBy,
    createdAt: seededAt,
  ).toMap()..remove(LedgerFields.serverUpdatedAt),
);
