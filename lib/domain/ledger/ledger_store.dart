import 'dart:async';

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// One ledger collection the sync reads (AD-21): the shared book of the
/// household, or the private zone of the signed-in membership (AD-3); and
/// the private zone document itself ([privateZone]).
enum LedgerChannel {
  /// `households/{hid}/accounts`.
  sharedAccounts,

  /// `households/{hid}/transactions`.
  sharedTransactions,

  /// `households/{hid}/private/{membershipId}/accounts`.
  privateAccounts,

  /// `households/{hid}/private/{membershipId}/transactions`.
  privateTransactions,

  /// `households/{hid}/private/{membershipId}/transfer_sides`.
  privateTransferSides,

  /// `households/{hid}/account_groups` (Story 3.4).
  sharedAccountGroups,

  /// `households/{hid}/private/{membershipId}/account_groups`: the groups of
  /// the member's private accounts (Story 24.19).
  privateAccountGroups,

  /// `households/{hid}/categories` (Story 3.6).
  sharedCategories,

  /// `households/{hid}/history`: the edit history of the shared book
  /// (Story 3.12).
  sharedHistory,

  /// `households/{hid}/private/{membershipId}/history`: the edit history of
  /// the private zone (Story 3.12).
  privateHistory,

  /// `households/{hid}/templates`: the transaction templates of the shared
  /// book (Story 3.14).
  sharedTemplates,

  /// `households/{hid}/installment_plans`: the installment plans of credit
  /// card expenses (Story 7.3).
  sharedInstallmentPlans,

  /// `households/{hid}/budgets`: the budgets of the household (Story 10.1).
  sharedBudgets,

  /// `households/{hid}/day_notes`: the day notes of the household (Story
  /// 11.3).
  sharedDayNotes,

  /// `households/{hid}/events`: the events (Đám tiệc) of the household (Story
  /// 15.1).
  sharedEvents,

  /// `households/{hid}/event_guests`: the guests of the events of the
  /// household (Story 15.1).
  sharedEventGuests,

  /// `households/{hid}/attachments`: the receipt photos of the shared book
  /// (Story 11.4).
  sharedAttachments,

  /// `households/{hid}/private/{membershipId}/attachments`: the receipt
  /// photos of the signed-in member's private zone (Story 11.4).
  privateAttachments,

  /// `households/{hid}/private/{membershipId}/templates`: the transaction
  /// templates that use a private fund of the signed-in member (Story 6.2).
  privateTemplates,

  /// `households/{hid}/recurring_rules`: the recurring rules of the shared
  /// book (Story 8.1).
  sharedRecurringRules,

  /// `households/{hid}/private/{membershipId}/recurring_rules`: the recurring
  /// rules that use a private fund of the signed-in member (Story 8.1).
  privateRecurringRules,

  /// `households/{hid}/private/{membershipId}`: the private zone document
  /// itself (Story 6.1), one document, not a collection. A missing document
  /// is a valid snapshot with no document.
  privateZone;

  /// Whether the channel is in the private zone.
  bool get isPrivate => switch (this) {
    sharedAccounts ||
    sharedTransactions ||
    sharedAccountGroups ||
    sharedCategories ||
    sharedHistory ||
    sharedTemplates ||
    sharedInstallmentPlans ||
    sharedBudgets ||
    sharedDayNotes ||
    sharedEvents ||
    sharedEventGuests ||
    sharedAttachments ||
    sharedRecurringRules => false,
    privateAccounts ||
    privateAccountGroups ||
    privateTransactions ||
    privateTransferSides ||
    privateHistory ||
    privateTemplates ||
    privateRecurringRules ||
    privateAttachments ||
    privateZone => true,
  };
}

/// The write protocol fields of one stored ledger document that the store
/// compares with its optimistic changes: `write_id` and `edited_at`.
@immutable
final class EntryStamp {
  /// Creates a stamp.
  const new(this.writeId, this.editedAt);

  /// The UUID v7 of the batch of the last write.
  final String writeId;

  /// The device time of the last write, UTC.
  final DateTime editedAt;

  @override
  bool operator ==(Object other) =>
      other is EntryStamp &&
      other.writeId == writeId &&
      other.editedAt == editedAt;

