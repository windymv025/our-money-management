import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// What one write does to a ledger document (AD-12), stored in `write_op`.
enum WriteOp {
  /// Creates a document that does not exist yet.
  create('create'),

  /// Changes a live document; the later `edited_at` wins.
  update('update'),

  /// Soft-deletes a live document (`deleted_at`).
  delete('delete'),

  /// Brings a soft-deleted document back.
  restore('restore'),

  /// Pins a private-fund side of a transfer to another fund (Epic 6).
  repin('repin'),

  /// Moves a transaction out of its zone (AD-22, Epic 6).
  moveOut('move_out'),

  /// Moves a transaction into a zone (AD-22, Epic 6).
  moveIn('move_in');

  new(this.wireName);

  /// The value stored in the `write_op` field.
  final String wireName;

  /// The operation stored as [value], or `null` when [value] is not one.
  static WriteOp? fromWire(Object? value) {
    for (final op in values) {
      if (op.wireName == value) return op;
    }
    return null;
  }
}

/// Finds the account with an ID among the accounts the writer can see, or
/// returns `null` when there is none.
///
/// It must also return soft-deleted accounts: deleting or restoring a
/// transaction of a deleted account still resolves its sides through it.
typedef AccountLookup = Account? Function(String accountId);

/// One change to one ledger document, as a use case asks for it.
///
/// `LedgerWriter` stamps the fields it owns (`editedAt`, `updatedBy`,
/// `deletedAt`, and on a transaction create `createdBy` and `createdAt`)
/// itself; the values a use case passes for them are ignored. On any other
/// transaction change, `createdBy` and `createdAt` come from `before`. The one
/// exception: a transaction created with `origin` recurring (Story 8.2) keeps
/// the `createdBy` it carries, the creator of its rule, when that is not empty.
/// Such a transaction created with a `deletedAt` (Story 8.3, a skipped
/// occurrence) is stored deleted, with `deletedAt` = `editedAt`.
@immutable
sealed class LedgerChange {
  const new();

  /// What the change does.
  WriteOp get op;

  /// The ID of the document the change writes.
  String get id;
}

/// A change to a transaction (Giao dịch).
final class TransactionChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors: the writer takes
  /// `create`, `update`, `delete` and `restore` from here, and a move only
  /// from [TransactionChange.move].
  const new(this.op, {required this.after, this.before, this.via})
    : overTombstone = false;

  /// Creates [transaction].
  const new create(Transaction transaction)
    : op = WriteOp.create,
      after = transaction,
      before = null,
      via = null,
      overTombstone = false;

  /// Changes [before] (as stored) into [after]; both have the same ID and
  /// are stored in the same zone ([TransactionChange.move] otherwise). [via]
  /// names what asked for the change (see [via]).
  const new update({
    required Transaction this.before,
    required this.after,
    this.via,
  }) : op = WriteOp.update,
       overTombstone = false;

  /// Soft-deletes [transaction] (as stored). [via] names what asked for it
  /// (see [via]).
  const new delete(Transaction transaction, {this.via})
    : op = WriteOp.delete,
      after = transaction,
      before = null,
      overTombstone = false;

  /// Restores the deleted [transaction] (as stored).
  const new restore(Transaction transaction)
    : op = WriteOp.restore,
      after = transaction,
      before = null,
      via = null,
      overTombstone = false;

  /// Changes the live [before] (as stored) into [after], which is stored in
  /// the other zone (AD-22, Story 6.5): between the shared book and the
  /// writer's private zone. Both have the same ID and kind. The writer
  /// writes [after] in its zone under the same ID (`create`, or `move_in`
  /// when [overTombstone]: that zone holds the tombstone of an earlier
  /// move of this ID) and turns [before] into a `move_out` tombstone.
  const new move({
    required Transaction this.before,
    required this.after,
    required this.overTombstone,
  }) : op = WriteOp.moveIn,
       via = null;

  @override
  final WriteOp op;

  /// What asked for an update or a delete when it was not the member
  /// themselves: `ai` for a confirmed AI proposal (Story 14.4). The writer
  /// keeps it in the edit history entry; `null` otherwise.
  final String? via;

  /// The stored transaction an update or a move starts from; `null` for
  /// other operations.
  final Transaction? before;

  /// The transaction to write: the new one for create, update and move, the
  /// stored one for delete and restore.
  final Transaction after;

  /// For a move: whether the zone of [after] holds a `moved` tombstone of
  /// this ID already; `false` for every other operation.
  final bool overTombstone;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is TransactionChange &&
      other.op == op &&
      other.before == before &&
      other.after == after &&
      other.via == via &&
      other.overTombstone == overTombstone;

  @override
  int get hashCode => Object.hash(op, before, after, via, overTombstone);

  @override
  String toString() => 'TransactionChange(${op.wireName}, $id)';
}

