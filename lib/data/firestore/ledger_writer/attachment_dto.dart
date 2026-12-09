import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// Field names of an `attachments` document.
abstract final class AttachmentFields {
  /// `transaction_id`: see [AttachmentDto.transactionId].
  static const String transactionId = 'transaction_id';

  /// `status`: see [AttachmentDto.status].
  static const String status = 'status';

  /// `path`: see [AttachmentDto.path].
  static const String path = 'path';

  /// `source_path`: see [AttachmentDto.sourcePath].
  static const String sourcePath = 'source_path';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    transactionId,
    status,
    path,
    sourcePath,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `attachments` collection (AD-20, Story 11.4), in the
/// shared book and in each private zone.
///
/// [createdBy] and [createdAt] are set only when the writer creates the
/// document, and left out of the map otherwise. Unknown fields read from a
/// document stay in [extra] and are written back as they are.
@immutable
final class AttachmentDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.transactionId,
    required this.status,
    required this.path,
    required this.stamp,
    this.sourcePath,
    this.deletedAt,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [attachment] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromAttachment(
    Attachment attachment, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => AttachmentDto(
    id: attachment.id,
    transactionId: attachment.transactionId,
    status: attachment.status,
    path: attachment.path,
    sourcePath: attachment.sourcePath,
    deletedAt: attachment.deletedAt?.toUtc(),
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
    stamp: stamp,
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type, the status is not one the app
  /// knows, or `source_path` does not fit the status.
  static Result<AttachmentDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final status = AttachmentStatus.fromWire(map[AttachmentFields.status]);
    final dto = AttachmentDto(
      id: reader.string(LedgerFields.id),
      transactionId: reader.string(AttachmentFields.transactionId),
      status: status ?? AttachmentStatus.pendingUpload,
      path: reader.string(AttachmentFields.path),
      sourcePath: reader.optionalString(AttachmentFields.sourcePath),
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
      createdBy: reader.optionalString(LedgerFields.createdBy),
      createdAt: reader.optionalTime(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(AttachmentFields.all),
    );
    final moving = dto.status == AttachmentStatus.pendingMove;
    final valid =
        reader.ok &&
        stamp.isOk &&
        status != null &&
        moving == (dto.sourcePath != null && dto.sourcePath!.isNotEmpty);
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

  /// The transaction the photo belongs to.
  final String transactionId;

  /// Where the file is.
  final AttachmentStatus status;

  /// The Storage path of the file.
  final String path;

  /// The Storage path the file is copied from while `pending_move`.
  final String? sourcePath;

  /// When the photo was soft-deleted, or `null`.
  final DateTime? deletedAt;

  /// The uid of the creator, when known.
  final String? createdBy;

  /// When the document was created, when known.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document; `created_by` and `created_at` are left out when
  /// unknown, so a merge keeps the stored ones. `source_path` is written as
  /// `null` when there is none, so an update can clear it.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    AttachmentFields.transactionId: transactionId,
    AttachmentFields.status: status.wireName,
    AttachmentFields.path: path,
    AttachmentFields.sourcePath: sourcePath,
    LedgerFields.deletedAt: deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The attachment this document stores, in the zone of
  /// [membershipId] (`null` for the shared book).
  Attachment toAttachment(String? membershipId) => Attachment(
    id: id,
    transactionId: transactionId,
    status: status,
    path: path,
    sourcePath: sourcePath,
    membershipId: membershipId,
    createdBy: createdBy ?? '',
    editedAt: stamp.editedAt,
    deletedAt: deletedAt,
  );
}
