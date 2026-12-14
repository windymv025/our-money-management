import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The accounts, account groups, categories, transactions, edit history
/// entries and transaction templates the ledger rules look things up in,
/// by ID, the signed-in member's private zone document, the transfer
/// sides of their private zone and the IDs of the transactions moved
/// between zones.
///
/// Built from any lists; when two entries share an ID, the last one wins.
@immutable
final class LedgerSnapshot {
  /// Creates a snapshot of [accounts], [accountGroups], [categories],
  /// [transactions], [history], [templates], [recurringRules],
  /// [installmentPlans], [budgets], [dayNotes], [events], [eventGuests],
  /// [privateZone], [transferSides] and [movedTransactionIds].
  new({
    Iterable<Account> accounts = const [],
    Iterable<Transaction> transactions = const [],
    Iterable<AccountGroup> accountGroups = const [],
    Iterable<Category> categories = const [],
    Iterable<HistoryEntry> history = const [],
    Iterable<TransactionTemplate> templates = const [],
    Iterable<RecurringRule> recurringRules = const [],
    Iterable<InstallmentPlan> installmentPlans = const [],
    Iterable<Budget> budgets = const [],
    Iterable<DayNote> dayNotes = const [],
    Iterable<Event> events = const [],
    Iterable<EventGuest> eventGuests = const [],
    Iterable<Attachment> attachments = const [],
    this.privateZone,
    Map<String, TransferSidePin> transferSides = const {},
    Set<String> movedTransactionIds = const {},
    Map<String, String> storedCategoryIds = const {},
  }) : storedCategoryIds = Map.unmodifiable(storedCategoryIds),
       transferSides = Map.unmodifiable(transferSides),
       movedTransactionIds = Set.unmodifiable(movedTransactionIds),
       _history = Map.unmodifiable({
         for (final entry in history) entry.id: entry,
       }),
       _historyByTransaction = _groupHistory(history),
       _accounts = Map.unmodifiable({
         for (final account in accounts) account.id: account,
       }),
       _transactions = Map.unmodifiable({
         for (final transaction in transactions) transaction.id: transaction,
       }),
       _accountGroups = Map.unmodifiable({
         for (final group in accountGroups) group.id: group,
       }),
       _categories = Map.unmodifiable({
         for (final category in categories) category.id: category,
       }),
       _templates = Map.unmodifiable({
         for (final template in templates) template.id: template,
       }),
       _recurringRules = Map.unmodifiable({
         for (final rule in recurringRules) rule.id: rule,
       }),
       _budgets = Map.unmodifiable({
         for (final budget in budgets) budget.id: budget,
       }),
       _dayNotes = Map.unmodifiable({
         for (final note in dayNotes) note.id: note,
       }),
       _events = Map.unmodifiable({
         for (final event in events) event.id: event,
       }),
       _eventGuests = Map.unmodifiable({
         for (final guest in eventGuests) guest.id: guest,
       }),
       _attachments = Map.unmodifiable({
         for (final attachment in attachments) attachment.id: attachment,
       }),
       _installmentPlans = Map.unmodifiable({
         for (final plan in installmentPlans) plan.id: plan,
       }),
       _planByTransaction = Map.unmodifiable({
         for (final plan in installmentPlans)
           if (plan.deletedAt == null) plan.transactionId: plan,
       });

  final Map<String, Account> _accounts;
  final Map<String, Transaction> _transactions;
  final Map<String, AccountGroup> _accountGroups;
  final Map<String, Category> _categories;
  final Map<String, TransactionTemplate> _templates;
  final Map<String, RecurringRule> _recurringRules;
  final Map<String, InstallmentPlan> _installmentPlans;
  final Map<String, Budget> _budgets;
  final Map<String, DayNote> _dayNotes;
  final Map<String, Event> _events;
  final Map<String, EventGuest> _eventGuests;
  final Map<String, Attachment> _attachments;
  final Map<String, InstallmentPlan> _planByTransaction;
  final Map<String, HistoryEntry> _history;
  final Map<String, List<HistoryEntry>> _historyByTransaction;

  /// The signed-in member's private zone document (Story 6.1), or `null`
  /// while it does not exist.
  final PrivateZone? privateZone;

  /// The transfer sides of the signed-in member's private zone (Story 6.3),
  /// by transfer ID: which of their funds stands behind each `pf:` side of
  /// theirs. Only their own sides, so it shows nothing of anyone else.
  final Map<String, TransferSidePin> transferSides;

  /// The `category_id` as stored of each transaction, template and
  /// recurring rule whose category was deleted and replaced (Story 3.18,
  /// AD-27), by the ID of the entity. The entities of this snapshot carry
  /// the resolved category; the stored one shows in the edit history and
  /// in old versions. Empty for a snapshot not built by the `LedgerStore`.
  final Map<String, String> storedCategoryIds;

