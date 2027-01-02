import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/firestore_currency_rates_repository.dart'
    show currenciesCollection;
import 'package:our_money/data/firestore/ledger_writer/account_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/account_group_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/attachment_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/budget_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/category_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/day_note_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/event_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/event_guest_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/gold_type_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/history_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/installment_plan_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/private_zone_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/recurring_rule_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/template_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/transfer_side_dto.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The most `get` / `exists` lookups the rules may make for one batch.
const int maxBatchLookups = 20;

/// The most lookups the rules may make for one document of a batch.
const int maxDocumentLookups = 10;

/// The lookups the rules make for every ledger document: the household,
/// the caller's member document and `config/app`.
const int baseDocumentLookups = 3;

/// The lookups the rules make for an edit history entry: the base ones and
/// the `getAfter` of its transaction, which must carry the entry's stamp.
const int historyLookups = baseDocumentLookups + 1;

/// The lookups the rules make for the private zone document (Story 6.1)
/// naming [fundId]: the base ones and, for a fund, its `existsAfter`.
int zoneDocumentLookups(String? fundId) =>
    baseDocumentLookups + (fundId == null ? 0 : 1);

/// The lookups the rules make for a transfer side a pin or repin writes
/// (Story 6.3): the base ones and the `existsAfter` of its fund.
const int transferSideLookups = baseDocumentLookups + 1;

/// The lookups a move (Story 6.5, AD-22) adds for its `move_out` tombstone
/// and for its edit history entry, each: the `getAfter` of the moved
/// transaction in its new zone. Their base lookups are the documents the
/// moved transaction reads in the same request (the household, the
/// caller's member document, `config/app`), which the rules read once per
/// request: the Emulator counts each document once per batch.
const int moveCompanionLookups = 1;

/// The lookups the rules add when a recurring transaction is created (Story
/// 8.2): its rule in the shared book and its rule in the caller's private
/// zone.
const int recurringRuleLookups = 2;

/// One document write of a planned batch.
@immutable
final class PlannedWrite {
  /// Creates a write of [data] to [path].
  const new({required this.path, required this.data, required this.merge});

  /// The document path from the database root, for example
  /// `households/{hid}/transactions/{id}`.
  final String path;

  /// The fields to write. Moments are UTC `DateTime`s and the server time
  /// is [serverTime]; nested maps hold only these values, strings, numbers,
  /// bools, lists and `null`.
  final Map<String, Object?> data;

  /// Whether the write merges into an existing document (update, delete,
  /// restore) instead of setting the whole document (create, and both
  /// documents of a move: the `move_out` tombstone and the `move_in`
  /// document written over a tombstone, AD-22).
  final bool merge;

  /// Whether this write creates its document: it sets the whole document
  /// and is not a `move_out` or `move_in` of a transaction, which replace a
  /// stored one (an edit history entry of a move is created).
  bool get creates {
    if (merge) return false;
    final op = data[LedgerFields.writeOp];
    if (op != WriteOp.moveOut.wireName && op != WriteOp.moveIn.wireName) {
      return true;
    }
    final segments = path.split('/');
    return segments.length >= 2 &&
        segments[segments.length - 2] == historyCollection;
  }

  /// Whether the server document [stored] shows this write was taken: a
  /// create's document is there (a deterministic ID created before counts,
  /// AD-12), any other write's carries its `write_id`.
  bool isTakenIn(Map<String, Object?>? stored) =>
      stored != null &&
      (creates || stored[LedgerFields.writeId] == data[LedgerFields.writeId]);

  @override
  String toString() => 'PlannedWrite($path, merge: $merge)';
}

/// One batch of planned writes: one `write_id`, one `edited_at`.
@immutable
final class PlannedBatch {
  /// Creates a batch.
  const new({
    required this.writeId,
    required this.editedAt,
    required this.writes,
    required this.changes,
    required this.lookups,
  });

  /// The UUID v7 of the batch.
  final String writeId;

  /// The device time of the batch, UTC, to the millisecond.
  final DateTime editedAt;

  /// The document writes, the companion records included.
  final List<PlannedWrite> writes;

  /// The changes of the batch with the writer's stamps.
  final List<LedgerChange> changes;

  /// The rules lookups the batch costs, at most [maxBatchLookups].
  final int lookups;

  /// Whether every write of the batch creates its document.
  bool get createsOnly => writes.every((write) => write.creates);
}

/// Turns ledger operations into batches of document writes (AD-4, AD-8,
/// AD-12, AD-20). Pure Dart, shared by the Firestore and memory writers.
final class LedgerWritePlanner {
  /// Creates the planner of the writer with [uid] and [membershipId] in
  /// household [householdId].
  new({
    required this.householdId,
    required this.uid,
    required this.membershipId,
    required this.accountLookup,
    required this.clock,
    required this.newWriteId,
  });

  /// The household written to.
  final String householdId;

  /// The uid of the writer.
  final String uid;

  /// The membership of the writer: its private zone and its `pf:` alias.
  final String membershipId;

  /// Finds the accounts the transactions refer to.
  final AccountLookup accountLookup;

  /// The device clock.
  final DateTime Function() clock;

  /// Makes the `write_id` of each batch (a UUID v7).
  final String Function() newWriteId;

  /// Plans [operations], in order.
  ///
  /// Returns [NotFoundFailure] when an account cannot be found,
  /// [PermissionDeniedFailure] for an account in another member's private
  /// zone or a transfer out of another member's fund, and
  /// [InvalidDataFailure] for anything else that is not valid. On a failure
  /// nothing is planned.
  Result<List<PlannedBatch>, Failure> plan(List<LedgerOperation> operations) {
    final resolved = <_ResolvedOperation>[];
    final seen = <String>{};
    for (final operation in operations) {
      final result = _resolveOperation(operation);
      switch (result) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          for (final change in value.changes) {
            if (!seen.add(change.key)) return const Err(InvalidDataFailure());
          }
          resolved.add(value);
      }
    }

