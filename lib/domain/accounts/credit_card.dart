import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The first allowed value of a statement day or a due day.
const int creditCardDayMin = 1;

/// The last allowed value of a statement day or a due day.
const int creditCardDayMax = 31;

/// Whether [day] can be a statement day or a due day (1 to 31).
bool isValidCreditCardDay(int? day) =>
    day != null && day >= creditCardDayMin && day <= creditCardDayMax;

/// The day of month that statement day or due day [day] falls on in
/// [month] (1 to 12) of [year]: [day] itself, or the last day of the month
/// when the month is shorter (day 31 in February 2027 is 28).
int statementDateIn(int year, int month, int day) {
  // Day 0 of the next month is the last day of this one.
  final last = DateTime.utc(year, month + 1, 0).day;
  return day > last ? last : day;
}

/// The debt (Dư nợ) of a credit card whose balance is [balance]: the
/// balance sign-flipped and unsigned. A card in credit (balance above 0)
/// owes nothing, so 0. Never stored.
Money creditCardDebt(Money balance) =>
    Money(balance.minor < 0 ? -balance.minor : 0, balance.currency);

/// The last closed statement of a credit card (Story 7.2): its cycle, what
/// was spent in it, what was paid since, and what is still to pay. Computed
/// by [creditCardStatement], never stored.
final class CreditCardStatement {
  /// Creates a statement.
  const new({
    required this.cycleStart,
    required this.cycleEnd,
    required this.dueDate,
    required this.spend,
    required this.paid,
    required this.amountDue,
  });

  /// The first day of the cycle (the day after the previous closing date).
  final CalendarDay cycleStart;

  /// The closing date: the last day of the cycle.
  final CalendarDay cycleEnd;

  /// The first due day after the closing date.
  final CalendarDay dueDate;

  /// The card spending of the cycle, by `occurred_on`.
  final Money spend;

  /// What was paid into the card after the closing date.
  final Money paid;

  /// Số phải trả: [spend] minus [paid], at least 0 and at most the debt.
  final Money amountDue;
}

/// The statement of [card] that closed last before [today], or `null` when
/// the card lacks its statement day or due day.
///
/// The cycle is (previous closing date, closing date]; a closing or due day
/// of 29 to 31 uses [statementDateIn]. Spend is the card's expenses by
/// `occurred_on` in the cycle, and paid the transfers into the card dated
/// after the closing date, both through [balanceContribution] so deleted data
/// is ignored. The amount due is spend minus paid, never below 0 and never
/// above the card's debt ([creditCardDebt]).
///
/// An expense with an installment plan (Story 7.3) leaves the cycle spend;
/// instead the part of each live plan that is due in the cycle joins it,
/// whichever cycle the purchase is in. A plan whose expense is deleted or
/// hidden counts for nothing.
CreditCardStatement? creditCardStatement(
  Account card,
  LedgerSnapshot snapshot,
  CalendarDay today,
) {
  final statementDay = card.statementDay;
  final dueDay = card.dueDay;
  if (!isValidCreditCardDay(statementDay) || !isValidCreditCardDay(dueDay)) {
    return null;
  }
  CalendarDay closingIn(int year, int month) =>
      CalendarDay(year, month, statementDateIn(year, month, statementDay!));

  var end = closingIn(today.year, today.month);
  if (!end.isBefore(today)) end = closingIn(today.year, today.month - 1);
  final before = closingIn(end.year, end.month - 1);
  final start = before.addDays(1);

  var due = CalendarDay(
    end.year,
    end.month,
    statementDateIn(end.year, end.month, dueDay!),
  );
  if (!due.isAfter(end)) {
    due = CalendarDay(
      end.year,
      end.month + 1,
      statementDateIn(end.year, end.month + 1, dueDay),
    );
  }

  final key = AccountRef.owned(card.id);
  var spend = 0;
  var paid = 0;
  for (final transaction in snapshot.transactions) {
    final money = balanceContribution(transaction, snapshot)[key];
    if (money == null || money.currency != card.currency) continue;
    switch (transaction) {
      case Expense()
          when !transaction.occurredOn.isBefore(start) &&
              !transaction.occurredOn.isAfter(end) &&
              snapshot.planOfTransaction(transaction.id) == null:
        spend -= money.minor;
      case Transfer(:final to)
          when to == key && transaction.occurredOn.isAfter(end):
        paid += money.minor;
      default:
    }
  }
  for (final plan in snapshot.installmentPlans) {
    if (plan.deletedAt != null || plan.cardAccountId != card.id) continue;
    final expense = snapshot.transaction(plan.transactionId);
    if (expense is! Expense) continue;
    final money = balanceContribution(expense, snapshot)[key];
    if (money == null || money.currency != card.currency) continue;
    spend += installmentPartDueIn(
      plan,
      Money(-money.minor, money.currency),
      statementDay!,
      end,
    ).minor;
  }
  final debt = creditCardDebt(accountBalance(card, snapshot)).minor;
  final due0 = (spend - paid).clamp(0, debt);
  return CreditCardStatement(
    cycleStart: start,
    cycleEnd: end,
    dueDate: due,
    spend: Money(spend, card.currency),
    paid: Money(paid, card.currency),
    amountDue: Money(due0, card.currency),
  );
}

/// One installment plan of a card with how far it has got (Story 7.3).
final class CardInstallment {
  /// Creates an entry.
  const new({
    required this.plan,
    required this.expense,
    required this.progress,
  });

  /// The plan.
  final InstallmentPlan plan;

  /// The expense the plan belongs to.
  final Expense expense;

  /// Paid parts and what is left today.
  final InstallmentProgress progress;
}

/// The progress of [plan] on [today], or `null` when it counts for nothing:
/// the plan is deleted, its card is not a card with a statement day, or its
/// expense is missing, deleted, hidden or not in the card's currency. The
/// total is the amount of the expense.
CardInstallment? cardInstallmentOf(
  InstallmentPlan plan,
  LedgerSnapshot snapshot,
  CalendarDay today,
) {
  if (plan.deletedAt != null) return null;
  final card = snapshot.account(plan.cardAccountId);
  final statementDay = card?.statementDay;
  if (card == null || !isValidCreditCardDay(statementDay)) return null;
  final expense = snapshot.transaction(plan.transactionId);
  if (expense is! Expense ||
      expense.amount.currency != card.currency ||
      !ledgerVisibility(expense, snapshot).isShown) {
    return null;
  }
  return CardInstallment(
    plan: plan,
    expense: expense,
    progress: installmentProgress(plan, expense.amount, statementDay!, today),
  );
}

/// The installments of [card] still running on [today] (some part has not
/// closed yet), newest purchase first.
List<CardInstallment> runningInstallments(
  Account card,
  LedgerSnapshot snapshot,
  CalendarDay today,
) {
  final result = [
    for (final plan in snapshot.installmentPlans)
      if (plan.cardAccountId == card.id)
        if (cardInstallmentOf(plan, snapshot, today) case final entry?)
          if (!entry.progress.isDone) entry,
  ];
  return result..sort((a, b) {
    final byDay = b.expense.occurredOn.compareTo(a.expense.occurredOn);
    return byDay != 0 ? byDay : a.plan.id.compareTo(b.plan.id);
  });
}