  /// The IDs of the transactions that have a `moved` tombstone in a zone
  /// the signed-in member reads (AD-22, Story 6.5), or a move waiting on
  /// this device. A transaction lives in the shared book or in its
  /// creator's private zone, and a move leaves a tombstone where it was, so
  /// for the creator a move of such an ID writes over a tombstone
  /// (`move_in`), and a move of any other ID creates its document.
  final Set<String> movedTransactionIds;

  /// Every account, one per ID.
  Iterable<Account> get accounts => _accounts.values;

  /// Every transaction, one per ID.
  Iterable<Transaction> get transactions => _transactions.values;

  /// Every account group, deleted ones included, one per ID.
  Iterable<AccountGroup> get accountGroups => _accountGroups.values;

  /// Every category, deleted ones included, one per ID.
  Iterable<Category> get categories => _categories.values;

  /// Every transaction template (Story 3.14), deleted ones included, one
  /// per ID.
  Iterable<TransactionTemplate> get templates => _templates.values;

  /// The transaction template with [id], or `null` when the snapshot does
  /// not have it.
  TransactionTemplate? template(String id) => _templates[id];

  /// Every recurring rule (Story 8.1), deleted ones included, one per ID.
  Iterable<RecurringRule> get recurringRules => _recurringRules.values;

  /// The recurring rule with [id], or `null` when the snapshot does not
  /// have it.
  RecurringRule? recurringRule(String id) => _recurringRules[id];

  /// Every budget (Story 10.1), deleted ones included, one per ID.
  Iterable<Budget> get budgets => _budgets.values;

  /// The budget with [id], or `null` when the snapshot does not have it.
  Budget? budget(String id) => _budgets[id];

  /// Every day note (Story 11.3), deleted ones included, one per ID.
  Iterable<DayNote> get dayNotes => _dayNotes.values;

  /// The day note with [id], or `null` when the snapshot does not have it.
  DayNote? dayNote(String id) => _dayNotes[id];

  /// Every event (Story 15.1), deleted ones included, one per ID.
  Iterable<Event> get events => _events.values;

  /// The event with [id], or `null` when the snapshot does not have it.
  Event? event(String id) => _events[id];

  /// Every event guest (Story 15.1), deleted ones included, one per ID.
  Iterable<EventGuest> get eventGuests => _eventGuests.values;

  /// Every receipt photo (Story 11.4), deleted ones included, one per ID.
  Iterable<Attachment> get attachments => _attachments.values;

  /// The attachment with [id], or `null` when the snapshot does not have it.
  Attachment? attachment(String id) => _attachments[id];

  /// The live photos of transaction [transactionId], oldest first.
  List<Attachment> attachmentsOf(String transactionId) =>
      _liveAttachments[transactionId] ?? const [];

  late final Map<String, List<Attachment>> _liveAttachments = _groupLive(
    _attachments.values,
  );

  static Map<String, List<Attachment>> _groupLive(
    Iterable<Attachment> attachments,
  ) {
    final grouped = <String, List<Attachment>>{};
    for (final attachment in attachments) {
      if (attachment.isDeleted) continue;
      (grouped[attachment.transactionId] ??= []).add(attachment);
    }
    for (final list in grouped.values) {
      list.sort((a, b) => a.id.compareTo(b.id));
    }
    return grouped;
  }

  /// Every installment plan (Story 7.3), deleted ones included, one per ID.
  Iterable<InstallmentPlan> get installmentPlans => _installmentPlans.values;

  /// The installment plan with [id], or `null` when the snapshot does not
  /// have it.
  InstallmentPlan? installmentPlan(String id) => _installmentPlans[id];

  /// The live (not deleted) installment plan of transaction
  /// [transactionId], or `null` when it has none.
  InstallmentPlan? planOfTransaction(String transactionId) =>
      _planByTransaction[transactionId];

  /// The account with [id], or `null` when the snapshot does not have it.
  Account? account(String id) => _accounts[id];

  /// The account group with [id], or `null` when the snapshot does not
  /// have it.
  AccountGroup? accountGroup(String id) => _accountGroups[id];

  /// The category with [id], or `null` when the snapshot does not have it.
  Category? category(String id) => _categories[id];

  /// The transaction with [id], or `null` when the snapshot does not have it.
  Transaction? transaction(String id) => _transactions[id];

  /// Every edit history entry (Story 3.12), one per ID.
  Iterable<HistoryEntry> get history => _history.values;

  /// The edit history entries of transaction [transactionId] itself (not
  /// those of its fee), in no particular order; see `transactionHistory`.
  List<HistoryEntry> historyOf(String transactionId) =>
      _historyByTransaction[transactionId] ?? const [];

