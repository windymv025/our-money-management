import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The fewest parts of an installment plan.
const int installmentCountMin = 2;

/// The most parts of an installment plan.
const int installmentCountMax = 60;

/// Whether [n] parts is allowed (2 to 60).
bool isValidInstallmentCount(int? n) =>
    n != null && n >= installmentCountMin && n <= installmentCountMax;

/// An installment plan (Trả góp, Story 7.3): a purchase on a credit card
/// that is paid over [n] statement cycles. It is a companion of the expense
/// ([transactionId]) written in the same batch; there is no transaction per
/// part. The paid count, the remainder and the amount due are computed from
/// it and never stored.
///
/// It lives in the shared book only.
@immutable
final class InstallmentPlan {
  /// Creates a plan.
  const new({
    required this.id,
    required this.transactionId,
    required this.cardAccountId,
    required this.n,
    required this.startCycle,
    required this.partAmount,
    this.settleCycle,
    this.deletedAt,
  });

  /// The plan ID, a UUID v7.
  final String id;

  /// The expense that was bought in installments.
  final String transactionId;

  /// The credit card account of the expense.
  final String cardAccountId;

  /// The number of parts, 2 to 60.
  final int n;

  /// The closing date of the cycle that holds the purchase date; part 0 is
  /// due in that cycle.
  final CalendarDay startCycle;

  /// The total divided by [n], rounded down; the first part also takes the
  /// remainder (see [splitInstallments]).
  final Money partAmount;

  /// The closing date of the cycle an early settlement (Story 7.4) put every
  /// part not yet closed in, or `null` for a plan running its course. A part
  /// whose own cycle comes after it is due in this cycle instead.
  final CalendarDay? settleCycle;

  /// When the plan was deleted (soft delete), or `null`.
  final DateTime? deletedAt;

  /// This plan with [deletedAt] changed.
  InstallmentPlan withDeletedAt(DateTime? deletedAt) => InstallmentPlan(
    id: id,
    transactionId: transactionId,
    cardAccountId: cardAccountId,
    n: n,
    startCycle: startCycle,
    partAmount: partAmount,
    settleCycle: settleCycle,
    deletedAt: deletedAt,
  );

