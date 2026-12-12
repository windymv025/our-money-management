import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// Field names of a `history` document.
abstract final class HistoryFields {
  /// `transaction_id`: see [HistoryDto.transactionId].
  static const String transactionId = 'transaction_id';

  /// `before`: see [HistoryDto.before].
  static const String before = 'before';

  /// `after`: see [HistoryDto.after].
  static const String after = 'after';

  /// `rejected_version`: `true` on a version the server did not keep, which
  /// the outbox wrote back to the history (Story 3.12). Not one of [all]:
  /// it stays in [HistoryDto.extra].
  static const String rejectedVersion = 'rejected_version';

  /// `via`: see [HistoryDto.via].
  static const String via = 'via';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    transactionId,
    before,
    after,
    via,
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
    this.via,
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
      via: reader.optionalString(HistoryFields.via),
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

  /// What asked for the write when it was not the member themselves (`ai`
  /// for a confirmed AI proposal, Story 14.4), or `null`.
  final String? via;

  /// The uid of the writer.
  final String createdBy;

  /// The device time of the write.
  final DateTime createdAt;

  /// The protocol fields; `write_op` is the operation on the transaction.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// Whether this entry is a version the server did not keep
  /// (`rejected_version`).
  bool get rejectedVersion => extra[HistoryFields.rejectedVersion] == true;

  /// The entry as the domain reads it (Story 3.12), its transaction's sides
  /// read through [resolve] as those of a transaction of the same zone
  /// (AD-4). The `after` transaction takes the entry's writer and time as
  /// its last edit; `before` its own creator and creation time.
  ///
  /// Returns [InvalidDataFailure] when `after` cannot be read; a `before`
  /// that cannot be read is `null`.
  Result<HistoryEntry, Failure> toEntry(
    AccountRef Function(String stored) resolve,
  ) {
    final afterStamp = WriteStamp(
      writeOp: stamp.writeOp,
      writeId: stamp.writeId,
      editedAt: createdAt,
      updatedBy: createdBy,
    );
    final after = contentTransaction(this.after, afterStamp, resolve);
    if (after case Err(:final error)) return Err(error);
    final stored = before;
    Transaction? beforeTransaction;
    if (stored != null) {
      final reader = FieldReader(stored);
      final creator = reader.string(LedgerFields.createdBy);
      final created = reader.time(LedgerFields.createdAt);
      final read = contentTransaction(
        stored,
        WriteStamp(
          writeOp: WriteOp.update,
          writeId: stamp.writeId,
          editedAt: created,
          updatedBy: creator,
        ),
        resolve,
      );
      if (read case Ok(:final value)) beforeTransaction = value;
    }
    return Ok(
      HistoryEntry(
        id: id,
        transactionId: transactionId,
        op: stamp.writeOp,
        before: beforeTransaction,
        after: (after as Ok<Transaction, Failure>).value,
        editedBy: createdBy,
        editedAt: createdAt,
        via: via,
        rejectedVersion: rejectedVersion,
      ),
    );
  }

  /// The whole document.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    HistoryFields.transactionId: transactionId,
    HistoryFields.before: before,
    HistoryFields.after: after,
    if (via != null) HistoryFields.via: via,
    LedgerFields.createdBy: createdBy,
    LedgerFields.createdAt: createdAt.toUtc(),
    ...stamp.toMap(),
  };
}

/// The transaction of [content] (a transaction's content without its
/// protocol fields, as in `before` / `after` of an edit history entry), its
/// protocol fields taken from [stamp] and its sides read through
/// [resolve]; [InvalidDataFailure] when it cannot be read.
Result<Transaction, Failure> contentTransaction(
  Map<String, Object?> content,
  WriteStamp stamp,
  AccountRef Function(String stored) resolve,
) => switch (TransactionDto.fromContent(content, stamp)) {
  Ok(:final value) => value.toTransaction(resolve),
  Err(:final error) => Err(error),
};