  @override
  int get hashCode => Object.hash(writeId, editedAt);

  @override
  String toString() => 'EntryStamp($writeId, $editedAt)';
}

/// What a [LedgerSource] has read so far: the entities as the signed-in
/// member sees them (the `pf:` alias already resolved, AD-4), with the
/// stamp of each, and how far each channel got.
@immutable
final class LedgerSourceState {
  /// Creates a state.
  new({
    Map<String, Account> accounts = const {},
    Map<String, Transaction> transactions = const {},
    Map<String, EntryStamp> accountStamps = const {},
    Map<String, EntryStamp> transactionStamps = const {},
    Map<String, AccountGroup> accountGroups = const {},
    Map<String, EntryStamp> accountGroupStamps = const {},
    Map<String, Category> categories = const {},
    Map<String, EntryStamp> categoryStamps = const {},
    Map<String, HistoryEntry> history = const {},
    Map<String, TransactionTemplate> templates = const {},
    Map<String, EntryStamp> templateStamps = const {},
    Map<String, RecurringRule> recurringRules = const {},
    Map<String, EntryStamp> recurringRuleStamps = const {},
    Map<String, InstallmentPlan> installmentPlans = const {},
    Map<String, EntryStamp> installmentPlanStamps = const {},
    Map<String, Budget> budgets = const {},
    Map<String, EntryStamp> budgetStamps = const {},
    Map<String, DayNote> dayNotes = const {},
    Map<String, EntryStamp> dayNoteStamps = const {},
    Map<String, Event> events = const {},
    Map<String, EntryStamp> eventStamps = const {},
    Map<String, EventGuest> eventGuests = const {},
    Map<String, EntryStamp> eventGuestStamps = const {},
    Map<String, Attachment> attachments = const {},
    Map<String, EntryStamp> attachmentStamps = const {},
    this.privateZone,
    this.privateZoneStamp,
    Map<String, TransferSidePin> transferSides = const {},
    Map<String, EntryStamp> transferSideStamps = const {},
    Set<String> movedTransactionIds = const {},
    Set<LedgerChannel> loadedChannels = const {},
    Set<LedgerChannel> serverSyncedChannels = const {},
  }) : accounts = Map.unmodifiable(accounts),
       transactions = Map.unmodifiable(transactions),
       accountStamps = Map.unmodifiable(accountStamps),
       transactionStamps = Map.unmodifiable(transactionStamps),
       accountGroups = Map.unmodifiable(accountGroups),
       accountGroupStamps = Map.unmodifiable(accountGroupStamps),
       categories = Map.unmodifiable(categories),
       categoryStamps = Map.unmodifiable(categoryStamps),
       history = Map.unmodifiable(history),
       templates = Map.unmodifiable(templates),
       templateStamps = Map.unmodifiable(templateStamps),
       recurringRules = Map.unmodifiable(recurringRules),
       recurringRuleStamps = Map.unmodifiable(recurringRuleStamps),
       installmentPlans = Map.unmodifiable(installmentPlans),
       installmentPlanStamps = Map.unmodifiable(installmentPlanStamps),
       budgets = Map.unmodifiable(budgets),
       budgetStamps = Map.unmodifiable(budgetStamps),
       dayNotes = Map.unmodifiable(dayNotes),
       dayNoteStamps = Map.unmodifiable(dayNoteStamps),
       events = Map.unmodifiable(events),
       eventStamps = Map.unmodifiable(eventStamps),
       eventGuests = Map.unmodifiable(eventGuests),
       eventGuestStamps = Map.unmodifiable(eventGuestStamps),
       attachments = Map.unmodifiable(attachments),
       attachmentStamps = Map.unmodifiable(attachmentStamps),
       transferSides = Map.unmodifiable(transferSides),
       transferSideStamps = Map.unmodifiable(transferSideStamps),
       movedTransactionIds = Set.unmodifiable(movedTransactionIds),
       loadedChannels = Set.unmodifiable(loadedChannels),
       serverSyncedChannels = Set.unmodifiable(serverSyncedChannels);

  /// A state with nothing read yet.
  static final LedgerSourceState empty = LedgerSourceState();

