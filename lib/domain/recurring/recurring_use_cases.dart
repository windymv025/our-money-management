// The recurring rule use cases (Story 8.1): create, edit and delete. The
// owner and editors write rules; the screen and the rules check the role.
// Its occurrences are made by the background task of Story 8.2.

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transaction_zone.dart';

/// What the recurring rule form sends to save a rule.
@immutable
final class RecurringRuleDraft {
  /// Creates a draft.
  const new({
    required this.kind,
    required this.amount,
    required this.accountId,
    required this.interval,
    required this.unit,
    required this.startOn,
    this.showMode = RecurrenceShowMode.onDay,
    this.toAccountId,
    this.categoryId,
    this.note = '',
    this.tags = const [],
  });

  /// Income, expense or transfer; fixed once the rule exists.
  final TransactionKind kind;

  /// What each occurrence moves.
  final Money amount;

  /// The account of an income or expense, the source of a transfer.
  final String accountId;

  /// The destination of a transfer.
  final String? toAccountId;

  /// The category of an income or expense.
  final String? categoryId;

  /// The note as typed; trimmed when saved.
  final String note;

  /// The tags as typed; trimmed, blanks and repeats dropped when saved.
  final List<String> tags;

  /// Repeat every this many [unit]s.
  final int interval;

  /// The unit of [interval].
  final RecurrenceUnit unit;

  /// The day of the first occurrence.
  final CalendarDay startOn;

  /// When an occurrence shows up.
  final RecurrenceShowMode showMode;
}

/// The recurring rules that are not deleted, in order: by start day, then ID.
List<RecurringRule> liveRecurringRules(LedgerSnapshot snapshot) =>
    List.unmodifiable(
      snapshot.recurringRules.where((rule) => rule.deletedAt == null).toList()
        ..sort((a, b) {
          final byStart = a.startOn.compareTo(b.startOn);
          return byStart != 0 ? byStart : a.id.compareTo(b.id);
        }),
    );

/// The live rule [id] of [snapshot]: [NotFoundFailure] when there is none,
/// [InvalidDataFailure] when it is deleted.
Result<RecurringRule, Failure> _liveRule(LedgerSnapshot snapshot, String id) {
  final rule = snapshot.recurringRule(id);
  if (rule == null) return const Err(NotFoundFailure());
  if (rule.deletedAt != null) return const Err(InvalidDataFailure());
  return Ok(rule);
}

/// The account [id] when a rule may use it: one a new transaction may use,
/// or one of [kept] (the accounts the rule has now) as long as it is not
/// deleted. It is an account of the shared book or a private fund of the
/// signed-in member (the snapshot holds no other member's funds).
Account? _ruleAccount(LedgerSnapshot snapshot, String id, Set<String> kept) {
  final account =
      pickableAccount(snapshot, id) ??
      (kept.contains(id) ? snapshot.account(id) : null);
  if (account == null || account.deletedAt != null) return null;
  return account;
}

/// Whether [rule] lives in the private zone of the signed-in member: its
/// account or its destination is one of their private funds.
bool _isPrivateRule(LedgerSnapshot snapshot, RecurringRule rule) =>
    isOwnPrivate(snapshot, rule.accountId) ||
    (rule.toAccountId != null && isOwnPrivate(snapshot, rule.toAccountId!));

/// Saves a new recurring rule or the edit of one (the owner and editors).
///
/// [InvalidDataFailure], with nothing written, when:
///
/// - the shape is not valid ([validateRecurringRule]): interval, amount,
///   category and destination by kind;
/// - the kind of an edited rule changes (it never does);
/// - the account or the destination cannot be used: not one a new
///   transaction may use, unless the rule has it now, or the amount is in
///   another currency than the account, or a transfer's destination has
///   another currency than its source;
/// - the category cannot take a new transaction of the kind, unless it is
///   the one the rule has now.
///
/// A new rule has version 1 and `effectiveFrom` = its start day. An edit
/// that changes the schedule (interval, unit, start day or show mode) adds 1
/// to the version and sets `effectiveFrom` to today (the injected clock);
/// any other edit keeps both. An edit that keeps the zone updates the rule;
/// one that moves it to the other zone deletes it and creates a new rule (a
/// new ID, `effectiveFrom` today) in the other zone, in one write.
/// [NotFoundFailure] for an edited rule the snapshot does not have. Nothing is
/// written when nothing changed.
final class SaveRecurringRule {
  /// Creates the use case writing through [_writer]; [newId] makes the IDs
  /// of new rules (UUID v7 by default) and the clock tells today.
  const new(this._writer, {this._newId, this._clock});

  final LedgerWriter _writer;
  final String Function()? _newId;
  final DateTime Function()? _clock;