  /// This plan with another part count and amount, and [settleCycle] (none
  /// by default: a new count starts the schedule over).
  InstallmentPlan withSchedule({
    required int n,
    required Money partAmount,
    CalendarDay? settleCycle,
  }) => InstallmentPlan(
    id: id,
    transactionId: transactionId,
    cardAccountId: cardAccountId,
    n: n,
    startCycle: startCycle,
    partAmount: partAmount,
    settleCycle: settleCycle,
    deletedAt: deletedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is InstallmentPlan &&
      other.id == id &&
      other.transactionId == transactionId &&
      other.cardAccountId == cardAccountId &&
      other.n == n &&
      other.startCycle == startCycle &&
      other.partAmount == partAmount &&
      other.settleCycle == settleCycle &&
      other.deletedAt == deletedAt;

  @override
  int get hashCode => Object.hash(
    id,
    transactionId,
    cardAccountId,
    n,
    startCycle,
    partAmount,
    settleCycle,
    deletedAt,
  );

  @override
  String toString() => 'InstallmentPlan($id, $n parts)';
}

/// Returns [plan] when its shape is valid, otherwise [InvalidDataFailure].
///
/// Valid means: non-empty IDs, 2 to 60 parts and a part amount above 0.
Result<InstallmentPlan, Failure> validateInstallmentPlan(InstallmentPlan plan) {
  final valid =
      plan.id.trim().isNotEmpty &&
      plan.transactionId.trim().isNotEmpty &&
      plan.cardAccountId.trim().isNotEmpty &&
      isValidInstallmentCount(plan.n) &&
      plan.partAmount.minor > 0;
  return valid ? Ok(plan) : const Err(InvalidDataFailure());
}

/// The amount of one part: [total] divided by [n], rounded down.
Money installmentPartAmount(Money total, int n) =>
    Money(total.minor ~/ n, total.currency);

/// The [n] parts of [total], first to last: every part is `total ~/ n` and
/// the first also takes the remainder, so the parts add up to [total]
/// (10,000,000 in 3 is 3,333,334, 3,333,333 and 3,333,333).
List<Money> splitInstallments(Money total, int n) {
  final part = total.minor ~/ n;
  final first = total.minor - part * (n - 1);
  return [
    for (var k = 0; k < n; k++) Money(k == 0 ? first : part, total.currency),
  ];
}

/// The closing date of the cycle that holds [purchaseDay] for a card with
/// statement day [statementDay]: the cycle is (previous closing, closing], so
/// a purchase on the closing day is in that cycle and the day after it in the
/// next one. A day of 29 to 31 follows [statementDateIn].
CalendarDay installmentStartCycle(CalendarDay purchaseDay, int statementDay) {
  final closing = CalendarDay(
    purchaseDay.year,
    purchaseDay.month,
    statementDateIn(purchaseDay.year, purchaseDay.month, statementDay),
  );
  if (!purchaseDay.isAfter(closing)) return closing;
  return CalendarDay(
    purchaseDay.year,
    purchaseDay.month + 1,
    statementDateIn(purchaseDay.year, purchaseDay.month + 1, statementDay),
  );
}

/// The closing date of the cycle part [k] (0-based) of [plan] is due in: [k]
/// months after the start cycle, on [statementDay]; after an early
/// settlement, no later than [InstallmentPlan.settleCycle].
CalendarDay installmentPartCycle(
  InstallmentPlan plan,
  int k,
  int statementDay,
) {
  final shifted = CalendarDay(
    plan.startCycle.year,
    plan.startCycle.month + k,
    1,
  );
  final own = CalendarDay(
    shifted.year,
    shifted.month,
    statementDateIn(shifted.year, shifted.month, statementDay),
  );
  final settle = plan.settleCycle;
  return settle != null && own.isAfter(settle) ? settle : own;
}

/// The part of [plan] that is due in the cycle closing on [cycleEnd], as
/// [total] splits it (all the parts that fall in it after an early
/// settlement); 0 when no part falls in that cycle.
Money installmentPartDueIn(
  InstallmentPlan plan,
  Money total,
  int statementDay,
  CalendarDay cycleEnd,
) {
  final parts = splitInstallments(total, plan.n);
  var due = 0;
  for (var k = 0; k < plan.n; k++) {
    if (installmentPartCycle(plan, k, statementDay) == cycleEnd) {
      due += parts[k].minor;
    }
  }
  return Money(due, total.currency);
}

/// The closing date of the first cycle that has not closed on [today]: the
/// cycle an early settlement puts the rest of a plan in.
CalendarDay installmentNextCycle(int statementDay, CalendarDay today) {
  final thisMonth = CalendarDay(
    today.year,
    today.month,
    statementDateIn(today.year, today.month, statementDay),
  );
  if (!thisMonth.isBefore(today)) return thisMonth;
  return CalendarDay(
    today.year,
    today.month + 1,
    statementDateIn(today.year, today.month + 1, statementDay),
  );
}

/// Whether settling [plan] early on [today] would change anything: some part
/// is due after the cycle [installmentNextCycle] names.
bool canSettleInstallmentEarly(
  InstallmentPlan plan,
  int statementDay,
  CalendarDay today,
) {
  final next = installmentNextCycle(statementDay, today);
  return installmentPartCycle(plan, plan.n - 1, statementDay).isAfter(next);
}

/// How far an installment plan has got (Story 7.3). Computed by
/// [installmentProgress], never stored.
@immutable
final class InstallmentProgress {
  /// Creates a progress.
  const new({
    required this.paid,
    required this.n,
    required this.paidAmount,
    required this.remaining,
    required this.total,
  });

  /// The parts whose cycle has closed, at most [n].
  final int paid;

  /// The number of parts.
  final int n;

  /// The sum of the parts paid.
  final Money paidAmount;

  /// What is left: the total minus [paidAmount].
  final Money remaining;

  /// The full amount of the purchase.
  final Money total;

  /// Whether every part has closed.
  bool get isDone => paid >= n;

  @override
  bool operator ==(Object other) =>
      other is InstallmentProgress &&
      other.paid == paid &&
      other.n == n &&
      other.paidAmount == paidAmount &&
      other.remaining == remaining &&
      other.total == total;

  @override
  int get hashCode => Object.hash(paid, n, paidAmount, remaining, total);

  @override
  String toString() => 'InstallmentProgress($paid/$n)';
}

/// The progress of [plan] on [today]: a part counts as paid once its cycle
/// closed before [today]. [total] is the amount of the expense and
/// [statementDay] the statement day of the card.
InstallmentProgress installmentProgress(
  InstallmentPlan plan,
  Money total,
  int statementDay,
  CalendarDay today,
) {
  final parts = splitInstallments(total, plan.n);
  var paid = 0;
  var paidMinor = 0;
  for (var k = 0; k < plan.n; k++) {
    if (!installmentPartCycle(plan, k, statementDay).isBefore(today)) break;
    paid++;
    paidMinor += parts[k].minor;
  }
  return InstallmentProgress(
    paid: paid,
    n: plan.n,
    paidAmount: Money(paidMinor, total.currency),
    remaining: Money(total.minor - paidMinor, total.currency),
    total: total,
  );
}