  /// Every account and fund, deleted ones included, by ID.
  final Map<String, Account> accounts;

  /// Every transaction, deleted ones included, by ID.
  final Map<String, Transaction> transactions;

  /// The stamp of each account in [accounts], by ID.
  final Map<String, EntryStamp> accountStamps;

  /// The stamp of each transaction in [transactions], by ID.
  final Map<String, EntryStamp> transactionStamps;

  /// Every account group, deleted ones included, by ID.
  final Map<String, AccountGroup> accountGroups;

  /// The stamp of each group in [accountGroups], by ID.
  final Map<String, EntryStamp> accountGroupStamps;

  /// Every category, deleted ones included, by ID.
  final Map<String, Category> categories;

  /// The stamp of each category in [categories], by ID.
  final Map<String, EntryStamp> categoryStamps;

  /// Every edit history entry of both zones, by entry ID (Story 3.12). An
  /// entry has no optimistic version: the Firestore cache holds the
  /// entries written on this device until the server has them.
  final Map<String, HistoryEntry> history;

  /// Every transaction template, deleted ones included, by ID (Story 3.14).
  final Map<String, TransactionTemplate> templates;

  /// The stamp of each template in [templates], by ID.
  final Map<String, EntryStamp> templateStamps;

  /// Every recurring rule, deleted ones included, by ID (Story 8.1).
  final Map<String, RecurringRule> recurringRules;

  /// The stamp of each rule in [recurringRules], by ID.
  final Map<String, EntryStamp> recurringRuleStamps;

  /// Every installment plan, deleted ones included, by ID (Story 7.3).
  final Map<String, InstallmentPlan> installmentPlans;

  /// The stamp of each plan in [installmentPlans], by ID.
  final Map<String, EntryStamp> installmentPlanStamps;

  /// Every budget, deleted ones included, by ID (Story 10.1).
  final Map<String, Budget> budgets;

  /// The stamp of each budget in [budgets], by ID.
  final Map<String, EntryStamp> budgetStamps;

  /// Every day note, deleted ones included, by ID (Story 11.3).
  final Map<String, DayNote> dayNotes;

  /// The stamp of each note in [dayNotes], by ID.
  final Map<String, EntryStamp> dayNoteStamps;

  /// Every event, deleted ones included, by ID (Story 15.1).
  final Map<String, Event> events;

  /// The stamp of each event in [events], by ID.
  final Map<String, EntryStamp> eventStamps;

  /// Every event guest, deleted ones included, by ID (Story 15.1).
  final Map<String, EventGuest> eventGuests;

  /// The stamp of each guest in [eventGuests], by ID.
  final Map<String, EntryStamp> eventGuestStamps;

  /// Every receipt photo of both zones, deleted ones included, by ID (Story
  /// 11.4).
  final Map<String, Attachment> attachments;

  /// The stamp of each photo in [attachments], by ID.
  final Map<String, EntryStamp> attachmentStamps;

  /// The private zone document of the signed-in membership (Story 6.1), or
  /// `null` when it does not exist.
  final PrivateZone? privateZone;

  /// The stamp of [privateZone], or `null` when there is none.
  final EntryStamp? privateZoneStamp;

  /// The transfer sides of the private zone of the signed-in membership
  /// (Story 6.3), by transfer ID. The transactions already have them
  /// resolved (AD-4).
  final Map<String, TransferSidePin> transferSides;

  /// The stamp of each side in [transferSides], by transfer ID.
  final Map<String, EntryStamp> transferSideStamps;

  /// The IDs of the transactions read as a `moved` tombstone (AD-22, Story
  /// 6.5) in a zone the signed-in member reads. The tombstones themselves
  /// are not in [transactions].
  final Set<String> movedTransactionIds;

  /// The channels that delivered their first load.
  final Set<LedgerChannel> loadedChannels;

  /// The channels that delivered a snapshot from the server.
  final Set<LedgerChannel> serverSyncedChannels;
}

/// Where a [LedgerStore] gets the synced ledger from: the sync of the data
/// adapter (AD-21), for one household and one signed-in membership.
abstract interface class LedgerSource {
  /// The current state first, then every change. Starts reading on the
  /// first listen; never fails.
  Stream<LedgerSourceState> watch();

