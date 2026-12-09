import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/attachments/attachment_thumb.dart';
import 'package:our_money/presentation/attachments/photo_thumb.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Where the photos of the record form come from.
enum PhotoSource {
  /// The camera: one photo.
  camera,

  /// The gallery: any number of photos.
  gallery,
}

/// A photo the user added in the record form, already compressed: kept in
/// memory until "Lưu", which keeps its bytes on the device and writes its
/// attachment document under [id].
@immutable
final class NewPhoto {
  /// Creates a new photo.
  const new({required this.id, required this.bytes});

  /// The attachment ID (a UUID v7).
  final String id;

  /// The compressed JPEG.
  final Uint8List bytes;
}

/// Opens the sheet that asks where the photo comes from; returns the
/// source, or `null` when the sheet is dismissed.
Future<PhotoSource?> showPhotoSourceSheet(BuildContext context) =>
    showAppModalBottomSheet<PhotoSource>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      constraints: pickerSheetConstraintsOf(context),
      builder: (_) => const _PhotoSourceSheet(),
    );

class _PhotoSourceSheet extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return PickerSheetFrame(
      title: l10n.photoSourceTitle,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const ValueKey('photo-source-camera'),
            leading: Icon(Symbols.photo_camera_rounded, color: colors.primary),
            title: Text(l10n.photoSourceCamera),
            onTap: () => Navigator.of(context).pop(PhotoSource.camera),
          ),
          ListTile(
            key: const ValueKey('photo-source-gallery'),
            leading: Icon(Symbols.photo_library_rounded, color: colors.primary),
            title: Text(l10n.photoSourceGallery),
            onTap: () => Navigator.of(context).pop(PhotoSource.gallery),
          ),
        ],
      ),
    );
  }
}

/// DESIGN `input-chip` "Ảnh" ("Ảnh · 2" with two photos) of the record form:
/// opens the camera / gallery sheet.
class RecordPhotoChip extends StatelessWidget {
  /// Creates the chip for [count] photos.
  const new({required this.count, required this.onPressed, super.key});

  /// How many photos the form holds.
  final int count;

  /// Opens the source sheet, or `null` when off.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return ActionChip(
      avatar: Icon(
        Symbols.photo_camera_rounded,
        size: 18,
        color: colors.primary,
      ),
      label: Text(
        count == 0 ? l10n.recordPhotos : l10n.recordPhotosCount(count),
        style: AppTypography.labelMd.copyWith(color: colors.onSurface),
      ),
      backgroundColor: colors.surfaceContainerLow,
      side: BorderSide(color: colors.outline),
      shape: const StadiumBorder(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onPressed: onPressed,
    );
  }
}

/// The `photo-thumb` row of the record form (UX-DR69): the stored photos of
/// the transaction being edited, then the photos added in this form (each
/// "Chờ tải", as they upload after "Lưu"), each with a round button that
/// removes it before saving.
class RecordPhotoRow extends ConsumerWidget {
  /// Creates the row.
  const new({
    required this.stored,
    required this.added,
    required this.onRemoveStored,
    required this.onRemoveAdded,
    super.key,
  });

  /// The live stored photos of the transaction, not removed in this form.
  final List<Attachment> stored;

  /// The photos added in this form.
  final List<NewPhoto> added;

  /// Removes a stored photo when the form is saved.
  final ValueChanged<Attachment>? onRemoveStored;

  /// Removes an added photo now.
  final ValueChanged<NewPhoto>? onRemoveAdded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = stored.length + added.length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, photo) in stored.indexed) ...[
            AttachmentThumb(
              key: ValueKey('record-photo-${photo.id}'),
              attachment: photo,
              index: index + 1,
              total: total,
              onRemove: onRemoveStored == null
                  ? null
                  : () => onRemoveStored!(photo),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
          ],
          for (final (index, photo) in added.indexed) ...[
            PhotoThumb(
              key: ValueKey('record-photo-${photo.id}'),
              bytes: photo.bytes,
              index: stored.length + index + 1,
              total: total,
              status: PhotoThumbStatus.pending,
              onRemove: onRemoveAdded == null
                  ? null
                  : () => onRemoveAdded!(photo),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
          ],
        ],
      ),
    );
  }
}
