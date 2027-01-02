// The sync core shared by the Firestore and memory ledger sources (AD-4,
// AD-21). No SDK import here: the memory adapter uses it too.

import 'dart:async';

import 'package:meta/meta.dart';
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
import 'package:our_money/data/firestore/ledger_writer/transfer_side_dto.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/services/error_reporter.dart';

/// The collection a [LedgerChannel] reads; for [LedgerChannel.privateZone],
/// the collection of the zone document (`private`).
String channelCollection(LedgerChannel channel) => switch (channel) {
  LedgerChannel.sharedAccounts ||
  LedgerChannel.privateAccounts => accountsCollection,
  LedgerChannel.sharedTransactions ||
  LedgerChannel.privateTransactions => transactionsCollection,
  LedgerChannel.privateTransferSides => transferSidesCollection,
  LedgerChannel.sharedAccountGroups ||
  LedgerChannel.privateAccountGroups => accountGroupsCollection,
  LedgerChannel.sharedCategories => categoriesCollection,
  LedgerChannel.sharedTemplates ||
  LedgerChannel.privateTemplates => templatesCollection,
  LedgerChannel.sharedRecurringRules ||
  LedgerChannel.privateRecurringRules => recurringRulesCollection,
  LedgerChannel.sharedInstallmentPlans => installmentPlansCollection,
  LedgerChannel.sharedBudgets => budgetsCollection,
  LedgerChannel.sharedDayNotes => dayNotesCollection,
  LedgerChannel.sharedEvents => eventsCollection,
  LedgerChannel.sharedEventGuests => eventGuestsCollection,
  LedgerChannel.sharedAttachments ||
  LedgerChannel.privateAttachments => attachmentsCollection,
  LedgerChannel.sharedHistory ||
  LedgerChannel.privateHistory => historyCollection,
  LedgerChannel.privateZone => privateCollection,
};

/// The collection path of [channel] in [scope], from the database root;
/// for [LedgerChannel.privateZone], the path of the zone document itself
/// (`households/{hid}/private/{membershipId}`).
String channelPath(LedgerScope scope, LedgerChannel channel) {
  final zone = channel.isPrivate ? scope.membershipId : null;
  if (channel == LedgerChannel.privateZone) {
    return ledgerZonePath(scope.householdId, zone);
  }
  return '${ledgerZonePath(scope.householdId, zone)}/'
      '${channelCollection(channel)}';
}

/// Fixed `reason` of every [LedgerReadError] report.
const String ledgerReadErrorReason = 'ledger document unreadable';

/// Reported once per ledger document the sync cannot read. Holds only the
/// [collection] name: never the document ID or content (AD-15).
@immutable
final class LedgerReadError implements Exception {
  /// Creates the report for a document of [collection].
  const new(this.collection);

  /// `accounts`, `transactions`, `transfer_sides`, `account_groups`,
  /// `categories`, `history`, `templates`, `installment_plans` or `private`
  /// (the zone document).
  final String collection;

  @override
  String toString() => 'LedgerReadError($collection)';
}

/// One ledger document as a channel delivered it.
@immutable
final class RawLedgerDoc {
  /// Creates the document [id] with [data].
  const new(this.id, this.data, {this.serverMicros});

  /// The document ID.
  final String id;

  /// The fields, moments as UTC `DateTime`s.
  final Map<String, Object?> data;

  /// `server_updated_at` in microseconds since the epoch, exact; `null`
  /// while the write is still on its way to the server.
  final int? serverMicros;
}

/// What one channel delivered at once.
@immutable
final class ChannelSnapshot {
  /// Creates a snapshot of [docs].
  const new(
    this.docs, {
    this.fromCache = false,
    this.hasPendingWrites = false,
    this.replaceAll = false,
    this.base = false,
  });

  /// The documents: every document of a listener snapshot, or of a full
  /// read.
  final List<RawLedgerDoc> docs;

  /// Whether the documents came from the cache and not from the server.
  final bool fromCache;

  /// Whether the documents include writes not yet on the server.
  final bool hasPendingWrites;

  /// Whether [docs] is the whole channel (a full read from the server),
  /// replacing what the channel had.
  final bool replaceAll;

  /// Whether [docs] is the base read from the cache before the listener:
  /// it fills the channel but is not its first load.
  final bool base;
}

