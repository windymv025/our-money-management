import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/attachments/attachment_thumb.dart';
import 'package:our_money/presentation/attachments/photo_viewer.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The receipt photos of a transaction on S12 (Story 11.4): a heading and a
/// `photo-thumb` for each of [photos] with its upload status ("Chờ tải",
/// "Chưa tải được" with "Thử lại"); a tap opens the full-screen viewer.
/// Every member who sees the transaction sees them.
class TransactionPhotos extends StatelessWidget {
  /// Creates the section for [photos], the live photos in display order.
  const new({required this.photos, super.key});

  /// The live photos of the transaction.
  final List<Attachment> photos;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.detailPhotosTitle,
            style: AppTypography.labelMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            for (final (index, photo) in photos.indexed)
              AttachmentThumb(
                key: ValueKey('detail-photo-${photo.id}'),
                attachment: photo,
                index: index + 1,
                total: photos.length,
                onOpen: () => showPhotoViewer(
                  context,
                  photos: photos,
                  initialIndex: index,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