    final groups = <List<_ResolvedOperation>>[];
    var groupCost = 0;
    for (final operation in resolved) {
      if (groups.isEmpty || groupCost + operation.lookups > maxBatchLookups) {
        groups.add([]);
        groupCost = 0;
      }
      groups.last.add(operation);
      groupCost += operation.lookups;
    }
    // One time for all batches of a write, so what was deleted together is
    // found together again by a restore.
    final now = clock().toUtc();
    return Ok([for (final group in groups) _materialize(group, now)]);
  }

  Result<_ResolvedOperation, Failure> _resolveOperation(
    LedgerOperation operation,
  ) {
    if (!_validCompanions(operation)) return const Err(InvalidDataFailure());
    final changes = <_ResolvedChange>[];
    // A fee created by an edit of its transfer gets an edit history entry
    // like the edit itself (epic 3 retro, B1 and B6): the history shows the
    // fee was added, and a refused edit keeps the fee as a losing version.
    final editsPrimary = operation.primary.op != WriteOp.create;
    for (final change in operation.changes) {
      final result =
          change is AttachmentChange && !identical(change, operation.primary)
          ? _resolveAttachmentCompanion(change, changes.first)
          : _resolveChange(
              change,
              historyForCreate:
                  editsPrimary && !identical(change, operation.primary),
            );
      switch (result) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          if (value.documentLookups.any((n) => n > maxDocumentLookups)) {
            return const Err(InvalidDataFailure());
          }
          changes.add(value);
      }
    }
    final operationCost = changes.fold<int>(
      0,
      (sum, change) => sum + change.lookups,
    );
    if (operationCost > maxBatchLookups) {
      return const Err(InvalidDataFailure());
    }
    return Ok(_ResolvedOperation(changes, operationCost));
  }

  /// Whether the companions of [operation] may go with its primary change:
  /// the installment plan of an expense (Stories 7.3, 7.4), the fee expense
  /// of a transfer, and, with the move of a transfer (Story
  /// 6.5), one change of its transfer side; the debit cards linked to a
  /// bank account deleted or restored with it (Story 3.16), with the same
  /// operation; or, with any change of a private fund, one change of the
  /// zone document of that fund's membership (Story 6.1); or the
  /// subcategories deleted or restored with a category (Story 3.18).
  static bool _validCompanions(LedgerOperation operation) {
    if (operation.companions.isEmpty) return true;
    // The receipt photos of a transaction (Story 11.4): any number, created
    // or removed with a created, updated or moved transaction; the rest of
    // the companions are checked as if they were alone.
    final photos = operation.companions.whereType<AttachmentChange>().toList();
    if (photos.isNotEmpty) {
      final main = operation.primary;
      if (main is! TransactionChange ||
          (main.op != WriteOp.create &&
              main.op != WriteOp.update &&
              main.op != WriteOp.moveIn) ||
          photos.any(
            (photo) =>
                photo.op == WriteOp.update ||
                photo.op == WriteOp.restore ||
                photo.after.transactionId != main.id,
          )) {
        return false;
      }
      final rest = operation.companions
          .where((companion) => companion is! AttachmentChange)
          .toList();
      return _validCompanions(LedgerOperation(main, companions: rest));
    }
    final primary = operation.primary;
    // The installment plan of a new expense (Story 7.3), or the plan an
    // expense gets, changes or settles early with the expense written
    // again unchanged for its history (Story 7.4).
    if (primary is TransactionChange &&
        (primary.op == WriteOp.create || primary.op == WriteOp.update) &&
        primary.after is Expense) {
      return operation.companions.length == 1 &&
          switch (operation.companions.single) {
            InstallmentPlanChange(:final op, :final after) =>
              (op == WriteOp.create ||
                      (op == WriteOp.update && primary.op == WriteOp.update)) &&
                  after.transactionId == primary.id,
            _ => false,
          };
    }
    if (primary is TransactionChange && primary.after is Transfer) {
      final moves = primary.op == WriteOp.moveIn;
      final sides = operation.companions.whereType<TransferSideChange>();
      if (sides.length > (moves ? 1 : 0)) return false;
      return operation.companions.every(
        (companion) => switch (companion) {
          TransactionChange(:final Expense after) => after.feeOf == primary.id,
          TransferSideChange(:final after) => after.transactionId == primary.id,
          _ => false,
        },
      );
    }
    if (primary is AccountChange) {
      final zones = operation.companions.whereType<PrivateZoneChange>();
      if (zones.length > 1) return false;
      if (zones.firstOrNull case final zone?) {
        final visibility = primary.after.visibility;
        if (visibility is! PrivateVisibility ||
            visibility.membershipId != zone.after.membershipId) {
          return false;
        }
      }
      final others = operation.companions.where(
        (companion) => companion is! PrivateZoneChange,
      );
      if (others.isEmpty) return true;
      if (primary.op != WriteOp.delete && primary.op != WriteOp.restore) {
        return false;
      }
      return others.every(
        (companion) =>
            companion is AccountChange &&
            companion.op == primary.op &&
            companion.after.type == AccountType.debitCard &&
            companion.after.linkedAccountId == primary.id,
      );
    }
    // The live subcategories deleted with a category, or restored with it,
    // in the same operation (Story 3.18): each carries the same
    // `replaced_by` as its parent.
    if (primary is CategoryChange) {
      if (primary.op != WriteOp.delete && primary.op != WriteOp.restore) {
        return false;
      }
      return operation.companions.every(
        (companion) =>
            companion is CategoryChange &&
            companion.op == primary.op &&
            companion.after.parentId == primary.id &&
            companion.after.kind == primary.after.kind,
      );
    }
    return false;
  }

  Result<_ResolvedChange, Failure> _resolveChange(
    LedgerChange change, {
    required bool historyForCreate,
  }) {
    // A repin moves a transfer side only (Story 6.3), a move a transaction
    // only (Story 6.5).
    final supported =
        _supported.contains(change.op) ||
        (change is TransferSideChange && change.op == WriteOp.repin) ||
        (change is TransactionChange && change.op == WriteOp.moveIn);
    if (!supported) return const Err(InvalidDataFailure());
    return switch (change) {
      TransactionChange() => _resolveTransactionChange(
        change,
        historyForCreate: historyForCreate,
      ),
      AccountChange() => _resolveAccountChange(change),
      AccountGroupChange() => _resolveGroupChange(change),
      CategoryChange() => _resolveCategoryChange(change),
      TemplateChange() => _resolveTemplateChange(change),
      RecurringRuleChange() => _resolveRuleChange(change),
      InstallmentPlanChange() => _resolvePlanChange(change),
      BudgetChange() => _resolveBudgetChange(change),
      DayNoteChange() => _resolveDayNoteChange(change),
      EventChange() => _resolveEventChange(change),
      EventGuestChange() => _resolveEventGuestChange(change),
      AttachmentChange() => _resolveAttachmentChange(change),
      PrivateZoneChange() => _resolveZoneChange(change),
      PrivateGoldTypeChange() => _resolveGoldTypeChange(change),
      TransferSideChange() => _resolveSideChange(change),
    };
  }

  static const Set<WriteOp> _supported = {
    WriteOp.create,
    WriteOp.update,
    WriteOp.delete,
    WriteOp.restore,
  };

  Result<_ResolvedChange, Failure> _resolveTransactionChange(
    TransactionChange change, {
    required bool historyForCreate,
  }) {
    final after = change.after;
    if (validateTransaction(after) case Err(:final error)) return Err(error);
    final before = change.before;
    final moves = change.op == WriteOp.moveIn;
    if ((change.op == WriteOp.update || moves) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    final placed = _place(after);
    if (placed case Err(:final error)) return Err(error);
    final placement = (placed as Ok<_Placement, Failure>).value;
    _Placement? beforePlacement;
    if (before != null) {
      if (before.id != after.id || before.kind != after.kind) {
        return const Err(InvalidDataFailure());
      }
      final placedBefore = _place(before);
      if (placedBefore case Err(:final error)) return Err(error);
      beforePlacement = (placedBefore as Ok<_Placement, Failure>).value;
      final keeps = placement.keepsZoneOf(beforePlacement);
      if (moves
          ? (keeps || !_movable(before, beforePlacement, after, placement))
          : !keeps) {
        return const Err(InvalidDataFailure());
      }
    }
    if (moves) {
      return Ok(
        _ResolvedChange(
          change: change,
          key: '$transactionsCollection/${after.id}',
          documentLookups: [
            // The document in its new zone, checked as a create there; a
            // `move_in` also has the `getAfter` of the tombstone the batch
            // leaves in the other zone.
            baseDocumentLookups +
                _feeLookups(after, placement) +
                (placement.zone == null ? placement.refLookups : 0) +
                (change.overTombstone ? 1 : 0),
            moveCompanionLookups,
            moveCompanionLookups,
          ],
          placement: placement,
          beforePlacement: beforePlacement,
          hasHistory: true,
        ),
      );
    }
    // The rules compare an update with the stored document, which may
    // differ from `before`, so every update counts the account checks.
    final checksRefs = switch (change.op) {
      WriteOp.create || WriteOp.update => true,
      _ => false,
    };
    final feeLookups = change.op == WriteOp.delete
        ? 0
        : _feeLookups(after, placement);
    // A recurring transaction is created with the lookups of its rule: the
    // shared one and the caller's private one (Story 8.2).
    final ruleLookups =
        change.op == WriteOp.create &&
            after.origin == TransactionOrigin.recurring
        ? recurringRuleLookups
        : 0;
    final mainLookups =
        baseDocumentLookups +
        feeLookups +
        ruleLookups +
        (placement.zone == null && checksRefs ? placement.refLookups : 0);
    final hasHistory = change.op != WriteOp.create || historyForCreate;
    final hasTransferSide =
        change.op == WriteOp.create && placement.privateSide != null;
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$transactionsCollection/${after.id}',
        documentLookups: [
          mainLookups,
          if (hasHistory) historyLookups,
          if (hasTransferSide) transferSideLookups,
        ],
        placement: placement,
        beforePlacement: beforePlacement,
        hasHistory: hasHistory,
      ),
    );
  }

  /// A live fee has the `getAfter` of its transfer: in the shared book, or,
  /// for a fee in a private zone, that zone and then the shared book.
  static int _feeLookups(Transaction transaction, _Placement placement) =>
      switch (transaction) {
        Expense(feeOf: _?) => placement.zone == null ? 1 : 2,
        _ => 0,
      };

  /// Whether a move of [before] (placed at [from]) into [after] (placed at
  /// [to]) is one the writer takes (Story 6.5, AD-22): created by the
  /// writer (the rules take only the creator), both live, not a balance
  /// adjustment, between the shared book and the writer's private zone,
  /// and in the shared book with no `pf:` side but the writer's own. That
  /// the sides fit the zone (in the private zone, funds of the writer) is
  /// left to [_place].
  bool _movable(
    Transaction before,
    _Placement from,
    Transaction after,
    _Placement to,
  ) {
    if (before.createdBy != uid ||
        before.deletedAt != null ||
        after.deletedAt != null ||
        before.origin == TransactionOrigin.adjustment ||
        after.origin == TransactionOrigin.adjustment ||
        from.zone == to.zone) {
      return false;
    }
    final own = privateFundAlias(membershipId);
    bool ownOrShared(String? stored) =>
        stored == null ||
        stored == own ||
        !stored.startsWith(privateFundPrefix);
    final shared = from.zone == null ? from : to;
    return ownOrShared(shared.accountId) && ownOrShared(shared.toAccountId);
  }

  Result<_ResolvedChange, Failure> _resolveAccountChange(AccountChange change) {
    final after = change.after;
    final before = change.before;
    if ((change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    if (before != null &&
        (before.id != after.id || before.visibility != after.visibility)) {
      return const Err(InvalidDataFailure());
    }
    final String? zone;
    switch (after.visibility) {
      case SharedVisibility():
        zone = null;
      case PrivateVisibility(:final membershipId):
        if (membershipId != this.membershipId) {
          return const Err(PermissionDeniedFailure());
        }
        zone = membershipId;
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$accountsCollection/${after.id}',
        documentLookups: const [baseDocumentLookups],
        placement: _Placement(zone: zone, accountId: after.id),
      ),
    );
  }

  Result<_ResolvedChange, Failure> _resolveGroupChange(
    AccountGroupChange change,
  ) {
    final after = change.after;
    final before = change.before;
    if (!_isEventOp(change.op)) return const Err(InvalidDataFailure());
    if ((change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    if (before != null &&
        (before.id != after.id || before.visibility != after.visibility)) {
      return const Err(InvalidDataFailure());
    }
    final String? zone;
    switch (after.visibility) {
      case SharedVisibility():
        zone = null;
      case PrivateVisibility(:final membershipId):
        if (membershipId != this.membershipId) {
          return const Err(PermissionDeniedFailure());
        }
        zone = membershipId;
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$accountGroupsCollection/${after.id}',
        documentLookups: const [baseDocumentLookups],
        placement: _Placement(zone: zone, accountId: after.id),
      ),
    );
  }

  Result<_ResolvedChange, Failure> _resolveCategoryChange(
    CategoryChange change,
  ) {
    final after = change.after;
    final before = change.before;
    if ((change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    // The kind of a category never changes (the rules keep it too).
    if (before != null &&
        (before.id != after.id || before.kind != after.kind)) {
      return const Err(InvalidDataFailure());
    }
    // The rules check a parent with `getAfter` on create and when it
    // changes; only the server knows whether an update changes it, so every
    // create and update with a parent counts it.
    final checksParent = switch (change.op) {
      WriteOp.create || WriteOp.update => after.parentId != null,
      _ => false,
    };
    // A delete may name the category that takes over (`replaced_by`, Story
    // 3.18): the rules read the receiver with `getAfter` only when it is
    // named, so only a delete that names one counts the lookup.
    final checksReceiver =
        change.op == WriteOp.delete && after.replacedBy != null;
    // Categories live in the shared book only.
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$categoriesCollection/${after.id}',
        documentLookups: [
          baseDocumentLookups + (checksParent || checksReceiver ? 1 : 0),
        ],
        placement: _Placement(zone: null, accountId: after.id),
      ),
    );
  }

  /// A budget lives in the shared book only (Story 10.1): it must be valid.
  /// The app creates a budget and updates its limit; there is no restore. An
  /// update never repoints a budget at another category or period (the ID is
  /// fixed by them). The rules read no other document.
  Result<_ResolvedChange, Failure> _resolveBudgetChange(BudgetChange change) {
    final after = change.after;
    final before = change.before;
    if (change.op == WriteOp.restore ||
        (change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    if (before != null &&
        (before.id != after.id ||
            before.categoryId != after.categoryId ||
            before.periodLabel != after.periodLabel)) {
      return const Err(InvalidDataFailure());
    }
    if (change.op != WriteOp.delete) {
      if (validateBudget(after) case Err(:final error)) return Err(error);
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$budgetsCollection/${after.id}',
        documentLookups: const [baseDocumentLookups],
        placement: _Placement(zone: null, accountId: after.id),
      ),
    );
  }

  /// A day note lives in the shared book only (Story 11.3): it must be valid
  /// (a delete does not check, as the stored note is what goes). The app
  /// creates, updates and soft-deletes notes; there is no restore. An update
  /// never changes the ID. The rules read no other document.
  Result<_ResolvedChange, Failure> _resolveDayNoteChange(DayNoteChange change) {
    final after = change.after;
    final before = change.before;
    if (change.op == WriteOp.restore ||
        (change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    if (before != null && before.id != after.id) {
      return const Err(InvalidDataFailure());
    }
    if (change.op != WriteOp.delete) {
      if (validateDayNote(after) case Err(:final error)) return Err(error);
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$dayNotesCollection/${after.id}',
        documentLookups: const [baseDocumentLookups],
        placement: _Placement(zone: null, accountId: after.id),
      ),
    );
  }

  /// An event lives in the shared book only (Story 15.1): it must be valid
  /// (a delete or restore does not check, as the stored event is what goes).
  /// An update never changes the ID. The rules read no other document, and
  /// no other document is written with it.
  Result<_ResolvedChange, Failure> _resolveEventChange(EventChange change) {
    final after = change.after;
    final before = change.before;
    if (!_isEventOp(change.op)) return const Err(InvalidDataFailure());
    if ((change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    if (before != null && before.id != after.id) {
      return const Err(InvalidDataFailure());
    }
    if (change.op == WriteOp.create || change.op == WriteOp.update) {
      if (validateEvent(after) case Err(:final error)) return Err(error);
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$eventsCollection/${after.id}',
        documentLookups: const [baseDocumentLookups],
        placement: _Placement(zone: null, accountId: after.id),
      ),
    );
  }

  /// Whether [op] is one an event or a guest takes: it is not a move.
  static bool _isEventOp(WriteOp op) =>
      op == WriteOp.create ||
      op == WriteOp.update ||
      op == WriteOp.delete ||
      op == WriteOp.restore;

  /// An event guest lives in the shared book only (Story 15.1), checked like
  /// an event. The rules do not look the event up.
  Result<_ResolvedChange, Failure> _resolveEventGuestChange(
    EventGuestChange change,
  ) {
    final after = change.after;
    final before = change.before;
    if ((change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    if (before != null && before.id != after.id) {
      return const Err(InvalidDataFailure());
    }
    if (change.op == WriteOp.create || change.op == WriteOp.update) {
      if (validateEventGuest(after) case Err(:final error)) return Err(error);
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$eventGuestsCollection/${after.id}',
        documentLookups: const [baseDocumentLookups],
        placement: _Placement(zone: null, accountId: after.id),
      ),
    );
  }

  /// A receipt photo written alone (Story 11.4): the upload service marks a
  /// stored photo uploaded (`update`, which keeps the transaction, the path
  /// and the zone), or a photo is removed (`delete`). The zone is the one
  /// the photo names: the shared book or the writer's own private zone
  /// ([PermissionDeniedFailure] for another member's). A restore is refused.
  /// The rules read no other document.
  Result<_ResolvedChange, Failure> _resolveAttachmentChange(
    AttachmentChange change,
  ) {
    final after = change.after;
    final before = change.before;
    if (change.op == WriteOp.restore ||
        (change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    if (before != null &&
        (before.id != after.id ||
            before.transactionId != after.transactionId ||
            before.path != after.path ||
            before.membershipId != after.membershipId)) {
      return const Err(InvalidDataFailure());
    }
    final zone = after.membershipId;
    if (zone != null && zone != membershipId) {
      return const Err(PermissionDeniedFailure());
    }
    if (change.op != WriteOp.delete) {
      if (validateAttachment(after) case Err(:final error)) return Err(error);
    }
    if (change.op != WriteOp.create && after.path.isEmpty) {
      return const Err(InvalidDataFailure());
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$attachmentsCollection/${after.id}',
        documentLookups: const [baseDocumentLookups],
        placement: _Placement(zone: zone, accountId: after.id),
      ),
    );
  }

  /// A receipt photo that goes with the transaction [primary] of its
  /// operation (Story 11.4). A new photo is created in the zone the
  /// transaction is written to; a photo removed names the zone the
  /// transaction is stored in, or, for a move, the zone it leaves. The rules
  /// read the same documents as for the transaction, which a batch reads
  /// once, so it adds no lookups.
  Result<_ResolvedChange, Failure> _resolveAttachmentCompanion(
    AttachmentChange change,
    _ResolvedChange primary,
  ) {
    final after = change.after;
    final moves = primary.change.op == WriteOp.moveIn;
    final String? zone;
    switch (change.op) {
      case WriteOp.create:
        zone = primary.placement.zone;
        if (validateAttachment(after) case Err(:final error)) return Err(error);
      case WriteOp.delete:
        zone = moves ? primary.beforePlacement?.zone : primary.placement.zone;
        if (after.membershipId != zone || after.path.isEmpty) {
          return const Err(InvalidDataFailure());
        }
      case _:
        return const Err(InvalidDataFailure());
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$attachmentsCollection/${after.id}',
        documentLookups: const [0],
        placement: _Placement(zone: zone, accountId: after.id),
      ),
    );
  }

  /// An installment plan lives in the shared book only (Story 7.3): the card
  /// must be a shared account the lookup has ([NotFoundFailure] when it has
  /// none, [PermissionDeniedFailure] for a private fund), and the plan must
  /// be valid. The app creates a plan with its expense and soft-deletes it;
  /// there is no restore. The rules check the card and the transaction with
  /// `existsAfter`.
  Result<_ResolvedChange, Failure> _resolvePlanChange(
    InstallmentPlanChange change,
  ) {
    final after = change.after;
    final before = change.before;
    if (change.op == WriteOp.restore ||
        (change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    // An update never repoints a plan at another expense or card.
    if (before != null &&
        (before.id != after.id ||
            before.transactionId != after.transactionId ||
            before.cardAccountId != after.cardAccountId)) {
      return const Err(InvalidDataFailure());
    }
    if (change.op != WriteOp.delete) {
      if (validateInstallmentPlan(after) case Err(:final error)) {
        return Err(error);
      }
      final card = accountLookup(after.cardAccountId);
      if (card == null) return const Err(NotFoundFailure());
      if (card.visibility is! SharedVisibility) {
        return const Err(PermissionDeniedFailure());
      }
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$installmentPlansCollection/${after.id}',
        documentLookups: const [baseDocumentLookups + 2],
        placement: _Placement(zone: null, accountId: after.cardAccountId),
      ),
    );
  }

  /// A template goes where its accounts say (Story 6.2, AD-3): in the
  /// writer's private zone when its account or destination is a private fund
  /// of the writer, otherwise in the shared book. Its account fields always
  /// hold real account IDs, never a `pf:` alias.
  ///
  /// On create and update, an account the lookup does not have is
  /// [NotFoundFailure] and another member's fund [PermissionDeniedFailure];
  /// an update that would move the template to the other zone is
  /// [InvalidDataFailure] (the use case deletes it and creates a new one
  /// instead). The rules check each account with `existsAfter`: once in the
  /// shared book, or in the zone and then in the shared book (2 lookups) for
  /// a private template.
  ///
  /// A delete never fails on its accounts: it takes the zone from the
  /// stored template, where a fund of the writer is still in the lookup
  /// once soft-deleted, and a fund removed for good went with its whole
  /// zone, templates included. An account the lookup does not have, or
  /// another member's fund, counts as not the writer's.
  Result<_ResolvedChange, Failure> _resolveTemplateChange(
    TemplateChange change,
  ) {
    final after = change.after;
    final before = change.before;
    // The app has no template restore: create, update and delete only.
    if (change.op == WriteOp.restore ||
        (change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    // The kind of a template never changes (the rules keep it too).
    if (before != null &&
        (before.id != after.id || before.kind != after.kind)) {
      return const Err(InvalidDataFailure());
    }
    if (change.op == WriteOp.delete) {
      return Ok(
        _ResolvedChange(
          change: change,
          key: '$templatesCollection/${after.id}',
          documentLookups: const [baseDocumentLookups],
          placement: _Placement(
            zone: _storedTemplateZone(after),
            accountId: after.accountId,
            toAccountId: after.toAccountId,
          ),
        ),
      );
    }
    if (validateTemplate(after) case Err(:final error)) return Err(error);
    final refs = [after.accountId, ?after.toAccountId];
    var private = false;
    for (final accountId in refs) {
      final account = accountLookup(accountId);
      if (account == null) return const Err(NotFoundFailure());
      switch (account.visibility) {
        case SharedVisibility():
          break;
        case PrivateVisibility(:final membershipId)
            when membershipId == this.membershipId:
          private = true;
        case PrivateVisibility():
          return const Err(PermissionDeniedFailure());
      }
    }
    final zone = private ? membershipId : null;
    // An update stays in its zone; the rules compare it with the stored
    // document, so every update counts the account checks.
    if (before != null && _storedTemplateZone(before) != zone) {
      return const Err(InvalidDataFailure());
    }
    final lookupsPerRef = zone == null ? 1 : 2;
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$templatesCollection/${after.id}',
        documentLookups: [baseDocumentLookups + lookupsPerRef * refs.length],
        placement: _Placement(
          zone: zone,
          accountId: after.accountId,
          toAccountId: after.toAccountId,
        ),
      ),
    );
  }

  /// The zone of a stored [template]: the writer's private zone when its
  /// account or destination is a fund of the writer the lookup has, the
  /// shared book otherwise. Never fails, see [_resolveTemplateChange].
  String? _storedTemplateZone(TransactionTemplate template) {
    for (final accountId in [template.accountId, ?template.toAccountId]) {
      if (accountLookup(accountId)?.visibility
          case PrivateVisibility(:final membershipId)
          when membershipId == this.membershipId) {
        return membershipId;
      }
    }
    return null;
  }

  /// A recurring rule goes where its accounts say (Story 8.1, AD-3), as a
  /// template does: in the writer's private zone when its account or
  /// destination is a private fund of the writer, otherwise in the shared
  /// book. Its account fields always hold real account IDs.
  ///
  /// On create and update, an account the lookup does not have is
  /// [NotFoundFailure] and another member's fund [PermissionDeniedFailure];
  /// an update that would move the rule to the other zone is
  /// [InvalidDataFailure] (the use case deletes it and creates a new one
  /// instead). A delete takes the zone from the stored rule and never fails
  /// on its accounts. The rules check each account with `existsAfter`: once
  /// in the shared book, or in the zone and then the shared book (2 lookups)
  /// for a private rule.
  Result<_ResolvedChange, Failure> _resolveRuleChange(
    RecurringRuleChange change,
  ) {
    final after = change.after;
    final before = change.before;
    // The app has no rule restore: create, update and delete only.
    if (change.op == WriteOp.restore ||
        (change.op == WriteOp.update) != (before != null)) {
      return const Err(InvalidDataFailure());
    }
    // The kind of a rule never changes (the rules keep it too).
    if (before != null &&
        (before.id != after.id || before.kind != after.kind)) {
      return const Err(InvalidDataFailure());
    }
    if (change.op == WriteOp.delete) {
      return Ok(
        _ResolvedChange(
          change: change,
          key: '$recurringRulesCollection/${after.id}',
          documentLookups: const [baseDocumentLookups],
          placement: _Placement(
            zone: _storedRuleZone(after),
            accountId: after.accountId,
            toAccountId: after.toAccountId,
          ),
        ),
      );
    }
    if (validateRecurringRule(after) case Err(:final error)) return Err(error);
    final refs = [after.accountId, ?after.toAccountId];
    var private = false;
    for (final accountId in refs) {
      final account = accountLookup(accountId);
      if (account == null) return const Err(NotFoundFailure());
      switch (account.visibility) {
        case SharedVisibility():
          break;
        case PrivateVisibility(:final membershipId)
            when membershipId == this.membershipId:
          private = true;
        case PrivateVisibility():
          return const Err(PermissionDeniedFailure());
      }
    }
    final zone = private ? membershipId : null;
    if (before != null && _storedRuleZone(before) != zone) {
      return const Err(InvalidDataFailure());
    }
    final lookupsPerRef = zone == null ? 1 : 2;
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$recurringRulesCollection/${after.id}',
        documentLookups: [baseDocumentLookups + lookupsPerRef * refs.length],
        placement: _Placement(
          zone: zone,
          accountId: after.accountId,
          toAccountId: after.toAccountId,
        ),
      ),
    );
  }

  /// The zone of a stored [rule]: the writer's private zone when its account
  /// or destination is a fund of the writer the lookup has, the shared book
  /// otherwise. Never fails, see [_resolveRuleChange].
  String? _storedRuleZone(RecurringRule rule) {
    for (final accountId in [rule.accountId, ?rule.toAccountId]) {
      if (accountLookup(accountId)?.visibility
          case PrivateVisibility(:final membershipId)
          when membershipId == this.membershipId) {
        return membershipId;
      }
    }
    return null;
  }

  /// A private gold type of the writer (Story 16.1, AD-31): create or
  /// update, valid label and price, the code and unit unchanged, private to
  /// the writer ([PermissionDeniedFailure] for another member's). The rules
  /// read no other document.
  Result<_ResolvedChange, Failure> _resolveGoldTypeChange(
    PrivateGoldTypeChange change,
  ) {
    final after = change.after;
    final before = change.before;
    if ((change.op == WriteOp.update) != (before != null) ||
        (change.op != WriteOp.create && change.op != WriteOp.update)) {
      return const Err(InvalidDataFailure());
    }
    final visibility = after.visibility;
    if (visibility is! PrivateGoldType ||
        visibility.membershipId != membershipId) {
      return const Err(PermissionDeniedFailure());
    }
    final parsed = parseCurrencyCode(after.code);
    if (parsed is! Ok<CurrencyCode, Failure> ||
        parsed.value is! GoldCurrencyCode ||
        (parsed.value as GoldCurrencyCode).unit != after.unit) {
      return const Err(InvalidDataFailure());
    }
    final label = after.label;
    if (label.trim() != label ||
        label.isEmpty ||
        label.runes.length > maxGoldLabelLength ||
        normalizeRateInput(after.fxToMain) != after.fxToMain) {
      return const Err(InvalidDataFailure());
    }
    if (before != null &&
        (before.code != after.code ||
            before.unit != after.unit ||
            before.visibility != after.visibility)) {
      return const Err(InvalidDataFailure());
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$currenciesCollection/${after.code}',
        documentLookups: const [baseDocumentLookups],
        placement: _Placement(zone: membershipId, accountId: after.code),
      ),
    );
  }

  /// The zone document of the writer only; it names a fund the rules check
  /// with `existsAfter`.
  Result<_ResolvedChange, Failure> _resolveZoneChange(
    PrivateZoneChange change,
  ) {
    final after = change.after;
    final before = change.before;
    if ((change.op == WriteOp.update) != (before != null) ||
        (change.op != WriteOp.create && change.op != WriteOp.update)) {
      return const Err(InvalidDataFailure());
    }
    if (before != null && before.membershipId != after.membershipId) {
      return const Err(InvalidDataFailure());
    }
    if (after.membershipId != membershipId) {
      return const Err(PermissionDeniedFailure());
    }
    final fundId = after.defaultReceivingFundId;
    if (fundId != null && (fundId.isEmpty || fundId.contains('/'))) {
      return const Err(InvalidDataFailure());
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$privateCollection/$membershipId',
        documentLookups: [zoneDocumentLookups(fundId)],
        placement: _Placement(zone: membershipId, accountId: membershipId),
      ),
    );
  }

  /// A pin or repin of a transfer side of the writer's private zone
  /// (Story 6.3): its fund must be a private fund of the writer the lookup
  /// has ([NotFoundFailure] when it has none, [PermissionDeniedFailure] for
  /// a shared account or another member's fund). A repin keeps the
  /// transfer and the side. What the fund receives goes with the
  /// destination only, both fields or neither, above zero at a valid rate.
  Result<_ResolvedChange, Failure> _resolveSideChange(
    TransferSideChange change,
  ) {
    final after = change.after;
    final before = change.before;
    if ((change.op == WriteOp.repin) != (before != null) ||
        (change.op != WriteOp.create && change.op != WriteOp.repin)) {
      return const Err(InvalidDataFailure());
    }
    if (before != null &&
        (before.transactionId != after.transactionId ||
            before.side != after.side)) {
      return const Err(InvalidDataFailure());
    }
    final fundId = after.fundId;
    if (fundId.isEmpty ||
        fundId.contains('/') ||
        after.transactionId.isEmpty ||
        after.transactionId.contains('/')) {
      return const Err(InvalidDataFailure());
    }
    final toAmount = after.toAmount;
    final toFxToMain = after.toFxToMain;
    final receivedValid = toAmount == null
        ? toFxToMain == null
        : after.side == FundSide.dest &&
              toAmount.minor > 0 &&
              toFxToMain != null &&
              isValidRate(toFxToMain);
    if (!receivedValid) return const Err(InvalidDataFailure());
    final fund = accountLookup(fundId);
    if (fund == null) return const Err(NotFoundFailure());
    switch (fund.visibility) {
      case PrivateVisibility(:final membershipId)
          when membershipId == this.membershipId:
        break;
      case _:
        return const Err(PermissionDeniedFailure());
    }
    return Ok(
      _ResolvedChange(
        change: change,
        key: '$transferSidesCollection/${after.transactionId}',
        documentLookups: const [transferSideLookups],
        placement: _Placement(zone: membershipId, accountId: fundId),
      ),
    );
  }

  /// Where [transaction] is stored and how its sides are written.
  Result<_Placement, Failure> _place(Transaction transaction) {
    switch (transaction) {
      case Income(:final account) || Expense(:final account):
        final side = _resolveSide(account);
        switch (side) {
          case Err(:final error):
            return Err(error);
          case Ok(value: _MySide(:final accountId)):
            return Ok(_Placement(zone: membershipId, accountId: accountId));
          case Ok(value: _SharedSide(:final accountId)):
            return Ok(
              _Placement(zone: null, accountId: accountId, refLookups: 1),
            );
          case Ok(value: _OtherFundSide()):
            // validateTransaction refuses a fund alias on income or expense.
            return const Err(InvalidDataFailure());
        }
      case Transfer(:final from, :final to):
        final source = _resolveSide(from);
        if (source case Err(:final error)) return Err(error);
        final dest = _resolveSide(to);
        if (dest case Err(:final error)) return Err(error);
        final sourceSide = (source as Ok<_Side, Failure>).value;
        final destSide = (dest as Ok<_Side, Failure>).value;
        // Only the fund's owner moves money out of a private fund.
        if (sourceSide is _OtherFundSide) {
          return const Err(PermissionDeniedFailure());
        }
        if (sourceSide is _MySide && destSide is _MySide) {
          return Ok(
            _Placement(
              zone: membershipId,
              accountId: sourceSide.accountId,
              toAccountId: destSide.accountId,
            ),
          );
        }
        final privateSide = switch ((sourceSide, destSide)) {
          (_MySide(:final accountId), _) => (TransferSide.source, accountId),
          (_, _MySide(:final accountId)) => (TransferSide.dest, accountId),
          _ => null,
        };
        return Ok(
          _Placement(
            zone: null,
            accountId: _storedInSharedBook(sourceSide),
            toAccountId: _storedInSharedBook(destSide),
            refLookups: _lookupsOf(sourceSide) + _lookupsOf(destSide),
            privateSide: privateSide,
          ),
        );
    }
  }

  /// The gold a transfer puts into the writer's private fund and its price,
  /// when [placement] has a private fund on the destination side and the
  /// transfer's `toAmount` is in a gold code; `null` otherwise.
  (Money, String)? _goldReceivedInFund(
    Transaction transaction,
    _Placement placement,
  ) {
    if (placement.privateSide?.$1 != TransferSide.dest) return null;
    return switch (transaction) {
      Transfer(:final toAmount?, :final toFxToMain?)
          when isGoldCode(toAmount.currency) =>
        (toAmount, toFxToMain),
      _ => null,
    };
  }

  /// [transaction] as the shared book stores it: without what a private
  /// gold fund receives ([_goldReceivedInFund]).
  Transaction _withoutGoldInFund(
    Transaction transaction,
    _Placement placement,
  ) => _goldReceivedInFund(transaction, placement) == null
      ? transaction
      : (transaction as Transfer).copyWith(toAmount: null, toFxToMain: null);

  String _storedInSharedBook(_Side side) => switch (side) {
    _SharedSide(:final accountId) => accountId,
    _MySide() => privateFundAlias(membershipId),
    _OtherFundSide(:final membershipId) => privateFundAlias(membershipId),
  };

  /// The rules check a real account with `exists()`, and another member's
  /// fund with a `memberships` read and a `members` read (whether the
  /// member takes private transfers, Story 6.3); the writer's own alias
  /// costs nothing.
  static int _lookupsOf(_Side side) => switch (side) {
    _SharedSide() => 1,
    _OtherFundSide() => 2,
    _MySide() => 0,
  };

  Result<_Side, Failure> _resolveSide(AccountRef ref) {
    switch (ref) {
      case Owned(:final accountId):
        final account = accountLookup(accountId);
        if (account == null) return const Err(NotFoundFailure());
        return switch (account.visibility) {
          SharedVisibility() => Ok(_SharedSide(accountId)),
          PrivateVisibility(:final membershipId)
              when membershipId == this.membershipId =>
            Ok(_MySide(accountId)),
          PrivateVisibility() => const Err(PermissionDeniedFailure()),
        };
      case PrivateFundOf(:final membershipId):
        // The writer's own funds are always named by their account ID.
        if (membershipId == this.membershipId) {
          return const Err(InvalidDataFailure());
        }
        return Ok(_OtherFundSide(membershipId));
    }
  }

  PlannedBatch _materialize(List<_ResolvedOperation> operations, DateTime now) {
    final writeId = newWriteId();
    final editedAt = DateTime.fromMillisecondsSinceEpoch(
      now.millisecondsSinceEpoch,
      isUtc: true,
    );
    final writes = <PlannedWrite>[];
    final changes = <LedgerChange>[];
    var lookups = 0;
    for (final operation in operations) {
      lookups += operation.lookups;
      for (final resolved in operation.changes) {
        final stamp = WriteStamp(
          writeOp: resolved.change.op,
          writeId: writeId,
          editedAt: editedAt,
          updatedBy: uid,
        );
        switch (resolved.change) {
          case final TransactionChange change:
            changes.add(_writeTransaction(change, resolved, stamp, writes));
          case final AccountChange change:
            changes.add(_writeAccount(change, resolved, stamp, writes));
          case final AccountGroupChange change:
            changes.add(_writeGroup(change, resolved, stamp, writes));
          case final CategoryChange change:
            changes.add(_writeCategory(change, stamp, writes));
          case final TemplateChange change:
            changes.add(_writeTemplate(change, resolved, stamp, writes));
          case final RecurringRuleChange change:
            changes.add(_writeRule(change, resolved, stamp, writes));
          case final BudgetChange change:
            changes.add(_writeBudget(change, stamp, writes));
          case final AttachmentChange change:
            changes.add(_writeAttachment(change, resolved, stamp, writes));
          case final DayNoteChange change:
            changes.add(_writeDayNote(change, stamp, writes));
          case final EventChange change:
            changes.add(_writeEvent(change, stamp, writes));
          case final EventGuestChange change:
            changes.add(_writeEventGuest(change, stamp, writes));
          case final InstallmentPlanChange change:
            changes.add(_writePlan(change, stamp, writes));
          case final PrivateZoneChange change:
            changes.add(_writeZone(change, stamp, writes, householdId, uid));
          case final PrivateGoldTypeChange change:
            changes.add(_writeGoldType(change, writes, householdId));
          case final TransferSideChange change:
            changes.add(_writeSide(change, stamp, writes));
        }
      }
    }
    return PlannedBatch(
      writeId: writeId,
      editedAt: editedAt,
      writes: List.unmodifiable(writes),
      changes: List.unmodifiable(changes),
      lookups: lookups,
    );
  }

  String _path(String? zone, String collection, String id) =>
      '${ledgerZonePath(householdId, zone)}/$collection/$id';

  TransactionChange _writeTransaction(
    TransactionChange change,
    _ResolvedChange resolved,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    if (change.op == WriteOp.moveIn) {
      return _writeMove(change, resolved, stamp, writes);
    }
    final placement = resolved.placement;
    final editedAt = stamp.editedAt;
    final creates = change.op == WriteOp.create;
    // The rules take only the caller as creator, and the server keeps the
    // stored `created_by` / `created_at`; a create stamps both, any other
    // write keeps those of `before` and does not send them. The one
    // exception: a recurring transaction is created by the creator of its
    // rule (Story 8.2), when the rule names one.
    final kept = change.before ?? change.after;
    final byRule =
        change.after.origin == TransactionOrigin.recurring &&
        change.after.createdBy.isNotEmpty;
    // A skipped occurrence (Story 8.3) is created already deleted, at the
    // time of the write.
    final skipStub =
        creates &&
        change.after.origin == TransactionOrigin.recurring &&
        change.after.deletedAt != null;
    final stamped = change.after.copyWith(
      editedAt: editedAt,
      updatedBy: uid,
      deletedAt: change.op == WriteOp.delete || skipStub ? editedAt : null,
      createdBy: creates
          ? (byRule ? change.after.createdBy : uid)
          : kept.createdBy,
      createdAt: creates ? editedAt : kept.createdAt,
    );
    final path = _path(placement.zone, transactionsCollection, stamped.id);
    // What a private gold fund receives is not for the shared book (Story
    // 16.2, AD-31): the gold code, the quantity and the price live in the
    // transfer side only, so the shared document and its history name
    // nothing of the fund's gold type.
    final goldInFund = _goldReceivedInFund(stamped, placement);
    // An edit that drops the gold must clear it from the side too.
    final hadGoldInFund =
        change.before != null &&
        _goldReceivedInFund(change.before!, placement) != null;
    TransactionDto dtoOf(Transaction transaction, _Placement placement) =>
        TransactionDto.fromTransaction(
          _withoutGoldInFund(transaction, placement),
          accountId: placement.accountId,
          toAccountId: placement.toAccountId,
          stamp: stamp,
        );
    final dto = dtoOf(stamped, placement);
    switch (change.op) {
      case WriteOp.create:
        writes.add(PlannedWrite(path: path, data: dto.toMap(), merge: false));
        final privateSide = placement.privateSide;
        if (privateSide != null) {
          final (side, fundId) = privateSide;
          writes.add(
            PlannedWrite(
              path: _path(membershipId, transferSidesCollection, stamped.id),
              data: TransferSideDto(
                id: stamped.id,
                side: side,
                fundId: fundId,
                toAmount: goldInFund?.$1.minor,
                toCurrency: goldInFund?.$1.currency,
                toFxToMain: goldInFund?.$2,
                createdBy: uid,
                createdAt: editedAt,
                stamp: stamp,
              ).toMap(),
              merge: false,
            ),
          );
        }
      case WriteOp.update:
        writes.add(
          PlannedWrite(
            path: path,
            data: dto.toMap()
              ..remove(LedgerFields.createdBy)
              ..remove(LedgerFields.createdAt),
            merge: true,
          ),
        );
        if ((goldInFund != null || hadGoldInFund) &&
            placement.privateSide != null) {
          // The quantity and the price of the gold the fund receives follow
          // the edit, as a repin of the transfer side.
          final (side, fundId) = placement.privateSide!;
          writes.add(
            PlannedWrite(
              path: _path(membershipId, transferSidesCollection, stamped.id),
              data:
                  TransferSideDto(
                      id: stamped.id,
                      side: side,
                      fundId: fundId,
                      toAmount: goldInFund?.$1.minor,
                      toCurrency: goldInFund?.$1.currency,
                      toFxToMain: goldInFund?.$2,
                      createdBy: uid,
                      createdAt: editedAt,
                      stamp: WriteStamp(
                        writeOp: WriteOp.repin,
                        writeId: stamp.writeId,
                        editedAt: stamp.editedAt,
                        updatedBy: stamp.updatedBy,
                      ),
                    ).repinMap()
                    ..remove(LedgerFields.createdBy)
                    ..remove(LedgerFields.createdAt),
              merge: true,
            ),
          );
        }
      case _:
        writes.add(
          PlannedWrite(
            path: path,
            data: {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
            merge: true,
          ),
        );
    }
    if (resolved.hasHistory) {
      // A create (a fee added by an edit of its transfer) has no `before`.
      final before = creates ? null : (change.before ?? change.after);
      final historyId = companionId(stamped.id, 'history:${stamp.writeId}');
      writes.add(
        PlannedWrite(
          path: _path(placement.zone, historyCollection, historyId),
          data: HistoryDto(
            id: historyId,
            transactionId: stamped.id,
            before: before == null
                ? null
                : dtoOf(
                    before,
                    resolved.beforePlacement ?? placement,
                  ).content(),
            after: dto.content(),
            createdBy: uid,
            createdAt: editedAt,
            stamp: stamp,
            via: change.via,
          ).toMap(),
          merge: false,
        ),
      );
    }
    return TransactionChange(
      change.op,
      before: change.before,
      after: stamped,
      via: change.via,
    );
  }

  /// The writes of the move [change] (Story 6.5, AD-22), in this order:
  ///
  /// 1. the transaction in its new zone, the whole document (`merge:
  ///    false`) with `created_by` and `created_at` of `before`: `write_op`
  ///    `move_in` when [TransactionChange.overTombstone], otherwise
  ///    `create`; its sides aliased for that zone (`pf:{me}` in the shared
  ///    book, real IDs in the private zone);
  /// 2. the tombstone where it was (`merge: false`): only `id`, `kind`,
  ///    `created_by`, `created_at`, `moved: true`, `deleted_at` (the
  ///    batch's `edited_at`) and the protocol fields, `write_op` `move_out`;
  /// 3. one edit history entry in the new zone with the `write_op` of the
  ///    new document: with `before` (real IDs) into the private zone,
  ///    without into the shared book, whose readers must not see what was
  ///    private. The history of the old zone stays there.
  TransactionChange _writeMove(
    TransactionChange change,
    _ResolvedChange resolved,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final before = change.before!;
    final placement = resolved.placement;
    final from = resolved.beforePlacement!;
    final editedAt = stamp.editedAt;
    final stamped = change.after.copyWith(
      editedAt: editedAt,
      updatedBy: uid,
      deletedAt: null,
      createdBy: before.createdBy,
      createdAt: before.createdAt,
    );
    WriteStamp stampOf(WriteOp op) => WriteStamp(
      writeOp: op,
      writeId: stamp.writeId,
      editedAt: editedAt,
      updatedBy: stamp.updatedBy,
    );
    final inStamp = stampOf(
      change.overTombstone ? WriteOp.moveIn : WriteOp.create,
    );
    final dto = TransactionDto.fromTransaction(
      stamped,
      accountId: placement.accountId,
      toAccountId: placement.toAccountId,
      stamp: inStamp,
    );
    writes
      ..add(
        PlannedWrite(
          path: _path(placement.zone, transactionsCollection, stamped.id),
          data: dto.toMap(),
          merge: false,
        ),
      )
      ..add(
        PlannedWrite(
          path: _path(from.zone, transactionsCollection, stamped.id),
          data: {
            LedgerFields.id: stamped.id,
            TransactionFields.kind: stamped.kind.wireName,
            LedgerFields.createdBy: before.createdBy,
            LedgerFields.createdAt: before.createdAt.toUtc(),
            LedgerFields.moved: true,
            LedgerFields.deletedAt: editedAt,
            ...stampOf(WriteOp.moveOut).toMap(),
          },
          merge: false,
        ),
      );
    // Into the private zone, `before` holds the real IDs of that zone.
    final beforeContent = placement.zone == null
        ? null
        : TransactionDto.fromTransaction(
            before,
            accountId: _realId(before, source: true),
            toAccountId: before is Transfer
                ? _realId(before, source: false)
                : null,
            stamp: inStamp,
          ).content();
    final historyId = companionId(stamped.id, 'history:${stamp.writeId}');
    writes.add(
      PlannedWrite(
        path: _path(placement.zone, historyCollection, historyId),
        data: HistoryDto(
          id: historyId,
          transactionId: stamped.id,
          before: beforeContent,
          after: dto.content(),
          createdBy: uid,
          createdAt: editedAt,
          stamp: inStamp,
        ).toMap(),
        merge: false,
      ),
    );
    return TransactionChange.move(
      before: before,
      after: stamped,
      overTombstone: change.overTombstone,
    );
  }

  /// The real account ID of the account of [transaction] (the source of a
  /// transfer when [source]), its destination otherwise. A move never has a
  /// `PrivateFundOf` side ([_place] refuses another member's fund as a
  /// source, and [_movable] as any side in the shared book).
  static String _realId(Transaction transaction, {required bool source}) {
    final side = switch (transaction) {
      Income(:final account) || Expense(:final account) => account,
      Transfer(:final from, :final to) => source ? from : to,
    };
    return switch (side) {
      Owned(:final accountId) => accountId,
      PrivateFundOf(:final membershipId) => privateFundAlias(membershipId),
    };
  }

  /// The `transfer_sides` write of [change] in the writer's private zone
  /// (Story 6.3): a create sets the whole document, stamping who and when;
  /// a repin merges the whole document with `id`, `side`, `created_by` and
  /// `created_at` of `before`, and every `to_*` field (`null` when not
  /// set). A side has no edit history.
  TransferSideChange _writeSide(
    TransferSideChange change,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final before = change.before;
    final after = change.after;
    final stamped = before == null
        ? TransferSidePin(
            transactionId: after.transactionId,
            side: after.side,
            fundId: after.fundId,
            toAmount: after.toAmount,
            toFxToMain: after.toFxToMain,
            createdBy: uid,
            createdAt: stamp.editedAt,
          )
        : before.repinned(
            fundId: after.fundId,
            toAmount: after.toAmount,
            toFxToMain: after.toFxToMain,
          );
    final dto = TransferSideDto.fromPin(stamped, stamp: stamp);
    writes.add(
      PlannedWrite(
        path: _path(
          membershipId,
          transferSidesCollection,
          stamped.transactionId,
        ),
        data: before == null ? dto.toMap() : dto.repinMap(),
        merge: before != null,
      ),
    );
    return before == null
        ? TransferSideChange.create(stamped)
        : TransferSideChange.repin(before: before, after: stamped);
  }

  AccountChange _writeAccount(
    AccountChange change,
    _ResolvedChange resolved,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final stamped = change.after.copyWith(
      deletedAt: change.op == WriteOp.delete ? editedAt : null,
    );
    final path = _path(resolved.placement.zone, accountsCollection, stamped.id);
    final data = switch (change.op) {
      WriteOp.create => AccountDto.fromAccount(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      WriteOp.update => AccountDto.fromAccount(stamped, stamp: stamp).toMap(),
      _ => {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
    };
    writes.add(
      PlannedWrite(path: path, data: data, merge: change.op != WriteOp.create),
    );
    return AccountChange(change.op, before: change.before, after: stamped);
  }

  /// The `account_groups` write of [change]: as for an account, a create
  /// sets the whole document, an update merges the whole DTO, and delete
  /// and restore change only `deleted_at` and the protocol fields. Groups
  /// have no edit history.
  AccountGroupChange _writeGroup(
    AccountGroupChange change,
    _ResolvedChange resolved,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final stamped = change.after.copyWith(
      deletedAt: change.op == WriteOp.delete ? editedAt : null,
    );
    final path = _path(
      resolved.placement.zone,
      accountGroupsCollection,
      stamped.id,
    );
    final data = switch (change.op) {
      WriteOp.create => AccountGroupDto.fromGroup(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      // A type this app does not know reads as `null`: leave the stored
      // one alone rather than clear it.
      WriteOp.update =>
        AccountGroupDto.fromGroup(stamped, stamp: stamp).toMap()..removeWhere(
          (key, value) =>
              key == AccountGroupFields.defaultForType && value == null,
        ),
      _ => {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
    };
    writes.add(
      PlannedWrite(path: path, data: data, merge: change.op != WriteOp.create),
    );
    return AccountGroupChange(change.op, before: change.before, after: stamped);
  }

  /// The `categories` write of [change]: as for a group, a create sets the
  /// whole document, an update merges the whole DTO, and delete and
  /// restore change only `deleted_at`, `replaced_by` (Story 3.18) and the
  /// protocol fields. Categories have no edit history.
  CategoryChange _writeCategory(
    CategoryChange change,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final stamped = change.after.copyWith(
      deletedAt: change.op == WriteOp.delete ? editedAt : null,
      // Only a delete names the category that takes over (Story 3.18).
      replacedBy: change.op == WriteOp.delete ? change.after.replacedBy : null,
    );
    final path = _path(null, categoriesCollection, stamped.id);
    final data = switch (change.op) {
      WriteOp.create => CategoryDto.fromCategory(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      WriteOp.update => CategoryDto.fromCategory(stamped, stamp: stamp).toMap(),
      _ => {
        LedgerFields.deletedAt: stamped.deletedAt,
        CategoryFields.replacedBy: stamped.replacedBy,
        ...stamp.toMap(),
      },
    };
    writes.add(
      PlannedWrite(path: path, data: data, merge: change.op != WriteOp.create),
    );
    return CategoryChange(change.op, before: change.before, after: stamped);
  }

  /// The `budgets` write of [change]: as for a category, a create sets the
  /// whole document, an update merges the whole DTO, and a delete changes
  /// only `deleted_at` and the protocol fields. Budgets have no edit history.
  BudgetChange _writeBudget(
    BudgetChange change,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final stamped = change.after.withDeletedAt(
      change.op == WriteOp.delete ? editedAt : null,
    );
    final path = _path(null, budgetsCollection, stamped.id);
    final data = switch (change.op) {
      WriteOp.create => BudgetDto.fromBudget(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      WriteOp.update => BudgetDto.fromBudget(stamped, stamp: stamp).toMap(),
      _ => {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
    };
    writes.add(
      PlannedWrite(path: path, data: data, merge: change.op != WriteOp.create),
    );
    return BudgetChange(change.op, before: change.before, after: stamped);
  }

  /// The `day_notes` write of [change]: a create sets the whole document, an
  /// update merges the whole DTO, and a delete changes only `deleted_at` and
  /// the protocol fields. Day notes have no edit history.
  DayNoteChange _writeDayNote(
    DayNoteChange change,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final stamped = change.after.stamped(
      createdBy: change.op == WriteOp.create
          ? uid
          : (change.before?.createdBy ?? change.after.createdBy),
      editedAt: editedAt,
      deletedAt: change.op == WriteOp.delete ? editedAt : null,
    );
    final path = _path(null, dayNotesCollection, stamped.id);
    final data = switch (change.op) {
      WriteOp.create => DayNoteDto.fromNote(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      WriteOp.update => DayNoteDto.fromNote(stamped, stamp: stamp).toMap(),
      _ => {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
    };
    writes.add(
      PlannedWrite(path: path, data: data, merge: change.op != WriteOp.create),
    );
    return DayNoteChange(change.op, before: change.before, after: stamped);
  }

  /// The `events` write of [change]: a create sets the whole document, an
  /// update merges the whole DTO, and a delete or restore changes only
  /// `deleted_at` and the protocol fields: one document, whatever guests or
  /// transactions refer to the event (AD-30).
  EventChange _writeEvent(
    EventChange change,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final creates = change.op == WriteOp.create;
    final stamped = change.after.copyWith(
      createdBy: creates
          ? uid
          : (change.before?.createdBy ?? change.after.createdBy),
      editedAt: editedAt,
      deletedAt: change.op == WriteOp.delete ? editedAt : null,
    );
    final path = _path(null, eventsCollection, stamped.id);
    final data = switch (change.op) {
      WriteOp.create => EventDto.fromEvent(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      WriteOp.update => EventDto.fromEvent(stamped, stamp: stamp).toMap(),
      _ => {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
    };
    writes.add(
      PlannedWrite(path: path, data: data, merge: change.op != WriteOp.create),
    );
    return EventChange(change.op, before: change.before, after: stamped);
  }

  /// The `event_guests` write of [change], like [_writeEvent].
  EventGuestChange _writeEventGuest(
    EventGuestChange change,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final creates = change.op == WriteOp.create;
    final stamped = change.after.copyWith(
      createdBy: creates
          ? uid
          : (change.before?.createdBy ?? change.after.createdBy),
      editedAt: editedAt,
      deletedAt: change.op == WriteOp.delete ? editedAt : null,
    );
    final path = _path(null, eventGuestsCollection, stamped.id);
    final data = switch (change.op) {
      WriteOp.create => EventGuestDto.fromGuest(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      WriteOp.update => EventGuestDto.fromGuest(stamped, stamp: stamp).toMap(),
      _ => {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
    };
    writes.add(
      PlannedWrite(path: path, data: data, merge: change.op != WriteOp.create),
    );
    return EventGuestChange(change.op, before: change.before, after: stamped);
  }

  /// The `attachments` write of [change], in the zone resolved: a create
  /// sets the whole document, with the zone's path and the writer as
  /// creator; an update merges the whole DTO; a delete changes only
  /// `deleted_at` and the protocol fields. Photos have no edit history.
  AttachmentChange _writeAttachment(
    AttachmentChange change,
    _ResolvedChange resolved,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final zone = resolved.placement.zone;
    final creates = change.op == WriteOp.create;
    final stamped = change.after.copyWith(
      path: creates
          ? attachmentStoragePath(householdId, zone, change.after.id)
          : change.after.path,
      membershipId: zone,
      setZone: true,
      createdBy: creates ? uid : (change.before ?? change.after).createdBy,
      editedAt: editedAt,
      deletedAt: change.op == WriteOp.delete ? editedAt : null,
      clearDeletedAt: change.op != WriteOp.delete,
    );
    final data = switch (change.op) {
      WriteOp.create => AttachmentDto.fromAttachment(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      WriteOp.update => AttachmentDto.fromAttachment(
        stamped,
        stamp: stamp,
      ).toMap(),
      _ => {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
    };
    writes.add(
      PlannedWrite(
        path: _path(zone, attachmentsCollection, stamped.id),
        data: data,
        merge: !creates,
      ),
    );
    return AttachmentChange(change.op, before: change.before, after: stamped);
  }

  /// The `installment_plans` write of [change]: as for a category, a create
  /// sets the whole document, an update merges the whole DTO, and a delete
  /// changes only `deleted_at` and the protocol fields. Plans have no edit
  /// history of their own (it attaches to the expense, AD-8).
  InstallmentPlanChange _writePlan(
    InstallmentPlanChange change,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final stamped = change.after.withDeletedAt(
      change.op == WriteOp.delete ? editedAt : null,
    );
    final path = _path(null, installmentPlansCollection, stamped.id);
    final data = switch (change.op) {
      WriteOp.create => InstallmentPlanDto.fromPlan(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      WriteOp.update => InstallmentPlanDto.fromPlan(
        stamped,
        stamp: stamp,
      ).toMap(),
      _ => {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
    };
    writes.add(
      PlannedWrite(path: path, data: data, merge: change.op != WriteOp.create),
    );
    return InstallmentPlanChange(
      change.op,
      before: change.before,
      after: stamped,
    );
  }

  /// The `recurring_rules` write of [change], in the shared book or the
  /// writer's private zone as resolved: a create sets the whole document
  /// (stamping `created_by` and `created_at`), an update merges the whole
  /// DTO, and a delete changes only `deleted_at` and the protocol fields.
  RecurringRuleChange _writeRule(
    RecurringRuleChange change,
    _ResolvedChange resolved,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final creates = change.op == WriteOp.create;
    final stamped = change.after.copyWith(
      createdBy: creates ? uid : (change.before ?? change.after).createdBy,
      deletedAt: change.op == WriteOp.delete ? editedAt : null,
    );
    final path = _path(
      resolved.placement.zone,
      recurringRulesCollection,
      stamped.id,
    );
    final data = switch (change.op) {
      WriteOp.create => RecurringRuleDto.fromRule(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      WriteOp.update => RecurringRuleDto.fromRule(
        stamped,
        stamp: stamp,
      ).toMap(),
      _ => {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
    };
    writes.add(
      PlannedWrite(path: path, data: data, merge: change.op != WriteOp.create),
    );
    return RecurringRuleChange(
      change.op,
      before: change.before,
      after: stamped,
    );
  }

  /// The `templates` write of [change], in the shared book or the writer's
  /// private zone as resolved: as for a category, a create sets the whole
  /// document, an update merges the whole DTO, and a delete changes only
  /// `deleted_at` and the protocol fields. Templates have no edit history
  /// and no restore.
  TemplateChange _writeTemplate(
    TemplateChange change,
    _ResolvedChange resolved,
    WriteStamp stamp,
    List<PlannedWrite> writes,
  ) {
    final editedAt = stamp.editedAt;
    final stamped = change.after.copyWith(
      deletedAt: change.op == WriteOp.delete ? editedAt : null,
    );
    final path = _path(
      resolved.placement.zone,
      templatesCollection,
      stamped.id,
    );
    final data = switch (change.op) {
      WriteOp.create => TemplateDto.fromTemplate(
        stamped,
        stamp: stamp,
        createdBy: uid,
        createdAt: editedAt,
      ).toMap(),
      WriteOp.update => TemplateDto.fromTemplate(stamped, stamp: stamp).toMap(),
      _ => {LedgerFields.deletedAt: stamped.deletedAt, ...stamp.toMap()},
    };
    writes.add(
      PlannedWrite(path: path, data: data, merge: change.op != WriteOp.create),
    );
    return TemplateChange(change.op, before: change.before, after: stamped);
  }
}

/// The write of the private zone document `private/{membershipId}`
/// (Story 6.1): a create sets the whole document, an update merges only the
/// fund and the protocol fields. The document has no edit history.
PrivateZoneChange _writeZone(
  PrivateZoneChange change,
  WriteStamp stamp,
  List<PlannedWrite> writes,
  String householdId,
  String uid,
) {
  final zone = change.after;
  final creates = change.op == WriteOp.create;
  final dto = PrivateZoneDto(
    id: zone.membershipId,
    defaultReceivingFundId: zone.defaultReceivingFundId,
    createdBy: creates ? uid : null,
    createdAt: creates ? stamp.editedAt : null,
    stamp: stamp,
  );
  writes.add(
    PlannedWrite(
      path: ledgerZonePath(householdId, zone.membershipId),
      data: creates ? dto.createMap() : dto.updateMap(),
      merge: !creates,
    ),
  );
  return change;
}

/// The write of a private gold type: `private/{membershipId}/currencies/
/// {code}`, a create sets the whole document and an update merges what may
/// change. No protocol fields, no edit history.
PrivateGoldTypeChange _writeGoldType(
  PrivateGoldTypeChange change,
  List<PlannedWrite> writes,
  String householdId,
) {
  final type = change.after;
  final visibility = type.visibility as PrivateGoldType;
  final creates = change.op == WriteOp.create;
  writes.add(
    PlannedWrite(
      path:
          '${ledgerZonePath(householdId, visibility.membershipId)}'
          '/$currenciesCollection/${type.code}',
      data: creates
          ? goldTypeCreateMap(type, serverUpdatedAt: serverTime)
          : goldTypeUpdateMap(type, serverUpdatedAt: serverTime),
      merge: !creates,
    ),
  );
  return change;
}

/// A side of a transaction once its account is known.
sealed class _Side {
  const new();
}

/// An account of the shared book.
final class _SharedSide extends _Side {
  const new(this.accountId);
  final String accountId;
}

/// A private fund of the writer.
final class _MySide extends _Side {
  const new(this.accountId);
  final String accountId;
}

/// The private fund of another member, known only by its membership.
final class _OtherFundSide extends _Side {
  const new(this.membershipId);
  final String membershipId;
}

/// Where a document is stored and, for a transaction, what its account
/// fields hold.
@immutable
final class _Placement {
  const new({
    required this.zone,
    required this.accountId,
    this.toAccountId,
    this.refLookups = 0,
    this.privateSide,
  });

  /// The membership of the private zone, or `null` for the shared book.
  final String? zone;

  /// The stored `account_id` (or the account's own ID).
  final String accountId;

  /// The stored `to_account_id`.
  final String? toAccountId;

  /// The lookups the rules make to check the account fields in the shared
  /// book.
  final int refLookups;

  /// For a transfer between the shared book and one of the writer's funds:
  /// the side the fund is on and its real ID.
  final (TransferSide, String)? privateSide;

  /// Whether an update from [before] keeps the zone, the writer's fund
  /// behind its `pf:` side, and every `pf:` side as it was. Changing the
  /// zone is a move (Story 6.5); changing the fund behind a `pf:` side is a
  /// repin of its transfer side (Story 6.3), and adding or dropping a `pf:`
  /// side in the shared book is not taken.
  bool keepsZoneOf(_Placement before) {
    if (zone != before.zone || privateSide != before.privateSide) return false;
    bool keepsAlias(String? now, String? was) =>
        now == was ||
        !((now?.startsWith(privateFundPrefix) ?? false) ||
            (was?.startsWith(privateFundPrefix) ?? false));
    return keepsAlias(accountId, before.accountId) &&
        keepsAlias(toAccountId, before.toAccountId);
  }
}

/// One change with its zone and the lookups of each document it writes.
final class _ResolvedChange {
  new({
    required this.change,
    required this.key,
    required this.documentLookups,
    required this.placement,
    this.beforePlacement,
    this.hasHistory = false,
  });

  final LedgerChange change;

  /// `{collection}/{id}`: the same document may appear once per write.
  final String key;
  final List<int> documentLookups;
  final _Placement placement;
  final _Placement? beforePlacement;

  /// Whether the write of a transaction change gets an edit history entry.
  final bool hasHistory;

  int get lookups => documentLookups.fold(0, (sum, n) => sum + n);
}

/// One operation, resolved, with its total lookups.
final class _ResolvedOperation {
  new(this.changes, this.lookups);

  final List<_ResolvedChange> changes;
  final int lookups;
}
