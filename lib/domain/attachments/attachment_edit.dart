import 'package:meta/meta.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/core/ids.dart' as ids;
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// The receipt photos a save of the record form attaches and removes (Story
/// 11.4). The bytes of each new photo are already kept on the device under its
/// ID (`PendingPhotoStore`); the save writes only the documents.
@immutable
final class AttachmentEdit {
  /// Creates an edit.
  const new({this.newIds = const [], this.removed = const []});

  /// No photo attached or removed.
  static const AttachmentEdit none = AttachmentEdit();

  /// The IDs of the photos to attach, in the order the user added them.
  final List<String> newIds;

  /// The stored photos of the transaction the user removed.
  final List<Attachment> removed;

  /// Whether the edit changes nothing.
  bool get isEmpty => newIds.isEmpty && removed.isEmpty;
}

/// The changes of the photos that go with the save of transaction
/// [transactionId], in the same operation (and so the same batch):
///
/// - a new photo for each ID in [edit] ([AttachmentStatus.pendingUpload]);
/// - a delete of each photo in [edit] removed;
/// - when [moves] (the transaction changes zone, AD-22, Story 6.5), for each
///   other live photo it has in [snapshot]: a delete of the stored one and a
///   new one ([AttachmentStatus.pendingMove]) the writer puts in the zone the
///   transaction goes to; the upload service copies the file and deletes the
///   old one.
///
/// The writer sets the zone and the path of a new photo.
List<AttachmentChange> attachmentChangesOf(
  LedgerSnapshot snapshot,
  String transactionId,
  AttachmentEdit edit, {
  bool moves = false,
  String Function()? newId,
}) {
  final makeId = newId ?? ids.newId;
  final removedIds = {for (final photo in edit.removed) photo.id};
  final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  return [
    for (final id in edit.newIds)
      AttachmentChange.create(
        Attachment(
          id: id,
          transactionId: transactionId,
          status: AttachmentStatus.pendingUpload,
          editedAt: epoch,
        ),
      ),
    for (final photo in edit.removed) AttachmentChange.delete(photo),
    if (moves)
      for (final photo in snapshot.attachmentsOf(transactionId))
        if (!removedIds.contains(photo.id)) ...[
          AttachmentChange.create(
            Attachment(
              id: makeId(),
              transactionId: transactionId,
              status: AttachmentStatus.pendingMove,
              // A photo whose own move did not finish: its file is still
              // where that move started.
              sourcePath: photo.status == AttachmentStatus.pendingMove
                  ? photo.sourcePath
                  : photo.path,
              editedAt: epoch,
            ),
          ),
          AttachmentChange.delete(photo),
        ],
  ];
}