/// A change to an account (Tài khoản tiền), including funds.
final class AccountChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors; this one exists
  /// for the operations of later epics, which the writer refuses for now.
  const new(this.op, {required this.after, this.before});

  /// Creates [account].
  const new create(Account account)
    : op = WriteOp.create,
      after = account,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID.
  const new update({required Account this.before, required this.after})
    : op = WriteOp.update;

  /// Soft-deletes [account] (as stored).
  const new delete(Account account)
    : op = WriteOp.delete,
      after = account,
      before = null;

  /// Restores the deleted [account] (as stored).
  const new restore(Account account)
    : op = WriteOp.restore,
      after = account,
      before = null;

  @override
  final WriteOp op;

  /// The stored account an update starts from; `null` for other operations.
  final Account? before;

  /// The account to write: the new one for create and update, the stored
  /// one for delete and restore.
  final Account after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is AccountChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'AccountChange(${op.wireName}, $id)';
}

/// A change to an account group (Story 3.4), in the shared book or the
/// writer's private zone (Story 24.19).
final class AccountGroupChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors; this one exists
  /// for the operations of later epics, which the writer refuses.
  const new(this.op, {required this.after, this.before});

  /// Creates [group].
  const new create(AccountGroup group)
    : op = WriteOp.create,
      after = group,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID.
  const new update({required AccountGroup this.before, required this.after})
    : op = WriteOp.update;

  /// Soft-deletes [group] (as stored).
  const new delete(AccountGroup group)
    : op = WriteOp.delete,
      after = group,
      before = null;

  /// Restores the deleted [group] (as stored).
  const new restore(AccountGroup group)
    : op = WriteOp.restore,
      after = group,
      before = null;

  @override
  final WriteOp op;

  /// The stored group an update starts from; `null` for other operations.
  final AccountGroup? before;

  /// The group to write: the new one for create and update, the stored one
  /// for delete and restore.
  final AccountGroup after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is AccountGroupChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'AccountGroupChange(${op.wireName}, $id)';
}

/// A change to a category (Story 3.6), always in the shared book.
final class CategoryChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors; this one exists
  /// for the operations of later epics, which the writer refuses.
  const new(this.op, {required this.after, this.before});

  /// Creates [category].
  const new create(Category category)
    : op = WriteOp.create,
      after = category,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID.
  const new update({required Category this.before, required this.after})
    : op = WriteOp.update;

  /// Soft-deletes [category] (as stored). Its `replacedBy` names the
  /// category that takes over its transactions, or `null` (Story 3.18).
  const new delete(Category category)
    : op = WriteOp.delete,
      after = category,
      before = null;

  /// Restores the deleted [category] (as stored); the writer clears its
  /// `replacedBy`.
  const new restore(Category category)
    : op = WriteOp.restore,
      after = category,
      before = null;

  @override
  final WriteOp op;

  /// The stored category an update starts from; `null` for other
  /// operations.
  final Category? before;

  /// The category to write: the new one for create and update, the stored
  /// one for delete and restore.
  final Category after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is CategoryChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'CategoryChange(${op.wireName}, $id)';
}