  /// Stops every listener and timer. Never throws.
  Future<void> close();
}

/// A [LedgerSource] that can stop delivering rows for a while, for a long run
/// of writes on this device (an import, AD-25): the database hands every row
/// of a listener again at each write, so thousands of writes would cost the
/// square of their number.
abstract interface class PausableLedgerSource implements LedgerSource {
  /// Stops delivering transactions, their history, transfer sides and event
  /// guests; what was delivered stays. Never throws.
  void pause();

  /// Delivers again, starting with everything missed since [pause]. Never
  /// throws.
  void resume();
}

/// What the screens and reports read (AD-2): every account and transaction
/// of the household the signed-in member sees, with the changes written on
/// this device that the sync has not delivered yet.
@immutable
final class LedgerState {
  /// Creates a state.
  const new({required this.snapshot, required this.loaded});

  /// Every account, account group, category and transaction, deleted ones
  /// included, and every edit history entry.
  final LedgerSnapshot snapshot;

  /// Whether every channel delivered its first load. Before that the
  /// snapshot may still miss data (a screen shows a skeleton).
  final bool loaded;
}

/// The single in-memory ledger of one open household (AD-2, AD-21): the
/// synced ledger of a [LedgerSource] plus an optimistic layer of the
/// batches [LedgerWriter] applied on this device ([applyBatches]).
///
/// A move of a transaction between zones (`TransactionChange.move`, AD-22)
/// shows as an edit of its ID: its optimistic version is the moved
/// transaction, and the synced one of either zone gives way to it.
///
/// The optimistic version of a document goes away once:
///
/// - the synced document has the same `write_id`, or a later `edited_at`;
/// - its batch was refused (`confirmed` is an [Err]);
/// - its batch created the document, was taken (`confirmed` is [Ok]) and the
///   synced ledger has that ID (a second create of a deterministic ID keeps
///   the first one, AD-12).
final class LedgerStore {
  /// Creates the store of [_source] and starts reading it.
  new(this._source) {
    _subscription = _source.watch().listen(
      _onSource,
      onError: (Object _, StackTrace _) {},
    );
  }

  final LedgerSource _source;
  late final StreamSubscription<LedgerSourceState> _subscription;
  final StreamController<LedgerState> _changes =
      StreamController<LedgerState>.broadcast();
  final Map<String, _Overlay<Account>> _accountOverlays = {};
  final Map<String, _Overlay<Transaction>> _transactionOverlays = {};
  final Map<String, _Overlay<AccountGroup>> _groupOverlays = {};
  final Map<String, _Overlay<Category>> _categoryOverlays = {};
  final Map<String, _Overlay<TransactionTemplate>> _templateOverlays = {};
  final Map<String, _Overlay<RecurringRule>> _ruleOverlays = {};
  final Map<String, _Overlay<InstallmentPlan>> _planOverlays = {};
  final Map<String, _Overlay<Budget>> _budgetOverlays = {};
  final Map<String, _Overlay<DayNote>> _dayNoteOverlays = {};
  final Map<String, _Overlay<Event>> _eventOverlays = {};
  final Map<String, _Overlay<EventGuest>> _eventGuestOverlays = {};
  final Map<String, _Overlay<Attachment>> _attachmentOverlays = {};
  final Map<String, _Overlay<TransferSidePin>> _sideOverlays = {};
  _Overlay<PrivateZone>? _zoneOverlay;
  final List<_SyncWaiter> _waiters = [];
  LedgerSourceState _synced = LedgerSourceState.empty;
  int _holds = 0;
  bool _disposed = false;
  LedgerState _current = LedgerState(snapshot: LedgerSnapshot(), loaded: false);

  /// The ledger now.
  LedgerState get current => _current;

  /// Whether [dispose] was called.
  bool get isDisposed => _disposed;