  /// Saves [draft] as a new rule ([ruleId] `null`) or as the edit of rule
  /// [ruleId].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required RecurringRuleDraft draft,
    String? ruleId,
  }) async {
    RecurringRule? before;
    if (ruleId != null) {
      switch (_liveRule(snapshot, ruleId)) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          before = value;
      }
      if (before.kind != draft.kind) return const Err(InvalidDataFailure());
    }

    final kept = {?before?.accountId, ?before?.toAccountId};
    final account = _ruleAccount(snapshot, draft.accountId, kept);
    if (account == null) return const Err(InvalidDataFailure());
    if (draft.amount.currency != account.currency) {
      return const Err(InvalidDataFailure());
    }
    final transfer = draft.kind == TransactionKind.transfer;
    final toAccountId = draft.toAccountId;
    if (transfer && toAccountId != null) {
      final to = _ruleAccount(snapshot, toAccountId, kept);
      if (to == null || to.currency != account.currency) {
        return const Err(InvalidDataFailure());
      }
    }
    final categoryId = draft.categoryId;
    if (!transfer &&
        categoryId != null &&
        !isKeptCategory(snapshot, categoryId, before?.categoryId) &&
        !isPickableCategory(snapshot, categoryId, draft.kind)) {
      return const Err(InvalidDataFailure());
    }

    final scheduleChanged =
        before != null &&
        (before.interval != draft.interval ||
            before.unit != draft.unit ||
            before.startOn != draft.startOn ||
            before.showMode != draft.showMode);
    final rule = RecurringRule(
      id: before?.id ?? (_newId ?? newId)(),
      kind: draft.kind,
      accountId: draft.accountId,
      amount: draft.amount,
      interval: draft.interval,
      unit: draft.unit,
      startOn: draft.startOn,
      showMode: draft.showMode,
      effectiveFrom: before == null
          ? draft.startOn
          : (scheduleChanged
                ? CalendarDay.localDateOf((_clock ?? DateTime.now)())
                : before.effectiveFrom),
      version: before == null
          ? 1
          : (scheduleChanged ? before.version + 1 : before.version),
      toAccountId: transfer ? toAccountId : null,
      categoryId: transfer ? null : categoryId,
      note: draft.note.trim(),
      tags: normalizeTags(draft.tags),
      createdBy: before?.createdBy ?? '',
    );
    if (validateRecurringRule(rule).isErr) {
      return const Err(InvalidDataFailure());
    }
    if (before == null) {
      return await _write([LedgerOperation(RecurringRuleChange.create(rule))]);
    }
    if (rule == before) return const Ok(null);
    if (_isPrivateRule(snapshot, rule) != _isPrivateRule(snapshot, before)) {
      // A rule never moves between zones: the old one is deleted and a new
      // one, with a new ID, takes its place in the other zone. It starts
      // today: the old rule's occurrences have other IDs and must not be made
      // again.
      return await _write([
        LedgerOperation(RecurringRuleChange.delete(before)),
        LedgerOperation(
          RecurringRuleChange.create(
            rule.copyWith(
              id: (_newId ?? newId)(),
              effectiveFrom: CalendarDay.localDateOf(
                (_clock ?? DateTime.now)(),
              ),
            ),
          ),
        ),
      ]);
    }
    return await _write([
      LedgerOperation(RecurringRuleChange.update(before: before, after: rule)),
    ]);
  }

  Future<Result<void, Failure>> _write(List<LedgerOperation> operations) async {
    final result = await _writer.write(operations);
    return result.map((_) {});
  }
}

/// Soft-deletes a live recurring rule (the owner and editors).
///
/// [NotFoundFailure] when the snapshot has no rule of that ID,
/// [InvalidDataFailure] when it is already deleted.
final class DeleteRecurringRule {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Deletes rule [ruleId].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String ruleId,
  }) async {
    final RecurringRule stored;
    switch (_liveRule(snapshot, ruleId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        stored = value;
    }
    final result = await _writer.write([
      LedgerOperation(RecurringRuleChange.delete(stored)),
    ]);
    return result.map((_) {});
  }
}

/// Every recurring rule use case of Story 8.1, on one writer.
final class RecurringRuleUseCases {
  /// Creates the use cases writing through [writer]; [newId] makes the IDs
  /// of new rules (UUID v7 by default) and `clock` tells today.
  new(
    LedgerWriter writer, {
    String Function()? newId,
    DateTime Function()? clock,
  }) : save = SaveRecurringRule(writer, newId: newId, clock: clock),
       delete = DeleteRecurringRule(writer);

  /// See [SaveRecurringRule].
  final SaveRecurringRule save;

  /// See [DeleteRecurringRule].
  final DeleteRecurringRule delete;
}