  static Map<String, List<HistoryEntry>> _groupHistory(
    Iterable<HistoryEntry> history,
  ) {
    final grouped = <String, List<HistoryEntry>>{};
    for (final entry in {for (final e in history) e.id: e}.values) {
      grouped.putIfAbsent(entry.transactionId, () => []).add(entry);
    }
    return {
      for (final MapEntry(:key, :value) in grouped.entries)
        key: List.unmodifiable(value),
    };
  }
}

/// Whether a transaction shows in the book and reports (AD-11).
enum LedgerVisibility {
  /// It shows and counts.
  shown,

  /// It was deleted, or it is the fee of a deleted transfer.
  deleted,

  /// Its account was deleted (for a transfer: both of its accounts). It
  /// shows again when the account is restored.
  accountDeleted;

  /// Whether the transaction shows.
  bool get isShown => this == shown;
}

/// Whether [transaction] shows in the book and reports. With
/// [balanceContribution], the only place that decides it (AD-11).
///
/// In order:
///
/// 1. soft-deleted → [LedgerVisibility.deleted];
/// 2. the fee of a transfer that [snapshot] has as deleted →
///    [LedgerVisibility.deleted];
/// 3. income or expense whose account [snapshot] has as deleted →
///    [LedgerVisibility.accountDeleted];
/// 4. transfer whose two accounts [snapshot] has as deleted →
///    [LedgerVisibility.accountDeleted];
/// 5. otherwise [LedgerVisibility.shown].
///
/// An account the snapshot does not have, and a [PrivateFundOf] side, count
/// as in use, so data is never hidden silently. Hidden accounts and
/// "include in total" change nothing here.
LedgerVisibility ledgerVisibility(
  Transaction transaction,
  LedgerSnapshot snapshot,
) {
  if (transaction.deletedAt != null) return LedgerVisibility.deleted;
  if (transaction case Expense(:final feeOf?)) {
    if (snapshot.transaction(feeOf)?.deletedAt != null) {
      return LedgerVisibility.deleted;
    }
  }
  final accountDeleted = switch (transaction) {
    Income(:final account) ||
    Expense(:final account) => _isDeleted(account, snapshot),
    Transfer(:final from, :final to) =>
      _isDeleted(from, snapshot) && _isDeleted(to, snapshot),
  };
  return accountDeleted
      ? LedgerVisibility.accountDeleted
      : LedgerVisibility.shown;
}

/// What [transaction] adds to the balance of each side, by side (AD-11,
/// FR-7). Empty when the transaction is not shown ([ledgerVisibility]).
///
/// - income: `+amount` to its account;
/// - expense: `−amount` to its account (a negative expense adds);
/// - transfer: `−amount` to the source, `+toAmount` (or `+amount` when the
///   currencies match) to the destination. A fee is a separate expense of
///   the source, so it counts on its own.
///
/// The side of a debit card with a linked account counts on the linked
/// account instead, for every kind of transaction: a card has no balance of
/// its own. Two sides on the same key add up when their currencies match.
/// The side of a transfer to a deleted account still has its entry: it does
/// not show, and it is right again as soon as the account is restored.
Map<AccountRef, Money> balanceContribution(
  Transaction transaction,
  LedgerSnapshot snapshot,
) {
  if (!ledgerVisibility(transaction, snapshot).isShown) return const {};
  final result = <AccountRef, Money>{};

  void add(AccountRef side, Money money) {
    final key = _balanceKey(side, snapshot);
    final current = result[key];
    if (current == null) {
      result[key] = money;
    } else if (current.currency == money.currency) {
      result[key] = Money(current.minor + money.minor, money.currency);
    } else if (_currencyOf(key, snapshot) == money.currency) {
      // One Money cannot hold two currencies: keep the account's currency.
      result[key] = money;
    }
  }

  switch (transaction) {
    case Income(:final account, :final amount):
      add(account, amount);
    case Expense(:final account, :final amount):
      add(account, Money(-amount.minor, amount.currency));
    case Transfer(:final from, :final to, :final amount, :final toAmount):
      add(from, Money(-amount.minor, amount.currency));
      add(to, toAmount ?? amount);
  }
  return result;
}

bool _isDeleted(AccountRef side, LedgerSnapshot snapshot) => switch (side) {
  Owned(:final accountId) => snapshot.account(accountId)?.deletedAt != null,
  PrivateFundOf() => false,
};

/// The key [side] counts on: the linked account of a debit card, otherwise
/// [side] itself.
AccountRef _balanceKey(AccountRef side, LedgerSnapshot snapshot) {
  if (side case Owned(:final accountId)) {
    final account = snapshot.account(accountId);
    final linkedId = account?.linkedAccountId;
    if (account?.type == AccountType.debitCard && linkedId != null) {
      return AccountRef.owned(linkedId);
    }
  }
  return side;
}

String? _currencyOf(AccountRef key, LedgerSnapshot snapshot) => switch (key) {
  Owned(:final accountId) => snapshot.account(accountId)?.currency,
  PrivateFundOf() => null,
};
