import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/transactions/transaction.dart';

part 'template.freezed.dart';

/// The longest template name, in characters after trimming.
const int templateNameMaxLength = 50;

/// A transaction template (Mẫu giao dịch, FR-16): the values a new
/// transaction starts with, to record a frequent one (going to the market)
/// in a few taps. It has no day, time, fee or rate.
///
/// Where a template lives follows its content (AD-3, Story 6.2): in the
/// private zone of the member who writes it when its account or its
/// destination is one of that member's private funds, otherwise in the
/// shared book. Either way it refers to real account IDs only, never a
/// private fund alias (`pf:`).
@freezed
abstract class TransactionTemplate with _$TransactionTemplate {
  /// Creates a template.
  const factory({
    required String id,
    required String name,

    /// Income, expense or transfer; never changes once created.
    required TransactionKind kind,

    /// The account of an income or expense, or the source of a transfer.
    required String accountId,

    /// The amount, or `null` when the user types it each time.
    Money? amount,

    /// The destination of a transfer; `null` for income and expense.
    String? toAccountId,

    /// The category of an income or expense; `null` for a transfer.
    String? categoryId,
    @Default('') String note,
    @Default(<String>[]) List<String> tags,

    /// Where the template shows: templates sort by (`sortOrder`, name, id).
    @Default(0) int sortOrder,

    /// When the template was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _TransactionTemplate;
}

/// Returns [template] when its shape is valid, otherwise
/// [InvalidDataFailure].
///
/// Valid means:
///
/// - the name is 1 to [templateNameMaxLength] characters after trimming;
/// - income and expense: a category, and no destination;
/// - transfer: no category, a destination other than the source;
/// - an amount, when set, is not zero and at most [maxMinorAmount] minor
///   units either way, and above zero for a transfer (income and expense
///   may be negative, a refund);
/// - no tag is blank, at most [maxTagCount] tags and a note of at most
///   [maxNoteLength] characters.
Result<TransactionTemplate, Failure> validateTemplate(
  TransactionTemplate template,
) {
  final valid = _isValid(template);
  return valid ? Ok(template) : const Err(InvalidDataFailure());
}

bool _isValid(TransactionTemplate template) {
  if (validateName(template.name, templateNameMaxLength) != null) return false;
  if (template.accountId.trim().isEmpty) return false;
  if (template.tags.any((tag) => tag.trim().isEmpty)) return false;
  if (template.tags.length > maxTagCount) return false;
  if (template.note.length > maxNoteLength) return false;
  final transfer = template.kind == TransactionKind.transfer;
  final categoryId = template.categoryId;
  final toAccountId = template.toAccountId;
  if (transfer) {
    if (categoryId != null) return false;
    if (toAccountId == null || toAccountId.trim().isEmpty) return false;
    if (toAccountId == template.accountId) return false;
  } else {
    if (categoryId == null || categoryId.trim().isEmpty) return false;
    if (toAccountId != null) return false;
  }
  final amount = template.amount;
  if (amount != null) {
    final minor = amount.minor;
    if (minor == 0) return false;
    // No abs(): it overflows for the smallest 64-bit int on the VM.
    if (minor > maxMinorAmount || minor < -maxMinorAmount) return false;
    if (transfer && minor < 0) return false;
  }
  return true;
}
