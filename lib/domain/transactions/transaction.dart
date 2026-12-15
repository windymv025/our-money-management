import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';

part 'transaction.freezed.dart';

/// The kind of a transaction (AD-8). There are only these three; where a
/// transaction comes from is its [TransactionOrigin].
enum TransactionKind {
  /// Thu: money comes in.
  income('income'),

  /// Chi: money goes out.
  expense('expense'),

  /// Chuyển khoản: money moves between two accounts.
  transfer('transfer');

  new(this.wireName);

  /// The value stored in the `kind` field.
  final String wireName;

  /// The kind stored as [value], or `null` when [value] is not one.
  static TransactionKind? fromWire(Object? value) {
    for (final kind in values) {
      if (kind.wireName == value) return kind;
    }
    return null;
  }
}

/// How a transaction came to be (AD-8): a field, never a [TransactionKind].
enum TransactionOrigin {
  /// Recorded by hand.
  normal('normal'),

  /// A balance adjustment: the difference to a balance the owner entered.
  adjustment('adjustment'),

  /// The fee of a transfer: an expense of the source with `feeOf` set.
  fee('fee'),

  /// Created from a recurring rule.
  recurring('recurring'),

  /// A copy of another transaction.
  copy('copy'),

  /// Imported from a file.
  import('import'),

  /// Made by confirming a proposal from an AI (Story 14.4); it carries the
  /// proposal ID.
  ai('ai');

  new(this.wireName);

  /// The value stored in the `origin` field.
  final String wireName;

  /// The origin stored as [value], or `null` when [value] is not one.
  static TransactionOrigin? fromWire(Object? value) {
    for (final origin in values) {
      if (origin.wireName == value) return origin;
    }
    return null;
  }
}

/// A transaction (Giao dịch): an [Income], an [Expense] or a [Transfer]
/// (AD-8, FR-14).
///
/// Common fields:
///
/// - [id]: a UUID v7, or a UUID v5 in the AD-7 cases (`companionId` for a
///   fee);
/// - [amount]: above zero for a transfer; income and expense may be
///   negative (a refund);
/// - [occurredOn]: the calendar day, the only source of grouping by day,
///   week and period (AD-9); [occurredAt] (UTC) only sorts;
/// - [fxToMain]: major units of the main currency for one major unit of the
///   currency of [amount], when they differ (AD-10);
/// - [createdBy], [updatedBy]: user IDs; [editedAt]: the device time of the
///   last edit; [deletedAt]: set when soft-deleted.
///
/// A transaction generated from a recurring rule (Story 8.2) has `origin`
/// [TransactionOrigin.recurring] and carries [ruleId], [ruleVersion] (the
/// rule's version when generated) and [generatedBy] (the user on the device
/// that generated it); [createdBy] is then the creator of the rule. Every
/// other transaction has these three as `null`.
///
/// A transaction imported from a file (Story 9.1) has `origin`
/// [TransactionOrigin.import] and the [importBatchId] of its import; every
/// other transaction has no [importBatchId].
///
/// A transaction made by confirming an AI proposal (Story 14.4) has `origin`
/// [TransactionOrigin.ai] and the [proposalId] of that proposal.
///
/// An income or expense may carry an `eventId` (Story 15.1, AD-30): the
/// Đám tiệc it belongs to. A transfer and a fee record never carry one.
///
/// No transaction has a fund field, and a transfer has no category.
@freezed
sealed class Transaction with _$Transaction {
  /// Thu: [amount] comes into [account], filed under [categoryId].
  const factory income({
    required String id,
    required Money amount,
    required CalendarDay occurredOn,
    required DateTime occurredAt,
    required AccountRef account,
    required String categoryId,
    required String createdBy,
    required DateTime createdAt,
    required String updatedBy,
    required DateTime editedAt,
    @Default('') String note,
    @Default(<String>[]) List<String> tags,
    @Default(TransactionOrigin.normal) TransactionOrigin origin,
    String? fxToMain,
    String? ruleId,
    int? ruleVersion,
    String? generatedBy,
    String? importBatchId,
    String? proposalId,
    String? eventId,
    DateTime? deletedAt,
  }) = Income;

  /// Chi: [amount] goes out of [account], filed under [categoryId].
  ///
  /// The fee of a transfer is an expense of the transfer's source with
  /// [feeOf] set to the transfer's ID and `origin` [TransactionOrigin.fee].
  const factory expense({
    required String id,
    required Money amount,
    required CalendarDay occurredOn,
    required DateTime occurredAt,
    required AccountRef account,
    required String categoryId,
    required String createdBy,
    required DateTime createdAt,
    required String updatedBy,
    required DateTime editedAt,
    @Default('') String note,
    @Default(<String>[]) List<String> tags,
    @Default(TransactionOrigin.normal) TransactionOrigin origin,
    String? fxToMain,
    String? feeOf,
    String? ruleId,
    int? ruleVersion,
    String? generatedBy,
    String? importBatchId,
    String? proposalId,
    String? eventId,
    DateTime? deletedAt,
  }) = Expense;