/// A change to a transaction template (Story 3.14), always in the shared
/// book. The app creates, updates and deletes templates; there is no
/// restore screen.
final class TemplateChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors; this one exists
  /// for the operations of later epics, which the writer refuses.
  const new(this.op, {required this.after, this.before});

  /// Creates [template].
  const new create(TransactionTemplate template)
    : op = WriteOp.create,
      after = template,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID.
  const new update({
    required TransactionTemplate this.before,
    required this.after,
  }) : op = WriteOp.update;

  /// Soft-deletes [template] (as stored).
  const new delete(TransactionTemplate template)
    : op = WriteOp.delete,
      after = template,
      before = null;

  @override
  final WriteOp op;

  /// The stored template an update starts from; `null` for other
  /// operations.
  final TransactionTemplate? before;

  /// The template to write: the new one for create and update, the stored
  /// one for delete.
  final TransactionTemplate after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is TemplateChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'TemplateChange(${op.wireName}, $id)';
}

/// A change to a recurring rule (Story 8.1), in the shared book or the
/// writer's private zone by its accounts. The app creates, updates and
/// deletes rules; there is no restore screen.
final class RecurringRuleChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors; this one exists
  /// for the operations of later epics, which the writer refuses.
  const new(this.op, {required this.after, this.before});

  /// Creates [rule].
  const new create(RecurringRule rule)
    : op = WriteOp.create,
      after = rule,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID.
  const new update({required RecurringRule this.before, required this.after})
    : op = WriteOp.update;

  /// Soft-deletes [rule] (as stored).
  const new delete(RecurringRule rule)
    : op = WriteOp.delete,
      after = rule,
      before = null;

  @override
  final WriteOp op;

  /// The stored rule an update starts from; `null` for other operations.
  final RecurringRule? before;

  /// The rule to write: the new one for create and update, the stored one
  /// for delete.
  final RecurringRule after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is RecurringRuleChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'RecurringRuleChange(${op.wireName}, $id)';
}

/// A change to an installment plan (Story 7.3), always in the shared book.
/// The app creates a plan together with its expense, in the same batch.
final class InstallmentPlanChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors; this one exists
  /// for the operations of later epics, which the writer refuses.
  const new(this.op, {required this.after, this.before});

  /// Creates [plan].
  const new create(InstallmentPlan plan)
    : op = WriteOp.create,
      after = plan,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID.
  const new update({required InstallmentPlan this.before, required this.after})
    : op = WriteOp.update;

  /// Soft-deletes [plan] (as stored).
  const new delete(InstallmentPlan plan)
    : op = WriteOp.delete,
      after = plan,
      before = null;

  @override
  final WriteOp op;

  /// The stored plan an update starts from; `null` for other operations.
  final InstallmentPlan? before;

  /// The plan to write: the new one for create and update, the stored one
  /// for delete.
  final InstallmentPlan after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is InstallmentPlanChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'InstallmentPlanChange(${op.wireName}, $id)';
}

/// A change to a budget (Story 10.1), always in the shared book. The owner
/// sets a budget: a create the first time, an update after. The writer also
/// writes a delete (soft); it refuses a restore.
final class BudgetChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors; the writer writes
  /// create, update and delete and refuses any other [op] (restore).
  const new(this.op, {required this.after, this.before});

  /// Creates [budget].
  const new create(Budget budget)
    : op = WriteOp.create,
      after = budget,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID.
  const new update({required Budget this.before, required this.after})
    : op = WriteOp.update;

  /// Soft-deletes [budget] (as stored).
  const new delete(Budget budget)
    : op = WriteOp.delete,
      after = budget,
      before = null;

  @override
  final WriteOp op;

  /// The stored budget an update starts from; `null` for other operations.
  final Budget? before;

  /// The budget to write: the new one for create and update, the stored one
  /// for delete.
  final Budget after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is BudgetChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'BudgetChange(${op.wireName}, $id)';
}