/// The pure Dart core of a ledger source (AD-21), for one [LedgerScope]:
///
/// - takes each channel's snapshots ([apply]), skipping a document it has
///   at the same `(id, server_updated_at)`;
/// - keeps each channel's mark: the highest `server_updated_at` of a
///   snapshot neither from the cache nor with pending writes, never going
///   back;
/// - turns the documents into entities (AD-4): accounts of the shared book
///   are [SharedVisibility], those of the private zone
///   `PrivateVisibility(me)`; a shared-book side `pf:me` is the fund of
///   `transfer_sides/{txId}` when that is known, `PrivateFundOf(me)` until
///   then, with what the fund receives when the side of a destination
///   says so (Story 6.3); any other `pf:{m}` is `PrivateFundOf(m)`; the
///   `before` and `after` of an edit history entry are read the same way
///   as the transactions of its zone (an entry whose `after` cannot be
///   read is left out; a `before` that cannot be read is `null`);
/// - keeps the transfer sides of the private zone as they are stored
///   ([LedgerSourceState.transferSides], Story 6.3);
/// - merges the templates of the shared book and of the private zone into
///   one map by ID (a template lives in one zone only, Story 6.2);
/// - leaves out, without a report, the `moved: true` tombstone a
///   transaction leaves in the zone it moved out of (AD-22, Story 6.5), as
///   a document that is gone, and keeps its ID in
///   [LedgerSourceState.movedTransactionIds]; when both zones hold a live
///   transaction of one ID (a move half delivered), the live one wins;
/// - sends a [LedgerSourceState] on [states] whenever something changed.
///
/// A document it cannot read is left out and reported once to [reporter]
/// with its collection name only.
final class LedgerFeed {
  /// Creates the feed of [scope].
  new(this.scope, {this.reporter});

  /// Whose ledger this is.
  final LedgerScope scope;

  /// Receives a [LedgerReadError] once per unreadable document.
  final ErrorReporter? reporter;

  final Map<LedgerChannel, Map<String, RawLedgerDoc>> _docs = {
    for (final channel in LedgerChannel.values) channel: {},
  };

  /// The version from the server of each document held as a pending write,
  /// to show again when the server refuses that write.
  final Map<LedgerChannel, Map<String, RawLedgerDoc>> _beforePending = {
    for (final channel in LedgerChannel.values) channel: {},
  };
  final Map<LedgerChannel, int> _marks = {};
  final Set<LedgerChannel> _loaded = {};
  final Set<LedgerChannel> _serverSynced = {};
  final Set<String> _reported = {};

  final Map<String, Account> _accounts = {};
  final Map<String, EntryStamp> _accountStamps = {};
  final Map<String, TransactionDto> _sharedDtos = {};
  final Map<String, Transaction> _sharedTransactions = {};
  final Map<String, Transaction> _privateTransactions = {};
  final Map<String, EntryStamp> _sharedStamps = {};
  final Map<String, EntryStamp> _privateStamps = {};
  final Set<String> _sharedMoved = {};
  final Set<String> _privateMoved = {};
  final Map<String, TransferSideDto> _sides = {};
  final Map<String, AccountGroup> _groups = {};
  final Map<String, AccountGroup> _privateGroups = {};
  final Map<String, EntryStamp> _privateGroupStamps = {};
  final Map<String, EntryStamp> _groupStamps = {};
  final Map<String, Category> _categories = {};
  final Map<String, EntryStamp> _categoryStamps = {};
  final Map<String, TransactionTemplate> _templates = {};
  final Map<String, EntryStamp> _templateStamps = {};
  final Map<String, TransactionTemplate> _privateTemplates = {};
  final Map<String, InstallmentPlan> _plans = {};
  final Map<String, EntryStamp> _planStamps = {};
  final Map<String, Budget> _budgets = {};
  final Map<String, EntryStamp> _budgetStamps = {};
  final Map<String, DayNote> _dayNotes = {};
  final Map<String, EntryStamp> _dayNoteStamps = {};
  final Map<String, Event> _events = {};
  final Map<String, EntryStamp> _eventStamps = {};
  final Map<String, EventGuest> _eventGuests = {};
  final Map<String, EntryStamp> _eventGuestStamps = {};
  final Map<String, Attachment> _attachments = {};
  final Map<String, EntryStamp> _attachmentStamps = {};
  final Map<String, EntryStamp> _privateTemplateStamps = {};
  final Map<String, RecurringRule> _rules = {};
  final Map<String, EntryStamp> _ruleStamps = {};
  final Map<String, RecurringRule> _privateRules = {};
  final Map<String, EntryStamp> _privateRuleStamps = {};
  final Map<String, HistoryDto> _sharedHistoryDtos = {};
  final Map<String, HistoryEntry> _sharedHistory = {};
  final Map<String, HistoryEntry> _privateHistory = {};
  PrivateZone? _zone;
  EntryStamp? _zoneStamp;

