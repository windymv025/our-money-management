// Generating the occurrences of recurring rules (Story 8.2, AD-21): a
// background task on every device, with no Cloud Function. Each occurrence is
// one batch through the `LedgerWriter` with an ID that depends only on the
// rule and the day, so devices that generate the same occurrence write the
// same document and the server keeps one.

import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/recurrence.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';

/// The name of the background task, in its device lock
/// (`ourmoney.{hid}.generate-recurring`).
const String recurringGenerateTaskName = 'generate-recurring';

/// The channels the generation reads: the transactions (to see what exists),
/// the accounts, the categories and the rules, shared and private.
const Set<LedgerChannel> recurringGenerateChannels = {
  LedgerChannel.sharedTransactions,
  LedgerChannel.privateTransactions,
  LedgerChannel.sharedAccounts,
  LedgerChannel.privateAccounts,
  LedgerChannel.sharedCategories,
  LedgerChannel.sharedRecurringRules,
  LedgerChannel.privateRecurringRules,
};

/// Generates the transactions that are due from the live recurring rules of a
/// snapshot, for the user [_uid] (Story 8.2).
///
/// For each rule, every occurrence day from its effective day up to the
/// [generationHorizon] gets one transaction, written alone in its own batch
/// through [_writer]:
///
/// - its ID is [recurringOccurrenceId]; a day whose ID the snapshot has
///   already, deleted ones included, is left alone, so an occurrence that was
///   deleted or skipped is never generated again;
/// - it has the rule's content, `origin` recurring, `occurred_on` the day of
///   the occurrence and noon UTC of that day as `occurred_at` (sorting only);
///   `createdBy` is the creator of the rule, `generatedBy` and `updatedBy` the
///   user on this device, `ruleId` and `ruleVersion` those of the rule;
/// - an account in a currency other than the main one stores its current rate.
///
/// A rule is skipped, silently, when it is deleted, when an account is not in
/// the snapshot or is deleted or in another currency than the rule's amount,
/// when the category cannot take a new transaction, when a needed rate is
/// missing, or for a transfer between two currencies. A write that fails
/// stops that rule only. At most [maxOccurrencesPerRun] new occurrences per
/// rule per run. Nothing is logged and nothing is thrown.
final class GenerateRecurringTransactions {
  /// Creates the use case writing through [_writer] for user [_uid] in a
  /// household whose main currency is [_mainCurrency].
  new(this._writer, {required this._uid, required this._mainCurrency});

  final LedgerWriter _writer;
  final String _uid;
  final String _mainCurrency;
  final Set<String> _written = {};

  /// Generates what is due on [today] in [snapshot], with the current
  /// [rates] by currency code and periods starting on [periodStartDay].
  /// Returns how many transactions it wrote, or the first failure when it
  /// wrote none.
  Future<Result<int, Failure>> call({
    required LedgerSnapshot snapshot,
    required CalendarDay today,
    required int periodStartDay,
    Map<String, String> rates = const {},
  }) async {
    var written = 0;
    Failure? failure;
    for (final rule in snapshot.recurringRules) {
      if (rule.deletedAt != null) continue;
      try {
        final outcome = await _generate(
          snapshot,
          rule,
          today: today,
          periodStartDay: periodStartDay,
          rates: rates,
        );
        written += outcome.written;
        failure ??= outcome.failure;
      } on Object {
        failure ??= const InvalidDataFailure();
      }
    }
    if (failure != null && written == 0) return Err(failure);
    return Ok(written);
  }

  Future<({int written, Failure? failure})> _generate(
    LedgerSnapshot snapshot,
    RecurringRule rule, {
    required CalendarDay today,
    required int periodStartDay,
    required Map<String, String> rates,
  }) async {
    final base = recurringEligibility(snapshot, rule);
    if (base == null) return (written: 0, failure: null);
    var written = 0;
    final horizon = generationHorizon(rule, today, periodStartDay);
    for (final day in occurrenceDays(rule, horizon)) {
      if (written >= maxOccurrencesPerRun) break;
      final id = recurringOccurrenceId(rule.id, day.iso);
      if (occurrenceExists(snapshot, id) || _written.contains(id)) continue;
      final transaction = recurringOccurrenceTransaction(
        rule,
        base,
        id,
        day,
        uid: _uid,
        mainCurrency: _mainCurrency,
        rates: rates,
      );
      if (transaction == null) break;
      final result = await _writer.write([
        LedgerOperation(TransactionChange.create(transaction)),
      ]);
      if (result case Err(:final error)) {
        return (written: written, failure: error);
      }
      _written.add(id);
      written++;
    }
    return (written: written, failure: null);
  }
}

/// Whether the occurrence [id] was already made: its transaction is in the
/// ledger, or it moved to a private fund, whose holder may be someone else.
/// Making it again would count it twice.
bool occurrenceExists(LedgerSnapshot snapshot, String id) =>
    snapshot.transaction(id) != null ||
    snapshot.movedTransactionIds.contains(id);

/// The currencies of the sides of [rule], or `null` when it cannot generate:
/// an account missing, deleted or in another currency than the amount, a
/// category that cannot take a new transaction, or a transfer between two
/// currencies.
({String sourceCurrency})? recurringEligibility(
  LedgerSnapshot snapshot,
  RecurringRule rule,
) {
  final source = snapshot.account(rule.accountId);
  if (source == null ||
      source.deletedAt != null ||
      source.currency != rule.amount.currency) {
    return null;
  }
  if (rule.kind == TransactionKind.transfer) {
    final toId = rule.toAccountId;
    final destination = toId == null ? null : snapshot.account(toId);
    if (destination == null ||
        destination.deletedAt != null ||
        destination.currency != rule.amount.currency) {
      return null;
    }
  } else {
    final categoryId = rule.categoryId;
    if (categoryId == null ||
        !isPickableCategory(snapshot, categoryId, rule.kind)) {
      return null;
    }
  }
  return (sourceCurrency: source.currency);
}