/// A change to a day note (Story 11.3), always in the shared book. The writer
/// writes create, update and delete (soft); it refuses a restore.
final class DayNoteChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors; the writer writes
  /// create, update and delete and refuses any other [op] (restore).
  const new(this.op, {required this.after, this.before});

  /// Creates [note].
  const new create(DayNote note)
    : op = WriteOp.create,
      after = note,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID.
  const new update({required DayNote this.before, required this.after})
    : op = WriteOp.update;

  /// Soft-deletes [note] (as stored).
  const new delete(DayNote note)
    : op = WriteOp.delete,
      after = note,
      before = null;

  @override
  final WriteOp op;

  /// The stored note an update starts from; `null` for other operations.
  final DayNote? before;

  /// The note to write: the new one for create and update, the stored one
  /// for delete.
  final DayNote after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is DayNoteChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'DayNoteChange(${op.wireName}, $id)';
}

/// A change to an event (Đám tiệc), always in the shared book (Story 15.1,
/// AD-30). It is a one-document change and never a companion of another
/// change.
final class EventChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors.
  const new(this.op, {required this.after, this.before});

  /// Creates [event].
  const new create(Event event)
    : op = WriteOp.create,
      after = event,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID.
  const new update({required Event this.before, required this.after})
    : op = WriteOp.update;

  /// Soft-deletes [event] (as stored).
  const new delete(Event event)
    : op = WriteOp.delete,
      after = event,
      before = null;

  /// Restores the deleted [event] (as stored).
  const new restore(Event event)
    : op = WriteOp.restore,
      after = event,
      before = null;

  @override
  final WriteOp op;

  /// The stored event an update starts from; `null` for other operations.
  final Event? before;

  /// The event to write: the new one for create and update, the stored one
  /// for delete and restore.
  final Event after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is EventChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'EventChange(${op.wireName}, $id)';
}

/// A change to a guest of an event (Khách mời), always in the shared book
/// (Story 15.1, AD-30). It is a one-document change and never a companion of
/// another change.
final class EventGuestChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors.
  const new(this.op, {required this.after, this.before});

  /// Creates [guest].
  const new create(EventGuest guest)
    : op = WriteOp.create,
      after = guest,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID.
  const new update({required EventGuest this.before, required this.after})
    : op = WriteOp.update;

  /// Soft-deletes [guest] (as stored).
  const new delete(EventGuest guest)
    : op = WriteOp.delete,
      after = guest,
      before = null;

  /// Restores the deleted [guest] (as stored).
  const new restore(EventGuest guest)
    : op = WriteOp.restore,
      after = guest,
      before = null;

  @override
  final WriteOp op;

  /// The stored guest an update starts from; `null` for other operations.
  final EventGuest? before;

  /// The guest to write: the new one for create and update, the stored one
  /// for delete and restore.
  final EventGuest after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is EventGuestChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'EventGuestChange(${op.wireName}, $id)';
}

/// A change to a receipt photo of a transaction (Story 11.4), in the zone of
/// that transaction.
///
/// As a companion of a transaction change (create, update or move), the
/// writer picks the zone: a create goes in the zone the transaction is
/// written to (its `membershipId` and `path` are set by the writer), a
/// delete names a stored photo of the zone the transaction leaves or keeps.
/// Alone, an update (the upload service marks a photo uploaded) or a delete
/// (removing a photo) of a stored photo; it never touches the transaction.
/// The writer refuses a restore.
final class AttachmentChange extends LedgerChange {
  /// A change of any [op]. Prefer the named constructors.
  const new(this.op, {required this.after, this.before});

  /// Creates [attachment]; the writer sets its zone and path.
  const new create(Attachment attachment)
    : op = WriteOp.create,
      after = attachment,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same ID,
  /// transaction and path.
  const new update({required Attachment this.before, required this.after})
    : op = WriteOp.update;

  /// Soft-deletes [attachment] (as stored).
  const new delete(Attachment attachment)
    : op = WriteOp.delete,
      after = attachment,
      before = null;

  @override
  final WriteOp op;

  /// The stored attachment an update starts from; `null` for other
  /// operations.
  final Attachment? before;

  /// The attachment to write: the new one for create and update, the stored
  /// one for delete.
  final Attachment after;

  @override
  String get id => after.id;

  @override
  bool operator ==(Object other) =>
      other is AttachmentChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'AttachmentChange(${op.wireName}, $id)';
}

