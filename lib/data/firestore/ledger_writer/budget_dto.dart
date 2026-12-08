import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/period.dart';

/// Field names of a `budgets` document.
abstract final class BudgetFields {
  /// `category_id`: see [BudgetDto.categoryId].
  static const String categoryId = 'category_id';

  /// `period_label`: see [BudgetDto.periodLabel].
  static const String periodLabel = 'period_label';

  /// `amount`: see [BudgetDto.amount].
  static const String amount = 'amount';

  /// `currency`: see [BudgetDto.currency].
  static const String currency = 'currency';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    categoryId,
    periodLabel,
    amount,
    currency,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `budgets` collection (AD-20, Story 10.1), in the
/// shared book only.
///
/// [createdBy] and [createdAt] are set only when the writer creates the
/// document, and left out of the map otherwise. Unknown fields read from a
/// document stay in [extra] and are written back as they are.
@immutable
final class BudgetDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.categoryId,
    required this.periodLabel,
    required this.amount,
    required this.currency,
    required this.stamp,
    this.deletedAt,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [budget] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromBudget(
    Budget budget, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => BudgetDto(
    id: budget.id,
    categoryId: budget.categoryId,
    periodLabel: budget.periodLabel,
    amount: budget.amount.minor,
    currency: budget.amount.currency,
    deletedAt: budget.deletedAt?.toUtc(),
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
    stamp: stamp,
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type, or `period_label` is not
  /// `YYYY-MM`.
  static Result<BudgetDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final periodLabel = reader.string(BudgetFields.periodLabel);
    final dto = BudgetDto(
      id: reader.string(LedgerFields.id),
      categoryId: reader.string(BudgetFields.categoryId),
      periodLabel: periodLabel,
      amount: reader.integer(BudgetFields.amount),
      currency: reader.string(BudgetFields.currency),
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
      createdBy: reader.optionalString(LedgerFields.createdBy),
      createdAt: reader.optionalTime(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(BudgetFields.all),
    );
    final valid =
        reader.ok && stamp.isOk && isPeriodLabel(periodLabel) && dto.amount > 0;
    return valid ? Ok(dto) : const Err(InvalidDataFailure());
  }

  static final WriteStamp _emptyStamp = WriteStamp(
    writeOp: WriteOp.create,
    writeId: '',
    editedAt: DateTime.utc(1970),
    updatedBy: '',
  );

  /// The document ID.
  final String id;

  /// The expense category the limit is for.
  final String categoryId;

  /// The period the limit is for, `YYYY-MM`.
  final String periodLabel;

  /// The limit in minor units of [currency].
  final int amount;

  /// The ISO 4217 code of [amount].
  final String currency;

  /// When the budget was soft-deleted, or `null`.
  final DateTime? deletedAt;

  /// The uid of the creator, when known.
  final String? createdBy;

  /// When the budget was created, when known.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document; `created_by` and `created_at` are left out when
  /// unknown, so a merge keeps the stored ones.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    BudgetFields.categoryId: categoryId,
    BudgetFields.periodLabel: periodLabel,
    BudgetFields.amount: amount,
    BudgetFields.currency: currency,
    LedgerFields.deletedAt: deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The budget this document stores.
  Budget toBudget() => Budget(
    id: id,
    categoryId: categoryId,
    periodLabel: periodLabel,
    amount: Money(amount, currency),
    deletedAt: deletedAt,
  );
}
