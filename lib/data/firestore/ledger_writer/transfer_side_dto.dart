import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// Which side of a transfer a private fund is on.
enum TransferSide {
  /// The money leaves the fund.
  source('source'),

  /// The money enters the fund.
  dest('dest');

  new(this.wireName);

  /// The value stored in the `side` field.
  final String wireName;

  /// The side stored as [value], or `null` when [value] is not one.
  static TransferSide? fromWire(Object? value) {
    for (final side in values) {
      if (side.wireName == value) return side;
    }
    return null;
  }
}

/// Field names of a `transfer_sides` document.
abstract final class TransferSideFields {
  /// `side`: see [TransferSideDto.side].
  static const String side = 'side';

  /// `fund_id`: see [TransferSideDto.fundId].
  static const String fundId = 'fund_id';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    side,
    fundId,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `transfer_sides` collection (AD-3): in the private
/// zone of a fund's owner, with the ID of a shared-book transfer, it tells
/// which real fund stands behind that transfer's `pf:` side. Create only.
/// Unknown fields read from a document stay in [extra] and are written back
/// as they are.
@immutable
final class TransferSideDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.side,
    required this.fundId,
    required this.createdBy,
    required this.createdAt,
    required this.stamp,
    this.extra = const {},
  });

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type. Moments must already be
  /// `DateTime`.
  static Result<TransferSideDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final side = TransferSide.fromWire(map[TransferSideFields.side]);
    final reader = FieldReader(map);
    final dto = TransferSideDto(
      id: reader.string(LedgerFields.id),
      side: side ?? TransferSide.source,
      fundId: reader.string(TransferSideFields.fundId),
      createdBy: reader.string(LedgerFields.createdBy),
      createdAt: reader.time(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(TransferSideFields.all),
    );
    return reader.ok && stamp.isOk && side != null
        ? Ok(dto)
        : const Err(InvalidDataFailure());
  }

  static final WriteStamp _emptyStamp = WriteStamp(
    writeOp: WriteOp.create,
    writeId: '',
    editedAt: DateTime.utc(1970),
    updatedBy: '',
  );

  /// The ID of the transfer.
  final String id;

  /// The side of the transfer the fund is on.
  final TransferSide side;

  /// The real ID of the private fund.
  final String fundId;

  /// The uid of the writer.
  final String createdBy;

  /// The device time of the write.
  final DateTime createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    TransferSideFields.side: side.wireName,
    TransferSideFields.fundId: fundId,
    LedgerFields.createdBy: createdBy,
    LedgerFields.createdAt: createdAt.toUtc(),
    ...stamp.toMap(),
  };
}
