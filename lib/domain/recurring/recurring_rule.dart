import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';

part 'recurring_rule.freezed.dart';

/// The largest repeat count of a rule ("every 999 days").
const int maxRecurrenceInterval = 999;

/// The unit a recurring rule repeats in.
enum RecurrenceUnit {
  /// Every N days.
  day('day'),

  /// Every N weeks.
  week('week'),

  /// Every N months.
  month('month'),

  /// Every N years.
  year('year');

  new(this.wireName);

  /// The value stored in the `unit` field.
  final String wireName;

  /// The unit stored as [value], or `null` when [value] is not one.
  static RecurrenceUnit? fromWire(Object? value) {
    for (final unit in values) {
      if (unit.wireName == value) return unit;
    }
    return null;
  }
}

/// When an occurrence of a rule shows up in the ledger.
enum RecurrenceShowMode {
  /// On the exact day of the occurrence.
  onDay('on_day'),

  /// From the first day of the period that holds the occurrence's day.
  fromPeriodStart('from_period_start');

  new(this.wireName);

  /// The value stored in the `show_mode` field.
  final String wireName;

  /// The mode stored as [value], or `null` when [value] is not one.
  static RecurrenceShowMode? fromWire(Object? value) {
    for (final mode in values) {
      if (mode.wireName == value) return mode;
    }
    return null;
  }
}

/// A recurring rule (Quy tắc định kỳ, Story 8.1): a transaction template with
/// a schedule. Its occurrences are made by the background task of Story 8.2.
///
/// It is a template plus the schedule: every [interval] [unit]s from
/// [startOn]. Unlike a template it has no name, and its [amount] is
/// required: every occurrence needs one.
///
/// Where a rule lives follows its content, as for a template (AD-3): in the
/// private zone of the member who writes it when its account or destination
/// is one of their private funds, otherwise in the shared book. It refers to
/// real account IDs only, never a `pf:` alias.
@freezed
abstract class RecurringRule with _$RecurringRule {
  /// Creates a rule.
  const factory({
    required String id,

    /// Income, expense or transfer; never changes once created.
    required TransactionKind kind,

    /// The account of an income or expense, or the source of a transfer.
    required String accountId,

    /// What each occurrence moves: not zero, above zero for a transfer.
    required Money amount,

    /// Repeat every this many [unit]s, 1 to [maxRecurrenceInterval].
    required int interval,
    required RecurrenceUnit unit,

    /// The day of the first occurrence.
    required CalendarDay startOn,
    required RecurrenceShowMode showMode,

    /// The day the current schedule applies from: [startOn] when created,
    /// the day of the change when the schedule is edited.
    required CalendarDay effectiveFrom,

    /// 1 when created, +1 each time the schedule changes.
    required int version,

    /// The destination of a transfer; `null` for income and expense.
    String? toAccountId,

    /// The category of an income or expense; `null` for a transfer.
    String? categoryId,
    @Default('') String note,
    @Default(<String>[]) List<String> tags,

    /// The user who created the rule; the writer stamps it on create.
    @Default('') String createdBy,

    /// When the rule was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _RecurringRule;
}

/// Returns [rule] when its shape is valid, otherwise [InvalidDataFailure].
///
/// Valid means:
///
/// - the interval is 1 to [maxRecurrenceInterval] and the version at least 1;
/// - the amount is not zero and at most [maxMinorAmount] minor units either
///   way, and above zero for a transfer (income and expense may be negative);
/// - income and expense: a category, and no destination;
/// - transfer: no category, a destination other than the source;
/// - no tag is blank, at most [maxTagCount] tags and a note of at most
///   [maxNoteLength] characters.
Result<RecurringRule, Failure> validateRecurringRule(RecurringRule rule) {
  return _isValid(rule) ? Ok(rule) : const Err(InvalidDataFailure());
}

bool _isValid(RecurringRule rule) {
  if (rule.interval < 1 || rule.interval > maxRecurrenceInterval) return false;
  if (rule.version < 1) return false;
  if (rule.accountId.trim().isEmpty) return false;
  if (rule.tags.any((tag) => tag.trim().isEmpty)) return false;
  if (rule.tags.length > maxTagCount) return false;
  if (rule.note.length > maxNoteLength) return false;
  final transfer = rule.kind == TransactionKind.transfer;
  final categoryId = rule.categoryId;
  final toAccountId = rule.toAccountId;
  if (transfer) {
    if (categoryId != null) return false;
    if (toAccountId == null || toAccountId.trim().isEmpty) return false;
    if (toAccountId == rule.accountId) return false;
  } else {
    if (categoryId == null || categoryId.trim().isEmpty) return false;
    if (toAccountId != null) return false;
  }
  final minor = rule.amount.minor;
  if (minor == 0) return false;
  // No abs(): it overflows for the smallest 64-bit int on the VM.
  if (minor > maxMinorAmount || minor < -maxMinorAmount) return false;
  if (transfer && minor < 0) return false;
  return true;
}
