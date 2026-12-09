import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

/// The longest side of a compressed receipt photo, in pixels.
const int attachmentMaxSide = 1600;

/// The JPEG quality of a compressed receipt photo.
const int attachmentJpegQuality = 80;

/// The most bytes a receipt photo may have in Storage (the Storage Rules
/// refuse more).
const int attachmentMaxBytes = 10 * 1024 * 1024;

/// Where the file of an attachment is, as far as the app knows (`status` of
/// an `attachments` document).
enum AttachmentStatus {
  /// The document is written; the file waits on the device to be uploaded.
  pendingUpload('pending_upload'),

  /// The file is in Storage at the document's path.
  uploaded('uploaded'),

  /// The transaction changed zone: the file waits to be copied from
  /// `sourcePath` to `path` (AD-22).
  pendingMove('pending_move');

  new(this.wireName);

  /// The value stored in `status`.
  final String wireName;

  /// The status stored as [value], or `null` when [value] is not one.
  static AttachmentStatus? fromWire(Object? value) {
    for (final status in values) {
      if (status.wireName == value) return status;
    }
    return null;
  }
}

/// The Storage path of attachment [id] in a zone: the shared book when
/// [membershipId] is `null`, otherwise the private zone of that membership.
String attachmentStoragePath(
  String householdId,
  String? membershipId,
  String id,
) => membershipId == null
    ? 'households/$householdId/attachments/$id.jpg'
    : 'households/$householdId/private/$membershipId/attachments/$id.jpg';

/// A receipt photo of a transaction (Ảnh hoá đơn, Story 11.4): a companion
/// document `attachments/{id}` in the zone of its transaction. The file is
/// in Storage at [path]; this document only tells where it is and what
/// state it is in. It carries no name and no note.
@immutable
final class Attachment {
  /// Creates an attachment.
  const new({
    required this.id,
    required this.transactionId,
    required this.status,
    required this.editedAt,
    this.path = '',
    this.sourcePath,
    this.membershipId,
    this.createdBy = '',
    this.deletedAt,
  });

  /// The attachment ID, a UUID v7 the app generates.
  final String id;

  /// The transaction the photo belongs to; never changes.
  final String transactionId;

  /// Where the file is.
  final AttachmentStatus status;

  /// The Storage path of the file; the writer sets it on create.
  final String path;

  /// The Storage path the file is copied from, only while [status] is
  /// [AttachmentStatus.pendingMove].
  final String? sourcePath;

  /// The membership of the private zone the document is in, or `null` for
  /// the shared book; the writer sets it on create.
  final String? membershipId;

  /// The user who attached the photo; the writer stamps it on create.
  final String createdBy;

  /// The device time of the last write, UTC; the writer stamps it.
  final DateTime editedAt;

  /// When the photo was removed (soft delete), or `null`.
  final DateTime? deletedAt;

  /// Whether the photo is removed.
  bool get isDeleted => deletedAt != null;

  /// This attachment with the given fields changed; [sourcePath] and
  /// [deletedAt] can be cleared with `clearSourcePath` and `clearDeletedAt`.
  Attachment copyWith({
    AttachmentStatus? status,
    String? path,
    String? sourcePath,
    bool clearSourcePath = false,
    String? membershipId,
    bool setZone = false,
    String? createdBy,
    DateTime? editedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) => Attachment(
    id: id,
    transactionId: transactionId,
    status: status ?? this.status,
    path: path ?? this.path,
    sourcePath: clearSourcePath ? null : (sourcePath ?? this.sourcePath),
    membershipId: setZone ? membershipId : this.membershipId,
    createdBy: createdBy ?? this.createdBy,
    editedAt: editedAt ?? this.editedAt,
    deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
  );

  @override
  bool operator ==(Object other) =>
      other is Attachment &&
      other.id == id &&
      other.transactionId == transactionId &&
      other.status == status &&
      other.path == path &&
      other.sourcePath == sourcePath &&
      other.membershipId == membershipId &&
      other.createdBy == createdBy &&
      other.editedAt == editedAt &&
      other.deletedAt == deletedAt;

  @override
  int get hashCode => Object.hash(
    id,
    transactionId,
    status,
    path,
    sourcePath,
    membershipId,
    createdBy,
    editedAt,
    deletedAt,
  );

  @override
  String toString() => 'Attachment($id, ${status.wireName})';
}

bool _isDocId(String value) => value.isNotEmpty && !value.contains('/');

/// [InvalidDataFailure] unless [attachment] is valid: an ID and a
/// transaction ID that are safe in a path, and a `sourcePath` exactly when
/// the status is [AttachmentStatus.pendingMove].
Result<Attachment, Failure> validateAttachment(Attachment attachment) {
  final moving = attachment.status == AttachmentStatus.pendingMove;
  final source = attachment.sourcePath;
  if (!_isDocId(attachment.id) ||
      !_isDocId(attachment.transactionId) ||
      moving != (source != null && source.isNotEmpty)) {
    return const Err(InvalidDataFailure());
  }
  return Ok(attachment);
}