  final StreamController<LedgerSourceState> _states =
      StreamController<LedgerSourceState>.broadcast();
  LedgerSourceState _state = LedgerSourceState.empty;
  bool _closed = false;

  /// The state now.
  LedgerSourceState get state => _state;

  /// Every new state.
  Stream<LedgerSourceState> get states => _states.stream;

  /// [state] first, then every new state.
  Stream<LedgerSourceState> watch() {
    late final StreamController<LedgerSourceState> controller;
    StreamSubscription<LedgerSourceState>? changes;
    controller = StreamController<LedgerSourceState>(
      onListen: () {
        controller.add(_state);
        if (_closed) {
          unawaited(controller.close());
          return;
        }
        changes = _states.stream.listen(
          controller.add,
          onDone: controller.close,
        );
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  /// The mark of [channel] in microseconds; 0 before any.
  int mark(LedgerChannel channel) => _marks[channel] ?? 0;

  /// Starts [channel] from [micros], a mark saved earlier. Never lowers the
  /// mark.
  void startFrom(LedgerChannel channel, int micros) {
    if (micros > mark(channel)) _marks[channel] = micros;
  }

  /// How many documents [channel] holds, unreadable ones included.
  int count(LedgerChannel channel) => _docs[channel]!.length;

  /// Whether [channel] delivered a snapshot from the server.
  bool isServerSynced(LedgerChannel channel) => _serverSynced.contains(channel);

  /// Takes [snapshot] of [channel]; returns whether the state changed.
  bool apply(LedgerChannel channel, ChannelSnapshot snapshot) {
    if (_closed) return false;
    final docs = _docs[channel]!;
    var changed = false;
    if (snapshot.replaceAll) {
      changed =
          _replace(
            channel,
            snapshot.docs,
            // A document listener's snapshot is the document as it is now.
            exact: channel == LedgerChannel.privateZone,
          ) ||
          changed;
    } else {
      for (final doc in snapshot.docs) {
        final known = docs[doc.id];
        if (known != null && _sameVersion(known, doc)) continue;
        if (doc.serverMicros != null) {
          _beforePending[channel]!.remove(doc.id);
        } else if (known?.serverMicros != null) {
          _beforePending[channel]![doc.id] = known!;
        }
        docs[doc.id] = doc;
        _read(channel, doc);
        changed = true;
      }
    }
    if (!snapshot.base && _loaded.add(channel)) changed = true;
    if (!snapshot.fromCache && !snapshot.hasPendingWrites) {
      // A full read from the server never has the device's pending
      // writes; a listener snapshot does.
      if (!snapshot.replaceAll) {
        changed = _dropRolledBack(channel, snapshot.docs) || changed;
      }
      if (_serverSynced.add(channel)) changed = true;
      var highest = mark(channel);
      for (final doc in snapshot.docs) {
        final micros = doc.serverMicros;
        if (micros != null && micros > highest) highest = micros;
      }
      _marks[channel] = highest;
    }
    if (changed) _publish();
    return changed;
  }

  /// Rolls back every document of [channel] still held as a pending write that
  /// [docs], a whole listener snapshot from the server without pending
  /// writes (whose results include the device's pending writes), no longer
  /// has: the server refused that write and the SDK
  /// rolled it back (Story 3.12: a refused edit leaves no edit history
  /// entry of its own). The version from before the write is held again; it
  /// is too old for a listener that starts at the mark, so [docs] does not
  /// have it. A document with no such version was refused when created, and
  /// goes.
  bool _dropRolledBack(LedgerChannel channel, List<RawLedgerDoc> docs) {
    final held = _docs[channel]!;
    final present = {for (final doc in docs) doc.id};
    final gone = [
      for (final MapEntry(:key, :value) in held.entries)
        if (value.serverMicros == null && !present.contains(key)) key,
    ];
    for (final id in gone) {
      if (_beforePending[channel]!.remove(id) case final before?) {
        held[id] = before;
        _read(channel, before);
      } else {
        held.remove(id);
        _forget(channel, id);
      }
    }
    return gone.isNotEmpty;
  }

  /// Stops sending states.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _states.close();
  }

  /// Replaces the documents of [channel] with [docs], a full read from the
  /// server, keeping what is newer than it: a pending write, a version with
  /// a later `server_updated_at`, and a document missing from the read but
  /// written after the newest one in it. When [exact] ([docs] is a document
  /// listener's snapshot, pending writes included), nothing is kept.
  bool _replace(
    LedgerChannel channel,
    List<RawLedgerDoc> docs, {
    bool exact = false,
  }) {
    final current = _docs[channel]!;
    var newest = 0;
    for (final doc in docs) {
      final micros = doc.serverMicros;
      if (micros != null && micros > newest) newest = micros;
    }
    var changed = false;
    final incoming = {for (final doc in docs) doc.id: doc};
    for (final id in current.keys.toList()) {
      if (incoming.containsKey(id)) continue;
      final micros = current[id]!.serverMicros;
      if (!exact && (micros == null || micros > newest)) continue;
      current.remove(id);
      _forget(channel, id);
      changed = true;
    }
    for (final doc in docs) {
      final known = current[doc.id];
      if (known != null) {
        if (_sameVersion(known, doc)) continue;
        final knownMicros = known.serverMicros;
        final micros = doc.serverMicros;
        if (!exact) {
          if (knownMicros == null) continue;
          if (micros != null && knownMicros > micros) continue;
        }
      }
      current[doc.id] = doc;
      _read(channel, doc);
      changed = true;
    }
    return changed;
  }

  /// Whether [a] and [b] are the same version: the same
  /// `server_updated_at`, or both pending with the same `write_id`.
  static bool _sameVersion(RawLedgerDoc a, RawLedgerDoc b) =>
      a.serverMicros == b.serverMicros &&
      (a.serverMicros != null ||
          a.data[LedgerFields.writeId] == b.data[LedgerFields.writeId]);

  /// Turns [doc] of [channel] into its entity.
  void _read(LedgerChannel channel, RawLedgerDoc doc) {
    final id = doc.id;
    final data = doc.data;
    final sameId = data[LedgerFields.id] == id;
    switch (channel) {
      case LedgerChannel.sharedAccounts || LedgerChannel.privateAccounts:
        final dto = sameId ? AccountDto.fromMap(data) : null;
        if (dto case Ok(value: final account)) {
          _accounts[id] = account.toAccount(
            channel.isPrivate
                ? AccountVisibility.private(scope.membershipId)
                : const AccountVisibility.shared(),
          );
          _accountStamps[id] = EntryStamp(
            account.stamp.writeId,
            account.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedTransactions:
        if (sameId && data[LedgerFields.moved] == true) {
          _forget(channel, id);
          _sharedMoved.add(id);
          return;
        }
        _sharedMoved.remove(id);
        final dto = sameId ? TransactionDto.fromMap(data) : null;
        if (dto case Ok(:final value)) {
          _sharedDtos[id] = value;
          _resolveShared(id);
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.privateTransactions:
        if (sameId && data[LedgerFields.moved] == true) {
          _forget(channel, id);
          _privateMoved.add(id);
          return;
        }
        _privateMoved.remove(id);
        final dto = sameId ? TransactionDto.fromMap(data) : null;
        if (dto case Ok(value: final stored)) {
          // A private zone holds real account IDs only, never an alias.
          final transaction = stored.toTransaction(AccountRef.owned);
          if (transaction case Ok(:final value)) {
            _privateTransactions[id] = value;
            _privateStamps[id] = EntryStamp(
              stored.stamp.writeId,
              stored.stamp.editedAt,
            );
            return;
          }
        }
        _forget(channel, id);
        _report(channel, id);
      case LedgerChannel.privateTransferSides:
        final dto = sameId ? TransferSideDto.fromMap(data) : null;
        if (dto case Ok(:final value)) {
          _sides[id] = value;
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
        // A side that comes after its transfer resolves it again.
        if (_sharedDtos.containsKey(id)) _resolveShared(id);
        _resolveSharedHistoryOf(id);
      case LedgerChannel.sharedAccountGroups:
        final dto = sameId ? AccountGroupDto.fromMap(data) : null;
        if (dto case Ok(value: final group)) {
          _groups[id] = group.toGroup();
          _groupStamps[id] = EntryStamp(
            group.stamp.writeId,
            group.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.privateAccountGroups:
        final dto = sameId ? AccountGroupDto.fromMap(data) : null;
        if (dto case Ok(value: final group)) {
          _privateGroups[id] = group.toGroup(
            visibility: AccountVisibility.private(scope.membershipId),
          );
          _privateGroupStamps[id] = EntryStamp(
            group.stamp.writeId,
            group.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedCategories:
        final dto = sameId ? CategoryDto.fromMap(data) : null;
        if (dto case Ok(value: final category)) {
          _categories[id] = category.toCategory();
          _categoryStamps[id] = EntryStamp(
            category.stamp.writeId,
            category.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedHistory:
        final dto = sameId ? HistoryDto.fromMap(data) : null;
        if (dto case Ok(:final value)) {
          _sharedHistoryDtos[id] = value;
          _resolveSharedHistory(id);
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.privateHistory:
        final dto = sameId ? HistoryDto.fromMap(data) : null;
        // A private zone holds real account IDs only, never an alias.
        final entry = switch (dto) {
          Ok(:final value) => value.toEntry(AccountRef.owned),
          _ => null,
        };
        if (entry case Ok(:final value)) {
          _privateHistory[id] = value;
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedTemplates:
        final dto = sameId ? TemplateDto.fromMap(data) : null;
        if (dto case Ok(value: final template)) {
          _templates[id] = template.toTemplate();
          _templateStamps[id] = EntryStamp(
            template.stamp.writeId,
            template.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.privateTemplates:
        // A private zone holds real account IDs only, never an alias.
        final dto = sameId ? TemplateDto.fromMap(data) : null;
        if (dto case Ok(value: final template)) {
          _privateTemplates[id] = template.toTemplate();
          _privateTemplateStamps[id] = EntryStamp(
            template.stamp.writeId,
            template.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedRecurringRules:
        final dto = sameId ? RecurringRuleDto.fromMap(data) : null;
        if (dto case Ok(value: final rule)) {
          _rules[id] = rule.toRule();
          _ruleStamps[id] = EntryStamp(rule.stamp.writeId, rule.stamp.editedAt);
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.privateRecurringRules:
        // A private zone holds real account IDs only, never an alias.
        final dto = sameId ? RecurringRuleDto.fromMap(data) : null;
        if (dto case Ok(value: final rule)) {
          _privateRules[id] = rule.toRule();
          _privateRuleStamps[id] = EntryStamp(
            rule.stamp.writeId,
            rule.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedInstallmentPlans:
        final dto = sameId ? InstallmentPlanDto.fromMap(data) : null;
        if (dto case Ok(value: final plan)) {
          _plans[id] = plan.toPlan();
          _planStamps[id] = EntryStamp(plan.stamp.writeId, plan.stamp.editedAt);
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedBudgets:
        final dto = sameId ? BudgetDto.fromMap(data) : null;
        if (dto case Ok(value: final budget)) {
          _budgets[id] = budget.toBudget();
          _budgetStamps[id] = EntryStamp(
            budget.stamp.writeId,
            budget.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedDayNotes:
        final dto = sameId ? DayNoteDto.fromMap(data) : null;
        if (dto case Ok(value: final note)) {
          _dayNotes[id] = note.toNote();
          _dayNoteStamps[id] = EntryStamp(
            note.stamp.writeId,
            note.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedEvents:
        final dto = sameId ? EventDto.fromMap(data) : null;
        if (dto case Ok(value: final event)) {
          _events[id] = event.toEvent();
          _eventStamps[id] = EntryStamp(
            event.stamp.writeId,
            event.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedEventGuests:
        final dto = sameId ? EventGuestDto.fromMap(data) : null;
        if (dto case Ok(value: final guest)) {
          _eventGuests[id] = guest.toGuest();
          _eventGuestStamps[id] = EntryStamp(
            guest.stamp.writeId,
            guest.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedAttachments || LedgerChannel.privateAttachments:
        final dto = sameId ? AttachmentDto.fromMap(data) : null;
        if (dto case Ok(value: final photo)) {
          _attachments[id] = photo.toAttachment(
            channel == LedgerChannel.privateAttachments
                ? scope.membershipId
                : null,
          );
          _attachmentStamps[id] = EntryStamp(
            photo.stamp.writeId,
            photo.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.privateZone:
        // Only the zone document of the signed-in membership.
        final dto = sameId && id == scope.membershipId
            ? PrivateZoneDto.fromMap(data)
            : null;
        if (dto case Ok(value: final zone)) {
          _zone = zone.toZone();
          _zoneStamp = EntryStamp(zone.stamp.writeId, zone.stamp.editedAt);
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
    }
  }

  /// Removes the entity of document [id] of [channel].
  void _forget(LedgerChannel channel, String id) {
    switch (channel) {
      case LedgerChannel.sharedAccounts || LedgerChannel.privateAccounts:
        _accounts.remove(id);
        _accountStamps.remove(id);
      case LedgerChannel.sharedTransactions:
        _sharedDtos.remove(id);
        _sharedTransactions.remove(id);
        _sharedStamps.remove(id);
        _sharedMoved.remove(id);
      case LedgerChannel.privateTransactions:
        _privateTransactions.remove(id);
        _privateStamps.remove(id);
        _privateMoved.remove(id);
      case LedgerChannel.privateTransferSides:
        _sides.remove(id);
        if (_sharedDtos.containsKey(id)) _resolveShared(id);
        _resolveSharedHistoryOf(id);
      case LedgerChannel.sharedAccountGroups:
        _groups.remove(id);
        _groupStamps.remove(id);
      case LedgerChannel.privateAccountGroups:
        _privateGroups.remove(id);
        _privateGroupStamps.remove(id);
      case LedgerChannel.sharedCategories:
        _categories.remove(id);
        _categoryStamps.remove(id);
      case LedgerChannel.sharedHistory:
        _sharedHistoryDtos.remove(id);
        _sharedHistory.remove(id);
      case LedgerChannel.privateHistory:
        _privateHistory.remove(id);
      case LedgerChannel.sharedTemplates:
        _templates.remove(id);
        _templateStamps.remove(id);
      case LedgerChannel.privateTemplates:
        _privateTemplates.remove(id);
        _privateTemplateStamps.remove(id);
      case LedgerChannel.sharedRecurringRules:
        _rules.remove(id);
        _ruleStamps.remove(id);
      case LedgerChannel.privateRecurringRules:
        _privateRules.remove(id);
        _privateRuleStamps.remove(id);
      case LedgerChannel.sharedInstallmentPlans:
        _plans.remove(id);
        _planStamps.remove(id);
      case LedgerChannel.sharedBudgets:
        _budgets.remove(id);
        _budgetStamps.remove(id);
      case LedgerChannel.sharedDayNotes:
        _dayNotes.remove(id);
        _dayNoteStamps.remove(id);
      case LedgerChannel.sharedEvents:
        _events.remove(id);
        _eventStamps.remove(id);
      case LedgerChannel.sharedEventGuests:
        _eventGuests.remove(id);
        _eventGuestStamps.remove(id);
      case LedgerChannel.sharedAttachments || LedgerChannel.privateAttachments:
        _attachments.remove(id);
        _attachmentStamps.remove(id);
      case LedgerChannel.privateZone:
        _zone = null;
        _zoneStamp = null;
    }
  }

  /// How a stored side of shared-book transaction [transactionId] reads
  /// (AD-4): a real ID as it is; `pf:me` as the fund of its transfer side
  /// when known, `PrivateFundOf(me)` until then; any other `pf:{m}` as
  /// `PrivateFundOf(m)`.
  AccountRef Function(String stored) _sharedResolver(String transactionId) {
    final me = scope.membershipId;
    return (stored) {
      if (!stored.startsWith(privateFundPrefix)) {
        return AccountRef.owned(stored);
      }
      final membershipId = stored.substring(privateFundPrefix.length);
      if (membershipId != me) return AccountRef.privateFundOf(membershipId);
      final fundId = _sides[transactionId]?.fundId;
      return fundId == null
          ? AccountRef.privateFundOf(me)
          : AccountRef.owned(fundId);
    };
  }

  /// Builds the shared-book history entry [id] from its DTO, the sides of
  /// its transaction resolved as those of the transaction (AD-4).
  void _resolveSharedHistory(String id) {
    final dto = _sharedHistoryDtos[id]!;
    final entry = dto.toEntry(_sharedResolver(dto.transactionId));
    switch (entry) {
      case Ok(:final value):
        _sharedHistory[id] = value;
      case Err():
        _sharedHistoryDtos.remove(id);
        _sharedHistory.remove(id);
        _report(LedgerChannel.sharedHistory, id);
    }
  }

  /// Builds again every shared-book history entry of transaction
  /// [transactionId], once its transfer side changed.
  void _resolveSharedHistoryOf(String transactionId) {
    [
      for (final MapEntry(:key, :value) in _sharedHistoryDtos.entries)
        if (value.transactionId == transactionId) key,
    ].forEach(_resolveSharedHistory);
  }

  /// Builds the shared-book transaction [id] from its DTO, its `pf:` sides
  /// resolved (AD-4).
  void _resolveShared(String id) {
    final dto = _sharedDtos[id]!;
    final transaction = dto.toTransaction(_sharedResolver(id));
    switch (transaction) {
      case Ok(:final value):
        _sharedTransactions[id] = _received(dto, value);
        _sharedStamps[id] = EntryStamp(dto.stamp.writeId, dto.stamp.editedAt);
      case Err():
        _sharedDtos.remove(id);
        _sharedTransactions.remove(id);
        _sharedStamps.remove(id);
        _report(LedgerChannel.sharedTransactions, id);
    }
  }

  /// [transfer] with what its destination receives by its transfer side
  /// (Story 6.3): when the stored destination is `pf:me`, its side is the
  /// destination's and has `to_amount`, and the transfer itself has none.
  Transaction _received(TransactionDto dto, Transaction transfer) {
    if (transfer is! Transfer || transfer.toAmount != null) return transfer;
    if (dto.toAccountId != privateFundAlias(scope.membershipId)) {
      return transfer;
    }
    final side = _sides[dto.id];
    final received = side?.receivedAmount;
    if (side == null || side.side != TransferSide.dest || received == null) {
      return transfer;
    }
    return transfer.copyWith(toAmount: received, toFxToMain: side.toFxToMain);
  }

  void _report(LedgerChannel channel, String id) {
    final sink = reporter;
    if (sink == null || !_reported.add('${channel.name}/$id')) return;
    try {
      unawaited(
        sink
            .recordError(
              LedgerReadError(channelCollection(channel)),
              StackTrace.current,
              reason: ledgerReadErrorReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the sync.
    }
  }

  void _publish() {
    // The same ID in both zones (a transaction moved, AD-22): the live one
    // wins.
    final transactions = <String, Transaction>{..._sharedTransactions};
    final stamps = <String, EntryStamp>{..._sharedStamps};
    for (final MapEntry(key: id, value: transaction)
        in _privateTransactions.entries) {
      final shared = transactions[id];
      if (shared != null &&
          shared.deletedAt == null &&
          transaction.deletedAt != null) {
        continue;
      }
      transactions[id] = transaction;
      stamps[id] = _privateStamps[id]!;
    }
    _state = LedgerSourceState(
      accounts: _accounts,
      transactions: transactions,
      accountStamps: _accountStamps,
      transactionStamps: stamps,
      accountGroups: {..._groups, ..._privateGroups},
      accountGroupStamps: {..._groupStamps, ..._privateGroupStamps},
      categories: _categories,
      categoryStamps: _categoryStamps,
      // A template is in one zone at a time: a change of zone gives it a
      // new ID (Story 6.2).
      templates: {..._templates, ..._privateTemplates},
      templateStamps: {..._templateStamps, ..._privateTemplateStamps},
      // A rule is in one zone at a time, as a template is.
      recurringRules: {..._rules, ..._privateRules},
      recurringRuleStamps: {..._ruleStamps, ..._privateRuleStamps},
      installmentPlans: _plans,
      installmentPlanStamps: _planStamps,
      budgets: _budgets,
      budgetStamps: _budgetStamps,
      dayNotes: _dayNotes,
      dayNoteStamps: _dayNoteStamps,
      events: _events,
      eventStamps: _eventStamps,
      eventGuests: _eventGuests,
      eventGuestStamps: _eventGuestStamps,
      attachments: _attachments,
      attachmentStamps: _attachmentStamps,
      privateZone: _zone,
      privateZoneStamp: _zoneStamp,
      transferSides: {
        for (final MapEntry(:key, :value) in _sides.entries) key: value.toPin(),
      },
      transferSideStamps: {
        for (final MapEntry(:key, :value) in _sides.entries)
          key: EntryStamp(value.stamp.writeId, value.stamp.editedAt),
      },
      history: {..._sharedHistory, ..._privateHistory},
      movedTransactionIds: {..._sharedMoved, ..._privateMoved},
      loadedChannels: _loaded,
      serverSyncedChannels: _serverSynced,
    );
    if (!_closed) _states.add(_state);
  }
}
