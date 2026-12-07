import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// Field names of an `installment_plans` document.
abstract final class InstallmentPlanFields {
  /// `transaction_id`: see [InstallmentPlanDto.transactionId].
  static const String transactionId = 'transaction_id';

  /// `card_account_id`: see [InstallmentPlanDto.cardAccountId].
  static const String cardAccountId = 'card_account_id';

  /// `n`: see [InstallmentPlanDto.n].
  static const String n = 'n';

  /// `start_cycle`: see [InstallmentPlanDto.startCycle].
  static const String startCycle = 'start_cycle';

  /// `part_amount`: see [InstallmentPlanDto.partAmount].
  static const String partAmount = 'part_amount';

  /// `currency`: see [InstallmentPlanDto.currency].
  static const String currency = 'currency';

  /// `settle_cycle`: see [InstallmentPlanDto.settleCycle].
  static const String settleCycle = 'settle_cycle';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    transactionId,
    cardAccountId,
    n,
    startCycle,
    partAmount,
    currency,
    settleCycle,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `installment_plans` collection (AD-20, Story 7.3), in
/// the shared book only.
///
/// [createdBy] and [createdAt] are set only when the writer creates the
/// document, and left out of the map otherwise. Unknown fields read from a
/// document stay in [extra] and are written back as they are.
@immutable
final class InstallmentPlanDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.transactionId,
    required this.cardAccountId,
    required this.n,
    required this.startCycle,
    required this.partAmount,
    required this.currency,
    required this.stamp,
    this.settleCycle,
    this.deletedAt,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [plan] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromPlan(
    InstallmentPlan plan, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => InstallmentPlanDto(
    id: plan.id,
    transactionId: plan.transactionId,
    cardAccountId: plan.cardAccountId,
    n: plan.n,
    startCycle: plan.startCycle.iso,
    partAmount: plan.partAmount.minor,
    currency: plan.partAmount.currency,
    settleCycle: plan.settleCycle?.iso,
    deletedAt: plan.deletedAt?.toUtc(),
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
    stamp: stamp,
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type, or `start_cycle` is not a day.
  static Result<InstallmentPlanDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final startCycle = reader.string(InstallmentPlanFields.startCycle);
    final settleCycle = reader.optionalString(
      InstallmentPlanFields.settleCycle,
    );
    final dto = InstallmentPlanDto(
      id: reader.string(LedgerFields.id),
      transactionId: reader.string(InstallmentPlanFields.transactionId),
      cardAccountId: reader.string(InstallmentPlanFields.cardAccountId),
      n: reader.integer(InstallmentPlanFields.n),
      startCycle: startCycle,
      partAmount: reader.integer(InstallmentPlanFields.partAmount),
      currency: reader.string(InstallmentPlanFields.currency),
      settleCycle: settleCycle,
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
      createdBy: reader.optionalString(LedgerFields.createdBy),
      createdAt: reader.optionalTime(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(InstallmentPlanFields.all),
    );
    final valid =
        reader.ok &&
        stamp.isOk &&
        CalendarDay.tryParse(startCycle) != null &&
        (settleCycle == null || CalendarDay.tryParse(settleCycle) != null);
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

  /// The expense the plan belongs to.
  final String transactionId;

  /// The credit card account.
  final String cardAccountId;

  /// The number of parts.
  final int n;

  /// The closing date of the first cycle, `YYYY-MM-DD`.
  final String startCycle;

  /// The part amount in minor units of [currency].
  final int partAmount;

  /// The ISO 4217 code of [partAmount].
  final String currency;

  /// The closing date the rest of the plan was settled into, `YYYY-MM-DD`,
  /// or `null` (Story 7.4).
  final String? settleCycle;

  /// When the plan was soft-deleted, or `null`.
  final DateTime? deletedAt;

  /// The uid of the creator, when known.
  final String? createdBy;

  /// When the plan was created, when known.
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
    InstallmentPlanFields.transactionId: transactionId,
    InstallmentPlanFields.cardAccountId: cardAccountId,
    InstallmentPlanFields.n: n,
    InstallmentPlanFields.startCycle: startCycle,
    InstallmentPlanFields.partAmount: partAmount,
    InstallmentPlanFields.currency: currency,
    InstallmentPlanFields.settleCycle: settleCycle,
    LedgerFields.deletedAt: deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The plan this document stores. [startCycle] was checked by [fromMap];
  /// a DTO built by hand with a bad day reads as the epoch day.
  InstallmentPlan toPlan() => InstallmentPlan(
    id: id,
    transactionId: transactionId,
    cardAccountId: cardAccountId,
    n: n,
    startCycle: CalendarDay.tryParse(startCycle) ?? CalendarDay(1970, 1, 1),
    partAmount: Money(partAmount, currency),
    settleCycle: settleCycle == null
        ? null
        : CalendarDay.tryParse(settleCycle!),
    deletedAt: deletedAt,
  );
}
