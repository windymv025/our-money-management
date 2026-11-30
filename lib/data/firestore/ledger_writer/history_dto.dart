import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// Field names of a `history` document.
abstract final class HistoryFields {
  /// `transaction_id`: see [HistoryDto.transactionId].
  static const String transactionId = 'transaction_id';

  /// `before`: see [HistoryDto.before].
  static const String before = 'before';

  /// `after`: see [HistoryDto.after].
  static const String after = 'after';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    transactionId,
    before,
    after,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `history` collection (edit history, AD-8): one entry
/// per update, delete or restore of a transaction, in the transaction's
/// zone and batch, with the ID
/// `companionId(transaction_id, 'history:{write_id}')` (AD-7).
///
/// Its `write_op` is the operation on the transaction. [before] and [after]
/// are the transaction's content (aliased as stored, AD-4) without the
/// protocol fields. Unknown fields read from a document stay in [extra] and
/// are written back as they are.
@immutable
final class HistoryDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.transactionId,
    required this.after,
    required this.createdBy,
    required this.createdAt,
    required this.stamp,
    this.before,
    this.extra = const {},
  });

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type. Moments must already be
  /// `DateTime`.
  static Result<HistoryDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final dto = HistoryDto(
      id: reader.string(LedgerFields.id),
      transactionId: reader.string(HistoryFields.transactionId),
      before: reader.optionalMap(HistoryFields.before),
      after: reader.map(HistoryFields.after),
      createdBy: reader.string(LedgerFields.createdBy),
      createdAt: reader.time(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(HistoryFields.all),
    );
    return reader.ok && stamp.isOk ? Ok(dto) : const Err(InvalidDataFailure());
  }

  static final WriteStamp _emptyStamp = WriteStamp(
    writeOp: WriteOp.update,
    writeId: '',
    editedAt: DateTime.utc(1970),
    updatedBy: '',
  );

  /// The entry ID.
  final String id;

  /// The transaction the entry is about.
  final String transactionId;

  /// The transaction's content before the write, or `null` when unknown.
  final Map<String, Object?>? before;

  /// The transaction's content after the write.
  final Map<String, Object?> after;

  /// The uid of the writer.
  final String createdBy;

  /// The device time of the write.
  final DateTime createdAt;

  /// The protocol fields; `write_op` is the operation on the transaction.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    HistoryFields.transactionId: transactionId,
    HistoryFields.before: before,
    HistoryFields.after: after,
    LedgerFields.createdBy: createdBy,
    LedgerFields.createdAt: createdAt.toUtc(),
    ...stamp.toMap(),
  };
}