/// The transaction of [rule] on [day] with ID [id], generated by user [uid]
/// in a household whose main currency is [mainCurrency]; `null` when a rate
/// is missing in [rates] or the shape is not valid. [amount] and [note]
/// replace those of the rule (an edited occurrence, Story 8.3); with
/// [deleted] the transaction is a skipped occurrence: it carries a
/// `deletedAt` (the writer sets it to the write time).
Transaction? recurringOccurrenceTransaction(
  RecurringRule rule,
  ({String sourceCurrency}) base,
  String id,
  CalendarDay day, {
  required String uid,
  required String mainCurrency,
  Map<String, String> rates = const {},
  Money? amount,
  String? note,
  bool deleted = false,
}) {
  String? fxToMain;
  if (base.sourceCurrency != mainCurrency) {
    fxToMain = normalizeRateInput(rates[base.sourceCurrency] ?? '');
    if (fxToMain == null) return null;
  }
  // Noon UTC of the day: only for sorting, the day is `occurredOn`.
  final at = DateTime.utc(day.year, day.month, day.day, 12);
  final money = amount ?? rule.amount;
  final text = note ?? rule.note;
  final transaction = switch (rule.kind) {
    TransactionKind.income => Transaction.income(
      id: id,
      amount: money,
      occurredOn: day,
      occurredAt: at,
      account: AccountRef.owned(rule.accountId),
      categoryId: rule.categoryId ?? '',
      createdBy: rule.createdBy,
      createdAt: at,
      updatedBy: uid,
      editedAt: at,
      deletedAt: deleted ? at : null,
      note: text,
      tags: rule.tags,
      origin: TransactionOrigin.recurring,
      fxToMain: fxToMain,
      ruleId: rule.id,
      ruleVersion: rule.version,
      generatedBy: uid,
    ),
    TransactionKind.expense => Transaction.expense(
      id: id,
      amount: money,
      occurredOn: day,
      occurredAt: at,
      account: AccountRef.owned(rule.accountId),
      categoryId: rule.categoryId ?? '',
      createdBy: rule.createdBy,
      createdAt: at,
      updatedBy: uid,
      editedAt: at,
      deletedAt: deleted ? at : null,
      note: text,
      tags: rule.tags,
      origin: TransactionOrigin.recurring,
      fxToMain: fxToMain,
      ruleId: rule.id,
      ruleVersion: rule.version,
      generatedBy: uid,
    ),
    TransactionKind.transfer => Transaction.transfer(
      id: id,
      amount: money,
      occurredOn: day,
      occurredAt: at,
      from: AccountRef.owned(rule.accountId),
      to: AccountRef.owned(rule.toAccountId ?? ''),
      createdBy: rule.createdBy,
      createdAt: at,
      updatedBy: uid,
      editedAt: at,
      deletedAt: deleted ? at : null,
      note: text,
      tags: rule.tags,
      origin: TransactionOrigin.recurring,
      fxToMain: fxToMain,
      ruleId: rule.id,
      ruleVersion: rule.version,
      generatedBy: uid,
    ),
  };
  return validateTransaction(transaction).isOk ? transaction : null;
}

/// Runs [GenerateRecurringTransactions] in the background (Story 8.2,
/// AD-21), as the pinner of private transfers does for pins.
///
/// Every change of the ledger or of the rules starts one run `delay` later
/// (changes in quick succession make one run), through the
/// [BackgroundTaskRunner], so it waits for the server snapshots of
/// [recurringGenerateChannels] and never runs twice at once on the device. A
/// change while a run waits, or the lock held elsewhere, makes one more run.
/// The user sees nothing of it.
final class RecurringGenerator {
  /// Creates the generator of [_store] and starts listening; each run calls
  /// [_generate].
  new({
    required this._store,
    required this._runner,
    required this._generate,
    this._delay = const Duration(seconds: 2),
  }) {
    _subscription = _store.watch().listen(
      (_) => _schedule(),
      onError: (Object _, StackTrace _) {},
    );
  }

  final LedgerStore _store;
  final BackgroundTaskRunner _runner;
  final Future<void> Function() _generate;
  final Duration _delay;

  late final StreamSubscription<LedgerState> _subscription;
  Timer? _timer;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;

  void _schedule() {
    if (_disposed) return;
    if (_running) {
      _again = true;
      return;
    }
    _timer?.cancel();
    _timer = Timer(_delay, _start);
  }

  void _start() {
    _timer = null;
    if (_disposed) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    unawaited(
      _runner
          .run(
            recurringGenerateTaskName,
            needs: recurringGenerateChannels,
            task: _run,
          )
          .then((outcome) {
            _running = false;
            if (_disposed) return;
            // A change while this run waited, or the lock held elsewhere:
            // run once more.
            if (_again || outcome == BackgroundTaskOutcome.skipped) {
              _again = false;
              _schedule();
            }
          }),
    );
  }

  Future<void> _run() async {
    if (_disposed) return;
    try {
      await _generate();
    } on Object {
      // Nothing reaches the user; the next change runs it again.
    }
  }

  /// Stops the timer and the subscription; a run going on finishes its
  /// write. Never throws.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    try {
      await _subscription.cancel();
    } on Object {
      // Nothing more to stop.
    }
  }
}