  /// Chuyển khoản: [amount] moves [from] one side [to] another.
  ///
  /// When the destination has another currency, it receives [toAmount] at
  /// [toFxToMain] (both or neither); otherwise it receives [amount].
  const factory transfer({
    required String id,
    required Money amount,
    required CalendarDay occurredOn,
    required DateTime occurredAt,
    required AccountRef from,
    required AccountRef to,
    required String createdBy,
    required DateTime createdAt,
    required String updatedBy,
    required DateTime editedAt,
    @Default('') String note,
    @Default(<String>[]) List<String> tags,
    @Default(TransactionOrigin.normal) TransactionOrigin origin,
    String? fxToMain,
    Money? toAmount,
    String? toFxToMain,
    String? ruleId,
    int? ruleVersion,
    String? generatedBy,
    String? importBatchId,
    String? proposalId,
    DateTime? deletedAt,
  }) = Transfer;

  const new _();

  /// Which of the three kinds this transaction is.
  TransactionKind get kind => switch (this) {
    Income() => TransactionKind.income,
    Expense() => TransactionKind.expense,
    Transfer() => TransactionKind.transfer,
  };
}

/// Orders transactions by [Transaction.occurredOn], then
/// [Transaction.occurredAt], then [Transaction.id], all ascending.
///
/// The day comes first, so an `occurredAt` that falls on another UTC day
/// never moves a transaction to another day.
int compareByOccurrence(Transaction a, Transaction b) {
  final byDay = a.occurredOn.compareTo(b.occurredOn);
  if (byDay != 0) return byDay;
  final byMoment = a.occurredAt.compareTo(b.occurredAt);
  if (byMoment != 0) return byMoment;
  return a.id.compareTo(b.id);
}

/// The longest note of a transaction or template, in characters; the
/// Firestore Rules refuse a longer one.
const int maxNoteLength = 1000;

/// The longest `eventId` of a transaction, in characters.
const int maxEventIdLength = 36;

/// The most tags a transaction or template holds; the Firestore Rules
/// refuse more.
const int maxTagCount = 20;

/// Returns [transaction] when its shape is valid, otherwise
/// [InvalidDataFailure].
///
/// Valid means:
///
/// - the amount is at most [maxMinorAmount] minor units either way;
/// - no tag is blank, at most [maxTagCount] tags and a note of at most
///   [maxNoteLength] characters, and `fxToMain` is a valid rate when set;
/// - income and expense: a non-blank category, and an [Owned] account (a
///   private fund alias appears only on transfers);
/// - an `eventId`, when set, is not empty, at most [maxEventIdLength]
///   characters, and not on a fee record;
/// - an expense has `feeOf` exactly when its origin is
///   [TransactionOrigin.fee]; no other transaction has that origin;
/// - transfer: two different sides, an amount above zero, and `toAmount`
///   with `toFxToMain` both or neither, `toAmount` above zero and in another
///   currency than the amount, `toFxToMain` a valid rate.
Result<Transaction, Failure> validateTransaction(Transaction transaction) {
  final valid = _isValid(transaction);
  return valid ? Ok(transaction) : const Err(InvalidDataFailure());
}

bool _isValid(Transaction transaction) {
  final minor = transaction.amount.minor;
  // No abs(): it overflows for the smallest 64-bit int on the VM.
  if (minor > maxMinorAmount || minor < -maxMinorAmount) return false;
  if (transaction.tags.any((tag) => tag.trim().isEmpty)) return false;
  if (transaction.tags.length > maxTagCount) return false;
  if (transaction.note.length > maxNoteLength) return false;
  final fxToMain = transaction.fxToMain;
  if (fxToMain != null && !isValidRate(fxToMain)) return false;
  return switch (transaction) {
    Income(:final account, :final categoryId, :final origin, :final eventId) =>
      _isValidEntry(account, categoryId) &&
          origin != TransactionOrigin.fee &&
          _isValidEventId(eventId),
    Expense(
      :final account,
      :final categoryId,
      :final origin,
      :final feeOf,
      :final eventId,
    ) =>
      _isValidEntry(account, categoryId) &&
          (feeOf != null) == (origin == TransactionOrigin.fee) &&
          (feeOf == null || feeOf.isNotEmpty) &&
          _isValidEventId(eventId) &&
          (eventId == null || feeOf == null),
    Transfer() => _isValidTransfer(transaction),
  };
}

bool _isValidEventId(String? eventId) =>
    eventId == null ||
    (eventId.isNotEmpty && eventId.length <= maxEventIdLength);

bool _isValidEntry(AccountRef account, String categoryId) =>
    account is Owned && categoryId.trim().isNotEmpty;

bool _isValidTransfer(Transfer transfer) {
  if (transfer.origin == TransactionOrigin.fee) return false;
  if (transfer.from == transfer.to) return false;
  if (transfer.amount.minor <= 0) return false;
  final toAmount = transfer.toAmount;
  final toFxToMain = transfer.toFxToMain;
  if ((toAmount == null) != (toFxToMain == null)) return false;
  if (toAmount == null || toFxToMain == null) return true;
  return toAmount.minor > 0 &&
      toAmount.minor <= maxMinorAmount &&
      toAmount.currency != transfer.amount.currency &&
      isValidRate(toFxToMain);
}
