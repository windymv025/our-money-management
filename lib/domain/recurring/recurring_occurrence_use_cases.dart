// Skipping or editing one coming occurrence of a recurring rule (Story 8.3).
// Both write the transaction of that occurrence under its own ID (UUID v5 of
// the rule and the day), so the background task of Story 8.2 never makes it
// again and the rest of the series stays as it is.

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/generate_recurring.dart';
import 'package:our_money/domain/recurring/recurrence.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// Writes the transaction of the occurrence of rule [ruleId] on [day] in one
/// batch, or fails with nothing written: [NotFoundFailure] for a rule the
/// snapshot does not have, [InvalidDataFailure] for a deleted rule, a day
/// that is not an occurrence of it, an occurrence that has a transaction
/// already, or a rule that cannot generate (see `recurringEligibility`, and a
/// missing rate).
Future<Result<void, Failure>> _writeOccurrence(
  LedgerWriter writer, {
  required String uid,
  required String mainCurrency,
  required LedgerSnapshot snapshot,
  required String ruleId,
  required CalendarDay day,
  required Map<String, String> rates,
  Money? amount,
  String? note,
  bool deleted = false,
}) async {
  final rule = snapshot.recurringRule(ruleId);
  if (rule == null) return const Err(NotFoundFailure());
  if (rule.deletedAt != null) return const Err(InvalidDataFailure());
  if (!occurrenceDays(rule, day).contains(day)) {
    return const Err(InvalidDataFailure());
  }
  final id = recurringOccurrenceId(rule.id, day.iso);
  if (snapshot.transaction(id) != null) return const Err(InvalidDataFailure());
  final base = recurringEligibility(snapshot, rule);
  if (base == null) return const Err(InvalidDataFailure());
  final transaction = recurringOccurrenceTransaction(
    rule,
    base,
    id,
    day,
    uid: uid,
    mainCurrency: mainCurrency,
    rates: rates,
    amount: amount,
    note: note,
    deleted: deleted,
  );
  if (transaction == null) return const Err(InvalidDataFailure());
  final result = await writer.write([
    LedgerOperation(TransactionChange.create(transaction)),
  ]);
  return result.map((_) {});
}

/// "Skip this one": creates the transaction of one occurrence already
/// deleted, so no device makes it and no period shows it; restoring it from
/// the trash brings the occurrence back. Another device that skipped it first
/// is a success too (same ID).
final class SkipRecurringOccurrence {
  /// Creates the use case writing through [_writer] for user [_uid] in a
  /// household whose main currency is [_mainCurrency].
  const new(this._writer, {required this._uid, required this._mainCurrency});

  final LedgerWriter _writer;
  final String _uid;
  final String _mainCurrency;

  /// Skips the occurrence of rule [ruleId] on [day].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String ruleId,
    required CalendarDay day,
    Map<String, String> rates = const {},
  }) => _writeOccurrence(
    _writer,
    uid: _uid,
    mainCurrency: _mainCurrency,
    snapshot: snapshot,
    ruleId: ruleId,
    day: day,
    rates: rates,
    deleted: true,
  );
}

/// "Edit this one": creates the live transaction of one occurrence with the
/// amount and note given. It carries the version of the rule, so the
/// other occurrences do not change. An amount that is zero, in another
/// currency than the rule's, or not positive for a transfer is an
/// [InvalidDataFailure].
final class EditRecurringOccurrence {
  /// Creates the use case writing through [_writer] for user [_uid] in a
  /// household whose main currency is [_mainCurrency].
  const new(this._writer, {required this._uid, required this._mainCurrency});

  final LedgerWriter _writer;
  final String _uid;
  final String _mainCurrency;

  /// Makes the occurrence of rule [ruleId] on [day] with [amount] and [note].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String ruleId,
    required CalendarDay day,
    required Money amount,
    required String note,
    Map<String, String> rates = const {},
  }) {
    final rule = snapshot.recurringRule(ruleId);
    if (rule != null &&
        (amount.minor == 0 ||
            amount.currency != rule.amount.currency ||
            (rule.kind == TransactionKind.transfer && amount.minor < 0))) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    return _writeOccurrence(
      _writer,
      uid: _uid,
      mainCurrency: _mainCurrency,
      snapshot: snapshot,
      ruleId: ruleId,
      day: day,
      rates: rates,
      amount: amount,
      note: note.trim(),
    );
  }
}

/// The use cases of one occurrence (Story 8.3) on one writer.
final class RecurringOccurrenceUseCases {
  /// Creates the use cases writing through [writer] for user [uid] in a
  /// household whose main currency is [mainCurrency].
  new(LedgerWriter writer, {required String uid, required String mainCurrency})
    : skip = SkipRecurringOccurrence(
        writer,
        uid: uid,
        mainCurrency: mainCurrency,
      ),
      edit = EditRecurringOccurrence(
        writer,
        uid: uid,
        mainCurrency: mainCurrency,
      );

  /// See [SkipRecurringOccurrence].
  final SkipRecurringOccurrence skip;

  /// See [EditRecurringOccurrence].
  final EditRecurringOccurrence edit;
}