/// A change to the writer's private zone document
/// (`private/{membership_id}`, Story 6.1): its default receiving fund. The
/// writer refuses the zone of another member ([PermissionDeniedFailure]).
///
/// It goes alone, or as a companion of an [AccountChange] of one of the
/// writer's private funds, in the same batch.
final class PrivateZoneChange extends LedgerChange {
  /// Creates the zone document [zone], which does not exist yet.
  const new create(PrivateZone zone)
    : op = WriteOp.create,
      after = zone,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same
  /// membership.
  const new update({required PrivateZone this.before, required this.after})
    : op = WriteOp.update;

  @override
  final WriteOp op;

  /// The stored document an update starts from; `null` for a create.
  final PrivateZone? before;

  /// The document to write.
  final PrivateZone after;

  @override
  String get id => after.membershipId;

  @override
  bool operator ==(Object other) =>
      other is PrivateZoneChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'PrivateZoneChange(${op.wireName})';
}

/// A change to a private gold type of the writer
/// (`private/{membership_id}/currencies/{code}`, Story 16.1, AD-31): create
/// or update only, never a delete. The type must be private to the writer
/// ([GoldTypeVisibility.private] with their membership); the code, the unit
/// and the kind never change. The document carries no write protocol fields,
/// only `server_updated_at`, and has no edit history.
final class PrivateGoldTypeChange extends LedgerChange {
  /// Creates the private gold type [type], which does not exist yet.
  const new create(GoldType type)
    : op = WriteOp.create,
      after = type,
      before = null;

  /// Changes [before] (as stored) into [after]; both have the same code.
  const new update({required GoldType this.before, required this.after})
    : op = WriteOp.update;

  @override
  final WriteOp op;

  /// The stored type an update starts from; `null` for a create.
  final GoldType? before;

  /// The type to write.
  final GoldType after;

  @override
  String get id => after.code;

  @override
  bool operator ==(Object other) =>
      other is PrivateGoldTypeChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'PrivateGoldTypeChange(${op.wireName})';
}

/// Which side of a transfer a private fund is on (`side` of a
/// `transfer_sides` document, AD-3).
enum FundSide {
  /// The money leaves the fund.
  source,

  /// The money enters the fund.
  dest,
}

/// Which real private fund of its owner stands behind the `pf:` side of a
/// shared-book transfer (`private/{m}/transfer_sides/{transactionId}`, AD-3,
/// Story 6.3).
@immutable
final class TransferSidePin {
  /// Creates a pin.
  const new({
    required this.transactionId,
    required this.side,
    required this.fundId,
    required this.createdBy,
    required this.createdAt,
    this.toAmount,
    this.toFxToMain,
  });

  /// The ID of the transfer, also the ID of the pin.
  final String transactionId;

  /// The side of the transfer the fund is on.
  final FundSide side;

  /// The real ID of the private fund.
  final String fundId;

  /// What the fund receives when its currency differs from the transfer's
  /// (destination only), with [toFxToMain]; `null` otherwise.
  final Money? toAmount;

  /// The rate of [toAmount] to the main currency, a decimal string; `null`
  /// without [toAmount].
  final String? toFxToMain;

  /// Who pinned it first; kept by a repin.
  final String createdBy;

  /// When it was pinned first; kept by a repin.
  final DateTime createdAt;

  /// This pin with [fundId], [toAmount] and [toFxToMain] changed.
  TransferSidePin repinned({
    required String fundId,
    Money? toAmount,
    String? toFxToMain,
  }) => TransferSidePin(
    transactionId: transactionId,
    side: side,
    fundId: fundId,
    toAmount: toAmount,
    toFxToMain: toFxToMain,
    createdBy: createdBy,
    createdAt: createdAt,
  );

  @override
  bool operator ==(Object other) =>
      other is TransferSidePin &&
      other.transactionId == transactionId &&
      other.side == side &&
      other.fundId == fundId &&
      other.toAmount == toAmount &&
      other.toFxToMain == toFxToMain &&
      other.createdBy == createdBy &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    transactionId,
    side,
    fundId,
    toAmount,
    toFxToMain,
    createdBy,
    createdAt,
  );

  @override
  String toString() => 'TransferSidePin($transactionId, ${side.name})';
}

