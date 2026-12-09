import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/presentation/attachments/photo_thumb.dart';

/// What a stored photo says about its upload: nothing once it is
/// `uploaded`, "Chờ tải" while it waits, and "Chưa tải được" when this
/// device could not upload it ([failed]).
PhotoThumbStatus attachmentThumbStatus(
  Attachment attachment,
  Set<String> failed,
) {
  if (attachment.status == AttachmentStatus.uploaded) {
    return PhotoThumbStatus.none;
  }
  return failed.contains(attachment.id)
      ? PhotoThumbStatus.failed
      : PhotoThumbStatus.pending;
}

/// The path to read a photo from while it is shown: its own file once
/// uploaded, otherwise the file it is being moved from.
String attachmentReadPath(Attachment attachment) =>
    attachment.status == AttachmentStatus.pendingMove
    ? (attachment.sourcePath ?? attachment.path)
    : attachment.path;

/// A `photo-thumb` of a stored receipt photo: its bytes come from the
/// device (while the upload waits) or from Storage, its status from the
/// upload service of this device (Story 11.4).
class AttachmentThumb extends ConsumerWidget {
  /// Creates the thumbnail of [attachment] as photo [index] of [total].
  const new({
    required this.attachment,
    required this.index,
    required this.total,
    this.onOpen,
    this.onRemove,
    super.key,
  });

  /// The stored photo.
  final Attachment attachment;

  /// The position of the photo, from 1.
  final int index;

  /// How many photos the transaction has.
  final int total;

  /// Opens the viewer, or `null`.
  final VoidCallback? onOpen;

  /// Removes the photo, or `null` for no remove button.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref
        .watch(
          attachmentBytesProvider(
            attachment.id,
            attachmentReadPath(attachment),
            attachment.status.wireName,
          ),
        )
        .value;
    final failed = ref.watch(attachmentFailuresProvider).value ?? const {};
    return PhotoThumb(
      bytes: bytes,
      index: index,
      total: total,
      status: attachmentThumbStatus(attachment, failed),
      onOpen: onOpen,
      onRemove: onRemove,
      onRetry: () => ref.read(attachmentUploaderProvider)?.retry(),
    );
  }
}