  /// [current] first, then every change, until [dispose].
  Stream<LedgerState> watch() {
    late final StreamController<LedgerState> controller;
    StreamSubscription<LedgerState>? changes;
    controller = StreamController<LedgerState>(
      onListen: () {
        controller.add(_current);
        if (_disposed) {
          unawaited(controller.close());
          return;
        }
        changes = _changes.stream.listen(
          controller.add,
          onDone: controller.close,
        );
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  /// Shows the changes of [batches] at once, before the sync delivers them.
  /// [OptimisticLedgerWriter] calls it with every batch it wrote.
  void applyBatches(List<LedgerBatch> batches) {
    if (_disposed) return;
    for (final batch in batches) {
      for (final change in batch.changes) {
        switch (change) {
          case TransactionChange(:final after):
            _transactionOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case AccountChange(:final after):
            _accountOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case AccountGroupChange(:final after):
            _groupOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case CategoryChange(:final after):
            _categoryOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case TemplateChange(:final after):
            _templateOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case RecurringRuleChange(:final after):
            _ruleOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case InstallmentPlanChange(:final after):
            _planOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case BudgetChange(:final after):
            _budgetOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case AttachmentChange(:final after):
            _attachmentOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case DayNoteChange(:final after):
            _dayNoteOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case EventChange(:final after):
            _eventOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case EventGuestChange(:final after):
            _eventGuestOverlays[after.id] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case PrivateZoneChange(:final after):
            _zoneOverlay = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
          case PrivateGoldTypeChange():
            // Read through the gold type repository, not the store.
            break;
          case TransferSideChange(:final after):
            _sideOverlays[after.transactionId] = _Overlay(
              op: change.op,
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              value: after,
            );
        }
      }
      unawaited(
        batch.confirmed.then(
          (result) => _onConfirmed(batch, result),
          onError: (Object _) => _onConfirmed(
            batch,
            const Err<void, Failure>(SyncRejectedFailure()),
          ),
        ),
      );
    }
    _dropSettled();
    _publish();
  }

  /// Pauses a [PausableLedgerSource] during a long run of writes on this
  /// device; [applyBatches] still shows them. Returns what ends the hold:
  /// call it once the run is over (a second call does nothing). With several
  /// holds the source resumes at the end of the last one.
  void Function() holdSource() {
    final source = _source;
    if (source is! PausableLedgerSource) return () {};
    if (_holds++ == 0) source.pause();
    var released = false;
    return () {
      if (released) return;
      released = true;
      if (--_holds == 0 && !_disposed) source.resume();
    };
  }

  /// Completes with `true` once every channel in [channels] delivered a
  /// snapshot from the server, or with `false` when the store is disposed
  /// first.
  Future<bool> serverSynced(Set<LedgerChannel> channels) {
    if (_disposed) return Future.value(false);
    if (_synced.serverSyncedChannels.containsAll(channels)) {
      return Future.value(true);
    }
    final waiter = _SyncWaiter(channels);
    _waiters.add(waiter);
    return waiter.done.future;
  }

  /// Stops the source (every listener and timer), ends [watch] and answers
  /// `false` to every [serverSynced] still waiting. Never throws.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    // The source first, before any await: no listener may act once the
    // store is gone (for example save a mark while the cache is cleared).
    Future<void> sourceClosed;
    try {
      sourceClosed = _source.close();
    } on Object {
      sourceClosed = Future.value();
    }
    for (final waiter in _waiters) {
      waiter.done.complete(false);
    }
    _waiters.clear();
    try {
      await _subscription.cancel();
      await sourceClosed;
    } on Object {
      // Never throws by contract.
    }
    await _changes.close();
  }

  void _onSource(LedgerSourceState state) {
    if (_disposed) return;
    _synced = state;
    _dropSettled();
    _publish();
    _waiters.removeWhere((waiter) {
      if (!state.serverSyncedChannels.containsAll(waiter.channels)) {
        return false;
      }
      waiter.done.complete(true);
      return true;
    });
  }

  void _onConfirmed(LedgerBatch batch, Result<void, Failure> result) {
    if (_disposed) return;
    var changed = false;
    for (final change in batch.changes) {
      if (change is PrivateZoneChange) {
        final overlay = _zoneOverlay;
        if (overlay == null || overlay.writeId != batch.writeId) continue;
        if (result is Err) {
          _zoneOverlay = null;
          changed = true;
        } else {
          overlay.confirmedOk = true;
        }
        continue;
      }
      final overlays = switch (change) {
        TransactionChange() => _transactionOverlays,
        AccountChange() => _accountOverlays,
        AccountGroupChange() => _groupOverlays,
        CategoryChange() => _categoryOverlays,
        TemplateChange() => _templateOverlays,
        RecurringRuleChange() => _ruleOverlays,
        InstallmentPlanChange() => _planOverlays,
        BudgetChange() => _budgetOverlays,
        DayNoteChange() => _dayNoteOverlays,
        EventChange() => _eventOverlays,
        EventGuestChange() => _eventGuestOverlays,
        AttachmentChange() => _attachmentOverlays,
        TransferSideChange() => _sideOverlays,
        PrivateZoneChange() => <String, _Overlay<Object>>{},
        PrivateGoldTypeChange() => <String, _Overlay<Object>>{},
      };
      final overlay = overlays[change.id];
      if (overlay == null || overlay.writeId != batch.writeId) continue;
      if (result is Err) {
        overlays.remove(change.id);
        changed = true;
      } else {
        overlay.confirmedOk = true;
      }
    }
    final dropped = _dropSettled();
    if (changed || dropped) _publish();
  }

  /// Drops every overlay the synced ledger made useless; returns whether
  /// it dropped any.
  bool _dropSettled() {
    bool settled<T>(_Overlay<T> overlay, EntryStamp? stamp, bool present) =>
        (stamp != null &&
            (stamp.writeId == overlay.writeId ||
                stamp.editedAt.isAfter(overlay.editedAt))) ||
        (overlay.confirmedOk && overlay.op == WriteOp.create && present);

    int count() =>
        _accountOverlays.length +
        _transactionOverlays.length +
        _groupOverlays.length +
        _categoryOverlays.length +
        _templateOverlays.length +
        _ruleOverlays.length +
        _planOverlays.length +
        _budgetOverlays.length +
        _dayNoteOverlays.length +
        _eventOverlays.length +
        _eventGuestOverlays.length +
        _attachmentOverlays.length +
        _sideOverlays.length +
        (_zoneOverlay == null ? 0 : 1);
    final before = count();
    _accountOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.accountStamps[id],
        _synced.accounts.containsKey(id),
      ),
    );
    _transactionOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.transactionStamps[id],
        _synced.transactions.containsKey(id),
      ),
    );
    _groupOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.accountGroupStamps[id],
        _synced.accountGroups.containsKey(id),
      ),
    );
    _categoryOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.categoryStamps[id],
        _synced.categories.containsKey(id),
      ),
    );
    _templateOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.templateStamps[id],
        _synced.templates.containsKey(id),
      ),
    );
    _ruleOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.recurringRuleStamps[id],
        _synced.recurringRules.containsKey(id),
      ),
    );
    _planOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.installmentPlanStamps[id],
        _synced.installmentPlans.containsKey(id),
      ),
    );
    _budgetOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.budgetStamps[id],
        _synced.budgets.containsKey(id),
      ),
    );
    _attachmentOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.attachmentStamps[id],
        _synced.attachments.containsKey(id),
      ),
    );
    _dayNoteOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.dayNoteStamps[id],
        _synced.dayNotes.containsKey(id),
      ),
    );
    _eventOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.eventStamps[id],
        _synced.events.containsKey(id),
      ),
    );
    _eventGuestOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.eventGuestStamps[id],
        _synced.eventGuests.containsKey(id),
      ),
    );
    _sideOverlays.removeWhere(
      (id, overlay) => settled(
        overlay,
        _synced.transferSideStamps[id],
        _synced.transferSides.containsKey(id),
      ),
    );
    final zone = _zoneOverlay;
    if (zone != null &&
        settled(zone, _synced.privateZoneStamp, _synced.privateZone != null)) {
      _zoneOverlay = null;
    }
    return count() != before;
  }

  void _publish() {
    if (_disposed) return;
    final accounts = <String, Account>{
      ..._synced.accounts,
      for (final MapEntry(:key, :value) in _accountOverlays.entries)
        key: value.value,
    };
    final transactions = <String, Transaction>{
      ..._synced.transactions,
      for (final MapEntry(:key, :value) in _transactionOverlays.entries)
        key: value.value,
    };
    // The incomes and expenses of an account deleted for good are gone from
    // the server; this device may still hold them, as a hard delete does not
    // reach a listener that starts from its mark. Dropping them lets the
    // same file be imported again, and keeps their history, photos and
    // plans out of the exports.
    final purged = {
      for (final account in accounts.values)
        if (account.purgedAt != null) account.id,
    };
    final erased = <String>{
      if (purged.isNotEmpty)
        for (final transaction in transactions.values)
          if (switch (transaction) {
            Income(account: Owned(:final accountId)) ||
            Expense(
              account: Owned(:final accountId),
            ) => purged.contains(accountId),
            Income() || Expense() || Transfer() => false,
          })
            transaction.id,
    };
    transactions.removeWhere((id, _) => erased.contains(id));
    final groups = <String, AccountGroup>{
      ..._synced.accountGroups,
      for (final MapEntry(:key, :value) in _groupOverlays.entries)
        key: value.value,
    };
    final categories = <String, Category>{
      ..._synced.categories,
      for (final MapEntry(:key, :value) in _categoryOverlays.entries)
        key: value.value,
    };
    final templates = <String, TransactionTemplate>{
      ..._synced.templates,
      for (final MapEntry(:key, :value) in _templateOverlays.entries)
        key: value.value,
    };
    final rules = <String, RecurringRule>{
      ..._synced.recurringRules,
      for (final MapEntry(:key, :value) in _ruleOverlays.entries)
        key: value.value,
    };
    final plans = <String, InstallmentPlan>{
      ..._synced.installmentPlans,
      for (final MapEntry(:key, :value) in _planOverlays.entries)
        key: value.value,
    };
    final budgets = <String, Budget>{
      ..._synced.budgets,
      for (final MapEntry(:key, :value) in _budgetOverlays.entries)
        key: value.value,
    };
    final dayNotes = <String, DayNote>{
      ..._synced.dayNotes,
      for (final MapEntry(:key, :value) in _dayNoteOverlays.entries)
        key: value.value,
    };
    final events = <String, Event>{
      ..._synced.events,
      for (final MapEntry(:key, :value) in _eventOverlays.entries)
        key: value.value,
    };
    final eventGuests = <String, EventGuest>{
      ..._synced.eventGuests,
      for (final MapEntry(:key, :value) in _eventGuestOverlays.entries)
        key: value.value,
    };
    final attachments = <String, Attachment>{
      ..._synced.attachments,
      for (final MapEntry(:key, :value) in _attachmentOverlays.entries)
        key: value.value,
    };
    final sides = <String, TransferSidePin>{..._synced.transferSides};
    for (final MapEntry(key: id, value: overlay) in _sideOverlays.entries) {
      final pin = overlay.value;
      sides[id] = pin;
      if (transactions[id] case final Transfer transfer) {
        transactions[id] = _pinned(transfer, pin, _synced.transferSides[id]);
      }
    }
    // A deleted category hands its transactions to the category its
    // `replaced_by` names (Story 3.18, AD-27): every `category_id` is
    // resolved here, once, and the stored one is kept for the edit history.
    final storedCategoryIds = _resolveCategories(
      categories,
      transactions,
      templates,
      rules,
    );
    _current = LedgerState(
      snapshot: LedgerSnapshot(
        accounts: accounts.values,
        transactions: transactions.values,
        accountGroups: groups.values,
        categories: categories.values,
        history: erased.isEmpty
            ? _synced.history.values
            : _synced.history.values.where(
                (entry) => !erased.contains(entry.transactionId),
              ),
        templates: templates.values,
        recurringRules: rules.values,
        storedCategoryIds: storedCategoryIds,
        installmentPlans: plans.values.where(
          (plan) => !erased.contains(plan.transactionId),
        ),
        budgets: budgets.values,
        dayNotes: dayNotes.values,
        events: events.values,
        eventGuests: eventGuests.values,
        attachments: attachments.values.where(
          (attachment) => !erased.contains(attachment.transactionId),
        ),
        privateZone: _zoneOverlay?.value ?? _synced.privateZone,
        transferSides: sides,
        // A move waiting on this device leaves a tombstone where the
        // transaction was (AD-22).
        movedTransactionIds: {
          ..._synced.movedTransactionIds,
          for (final MapEntry(:key, :value) in _transactionOverlays.entries)
            if (value.op == WriteOp.moveIn) key,
        },
      ),
      loaded: _synced.loadedChannels.containsAll(LedgerChannel.values),
    );
    _changes.add(_current);
  }
}