/// A change to a transfer side of the writer's private zone (Story 6.3): a
/// pin of a transfer another member made into the writer's `pf:` alias
/// (`TransferSideChange.create`), or a move of a pinned side to another
/// fund of the writer (`TransferSideChange.repin`). The writer refuses a
/// fund that is not its own. It has no edit history.
final class TransferSideChange extends LedgerChange {
  /// Pins [pin], which does not exist yet.
  const new create(TransferSidePin pin)
    : op = WriteOp.create,
      after = pin,
      before = null;

  /// Moves the stored [before] to the fund of [after]; both are of the same
  /// transfer and side, and [after] keeps who and when of [before].
  const new repin({required TransferSidePin this.before, required this.after})
    : op = WriteOp.repin;

  @override
  final WriteOp op;

  /// The stored pin a repin starts from; `null` for a create.
  final TransferSidePin? before;

  /// The pin to write.
  final TransferSidePin after;

  @override
  String get id => after.transactionId;

  @override
  bool operator ==(Object other) =>
      other is TransferSideChange &&
      other.op == op &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(op, before, after);

  @override
  String toString() => 'TransferSideChange(${op.wireName}, $id)';
}

/// A main change and the companion records that must be written in the
/// same batch (AD-8), for example a transfer and its fee expense.
///
/// The writer never splits one operation over two batches.
@immutable
final class LedgerOperation {
  /// Creates an operation of [primary] with its [companions].
  const new(this.primary, {this.companions = const []});

  /// The main change.
  final LedgerChange primary;

  /// Changes to the companion records of [primary]: the fee expense of a
  /// transfer (`feeOf` set to the transfer's ID), the debit cards linked to
  /// a bank account that is deleted or restored (Story 3.16), with the same
  /// operation, the live subcategories of a category that is deleted or
  /// restored (Story 3.18), with the same operation, or the writer's private
  /// zone document when [primary] changes one of the writer's private funds
  /// (Story 6.1); or the receipt photos a created, updated or moved
  /// transaction gets or loses ([AttachmentChange], Story 11.4), any number.
  final List<LedgerChange> companions;

  /// [primary] followed by [companions].
  List<LedgerChange> get changes => [primary, ...companions];
}

/// One batch the writer applied on the device: every document in it
/// carries the same [writeId] and [editedAt] (AD-12, AD-20).
@immutable
final class LedgerBatch {
  /// Creates a batch.
  const new({
    required this.writeId,
    required this.editedAt,
    required this.changes,
    required this.confirmed,
  });

  /// The UUID v7 of the batch, in `write_id` of each of its documents.
  final String writeId;

  /// The device time of the batch, in `edited_at` of each of its documents.
  final DateTime editedAt;

  /// The changes of the batch with the fields the writer stamped
  /// (`editedAt`, `updatedBy`, `deletedAt`), in the order they were asked.
  final List<LedgerChange> changes;

  /// Completes once the server took the batch ([Ok]) or refused it
  /// (`Err(SyncRejectedFailure())`). It never completes with an error.
  final Future<Result<void, Failure>> confirmed;
}

/// The single gate for every ledger write (AD-20).
///
/// It picks the zone (shared book or the writer's private zone) and the
/// `pf:` alias (AD-4), adds the companion records (edit history, transfer
/// side; AD-8), stamps the fields of the write protocol (AD-12) and splits
/// the operations into batches that fit the lookup limit of the rules.
abstract interface class LedgerWriter {
  /// Writes [operations] in order.
  ///
  /// Completes once every batch is applied on the device, without waiting
  /// for the server; each [LedgerBatch.confirmed] tells what the server
  /// did. On a failure nothing is written: [NotFoundFailure] for an account
  /// it cannot find, [PermissionDeniedFailure] for another member's private
  /// fund, [InvalidDataFailure] for anything else that is not valid.
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  );
}
