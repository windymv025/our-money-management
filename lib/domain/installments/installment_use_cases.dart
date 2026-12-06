// Attaching, changing and settling early an installment plan (Story 7.4,
// FR-53): the use cases behind "Gắn Trả góp", "Sửa" and "Tất toán sớm" on S12
// and S27. The expense itself never changes; each write also re-writes it
// unchanged so the edit history of the expense (AD-8) records the change.

import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The expenses of [card] that can still get an installment plan: live,
/// shown, above 0, in the card's currency and without a live plan; newest
/// first. Empty for a card that is not a shared card with a statement day.
List<Expense> attachableExpenses(Account card, LedgerSnapshot snapshot) {
  if (card.type != AccountType.creditCard ||
      card.visibility is! SharedVisibility ||
      !isValidCreditCardDay(card.statementDay)) {
    return const [];
  }
  final result = [
    for (final transaction in snapshot.transactions)
      if (transaction is Expense &&
          transaction.deletedAt == null &&
          transaction.account == AccountRef.owned(card.id) &&
          transaction.amount.minor > 0 &&
          transaction.amount.currency == card.currency &&
          ledgerVisibility(transaction, snapshot).isShown &&
          snapshot.planOfTransaction(transaction.id) == null)
        transaction,
  ];
  return result..sort((a, b) {
    final byDay = b.occurredOn.compareTo(a.occurredOn);
    return byDay != 0 ? byDay : a.id.compareTo(b.id);
  });
}

/// The plan [AttachInstallment] would write for [expense] with `n` parts on
/// [card]; the paid count then comes from [installmentProgress] as for any
/// plan.
InstallmentPlan draftInstallmentPlan({
  required String id,
  required Expense expense,
  required Account card,
  required int n,
}) => InstallmentPlan(
  id: id,
  transactionId: expense.id,
  cardAccountId: card.id,
  n: n,
  startCycle: installmentStartCycle(expense.occurredOn, card.statementDay!),
  partAmount: installmentPartAmount(expense.amount, n),
);

/// Attaches an installment plan of `n` parts (2 to 60) to an expense already
/// recorded on a shared credit card (the owner and editors; the screen and
/// the rules check the role).
///
/// [InvalidDataFailure], with nothing written, when the expense is missing,
/// deleted or hidden, is not an expense above 0 on a shared card with a
/// statement day, already has a plan, or `n` is not 2 to 60. The paid count
/// is worked out from the purchase date and the closed cycles, never given.
/// The plan and the unchanged expense (for its history entry) go in one
/// batch. The plan ID is derived from the expense, so two devices that attach
/// at the same time write the same document and the second is refused.
final class AttachInstallment {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Attaches the plan and returns it as written.
  Future<Result<InstallmentPlan, Failure>> call({
    required LedgerSnapshot snapshot,
    required String transactionId,
    required int n,
  }) async {
    final expense = snapshot.transaction(transactionId);
    final card = switch (expense) {
      Expense(account: Owned(:final accountId)) => snapshot.account(accountId),
      _ => null,
    };
    if (expense is! Expense ||
        card == null ||
        !isValidInstallmentCount(n) ||
        !attachableExpenses(card, snapshot).any((e) => e.id == expense.id)) {
      return const Err(InvalidDataFailure());
    }
    final plan = draftInstallmentPlan(
      id: companionId(expense.id, 'installment_plan'),
      expense: expense,
      card: card,
      n: n,
    );
    if (validateInstallmentPlan(plan).isErr) {
      return const Err(InvalidDataFailure());
    }
    final result = await _writer.write([
      LedgerOperation(
        TransactionChange.update(before: expense, after: expense),
        companions: [InstallmentPlanChange.create(plan)],
      ),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok() => Ok(plan),
    };
  }
}

/// Changes the number of parts of a running plan to `n` (2 to 60): the
/// schedule starts over from the purchase cycle, parts already closed stay
/// paid, and an earlier early settlement is dropped.
///
/// [InvalidDataFailure], with nothing written, when the plan counts for
/// nothing ([cardInstallmentOf]), `n` is invalid, `n` is not above the parts
/// already paid, or `n` is the count the plan has. The expense stays as it
/// is; its history records the change.
final class ChangeInstallmentCount {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Changes the plan [planId] and returns it as written.
  Future<Result<InstallmentPlan, Failure>> call({
    required LedgerSnapshot snapshot,
    required String planId,
    required int n,
    required CalendarDay today,
  }) async {
    final entry = _entryOf(snapshot, planId, today);
    if (entry == null ||
        !isValidInstallmentCount(n) ||
        n == entry.plan.n ||
        n <= entry.progress.paid) {
      return const Err(InvalidDataFailure());
    }
    final after = entry.plan.withSchedule(
      n: n,
      partAmount: installmentPartAmount(entry.expense.amount, n),
    );
    return await _writePlan(_writer, entry, after);
  }
}

/// Settles a running plan early: every part not yet closed moves into the
/// next statement cycle ([installmentNextCycle]); the expense stays.
///
/// [InvalidDataFailure], with nothing written, when the plan counts for
/// nothing, is done, or has nothing after the next cycle to bring forward.
final class SettleInstallmentEarly {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Settles the plan [planId] and returns it as written.
  Future<Result<InstallmentPlan, Failure>> call({
    required LedgerSnapshot snapshot,
    required String planId,
    required CalendarDay today,
  }) async {
    final entry = _entryOf(snapshot, planId, today);
    final statementDay = entry == null
        ? null
        : snapshot.account(entry.plan.cardAccountId)?.statementDay;
    if (entry == null ||
        statementDay == null ||
        entry.progress.isDone ||
        !canSettleInstallmentEarly(entry.plan, statementDay, today)) {
      return const Err(InvalidDataFailure());
    }
    final after = entry.plan.withSchedule(
      n: entry.plan.n,
      partAmount: entry.plan.partAmount,
      settleCycle: installmentNextCycle(statementDay, today),
    );
    return await _writePlan(_writer, entry, after);
  }
}

/// The use cases of Story 7.4 on one writer.
final class InstallmentUseCases {
  /// Creates the use cases writing through [writer].
  new(LedgerWriter writer)
    : attach = AttachInstallment(writer),
      change = ChangeInstallmentCount(writer),
      settle = SettleInstallmentEarly(writer);

  /// See [AttachInstallment].
  final AttachInstallment attach;

  /// See [ChangeInstallmentCount].
  final ChangeInstallmentCount change;

  /// See [SettleInstallmentEarly].
  final SettleInstallmentEarly settle;
}

CardInstallment? _entryOf(
  LedgerSnapshot snapshot,
  String planId,
  CalendarDay today,
) {
  final plan = snapshot.installmentPlan(planId);
  return plan == null ? null : cardInstallmentOf(plan, snapshot, today);
}

Future<Result<InstallmentPlan, Failure>> _writePlan(
  LedgerWriter writer,
  CardInstallment entry,
  InstallmentPlan after,
) async {
  if (validateInstallmentPlan(after).isErr) {
    return const Err(InvalidDataFailure());
  }
  final result = await writer.write([
    LedgerOperation(
      TransactionChange.update(before: entry.expense, after: entry.expense),
      companions: [
        InstallmentPlanChange.update(before: entry.plan, after: after),
      ],
    ),
  ]);
  return switch (result) {
    Err(:final error) => Err(error),
    Ok() => Ok(after),
  };
}