/// Resolves the `category_id` of every transaction (the trash and fees
/// included), template and recurring rule in place to the category that
/// stands for it now ([effectiveCategoryId]). Returns the stored ID of each
/// one that changed, by the ID of the entity.
Map<String, String> _resolveCategories(
  Map<String, Category> categories,
  Map<String, Transaction> transactions,
  Map<String, TransactionTemplate> templates,
  Map<String, RecurringRule> rules,
) {
  final replaced = categories.values.any(
    (category) => category.deletedAt != null && category.replacedBy != null,
  );
  if (!replaced) return const {};
  final stored = <String, String>{};
  String? resolve(String id, String? categoryId) {
    if (categoryId == null) return null;
    final effective = effectiveCategoryId(categoryId, categories);
    if (effective == categoryId) return categoryId;
    stored[id] = categoryId;
    return effective;
  }

  for (final MapEntry(:key, :value) in transactions.entries.toList()) {
    transactions[key] = switch (value) {
      final Income income => income.copyWith(
        categoryId: resolve(key, income.categoryId)!,
      ),
      final Expense expense => expense.copyWith(
        categoryId: resolve(key, expense.categoryId)!,
      ),
      Transfer() => value,
    };
  }
  for (final MapEntry(:key, :value) in templates.entries.toList()) {
    final categoryId = resolve(key, value.categoryId);
    if (categoryId != value.categoryId) {
      templates[key] = value.copyWith(categoryId: categoryId);
    }
  }
  for (final MapEntry(:key, :value) in rules.entries.toList()) {
    final categoryId = resolve(key, value.categoryId);
    if (categoryId != value.categoryId) {
      rules[key] = value.copyWith(categoryId: categoryId);
    }
  }
  return stored;
}

/// [transfer] with side [FundSide] of [pin] on its fund (AD-4), as the
/// sync will read it once the pin is on the server: for the destination,
/// with what the fund receives when [pin] says so; an amount that came
/// from the side [synced] replaced first.
Transfer _pinned(
  Transfer transfer,
  TransferSidePin pin,
  TransferSidePin? synced,
) {
  final fund = AccountRef.owned(pin.fundId);
  if (pin.side == FundSide.source) return transfer.copyWith(from: fund);
  final fromSide =
      synced?.toAmount != null &&
      transfer.toAmount == synced?.toAmount &&
      transfer.toFxToMain == synced?.toFxToMain;
  final toAmount = pin.toAmount;
  return transfer.copyWith(
    to: fund,
    toAmount: toAmount ?? (fromSide ? null : transfer.toAmount),
    toFxToMain: toAmount != null
        ? pin.toFxToMain
        : (fromSide ? null : transfer.toFxToMain),
  );
}

/// The optimistic version of one document, from a batch written on this
/// device.
final class _Overlay<T> {
  new({
    required this.op,
    required this.writeId,
    required this.editedAt,
    required this.value,
  });

  final WriteOp op;
  final String writeId;
  final DateTime editedAt;
  final T value;

  /// Whether the server took the batch.
  bool confirmedOk = false;
}

final class _SyncWaiter {
  new(this.channels);

  final Set<LedgerChannel> channels;
  final Completer<bool> done = Completer<bool>();
}

/// The [LedgerWriter] the app uses: writes through [_inner], then shows
/// every batch in [_store] at once ([LedgerStore.applyBatches]), so a write
/// made offline shows in the book right away (AD-21).
final class OptimisticLedgerWriter implements LedgerWriter {
  /// Creates the writer that writes through [_inner] and shows the batches
  /// in [_store].
  const new(this._inner, this._store);

  final LedgerWriter _inner;
  final LedgerStore _store;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    final result = await _inner.write(operations);
    if (result case Ok(:final value)) _store.applyBatches(value);
    return result;
  }
}
