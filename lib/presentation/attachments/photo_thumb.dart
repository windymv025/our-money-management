import 'dart:typed_data';

import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Side of a `photo-thumb` (UX-DR69), in logical pixels.
const double photoThumbSize = 64;

/// Side of the touch target of the round remove button of a `photo-thumb`.
const double photoRemoveTarget = 48;

/// Side of the round remove button itself, inside its touch target.
const double photoRemoveSize = 24;

/// What a `photo-thumb` says about its file.
enum PhotoThumbStatus {
  /// Nothing: the file is in Storage.
  none,

  /// "Chờ tải": the upload waits (offline, or not started yet).
  pending,

  /// "Chưa tải được": the upload failed; the photo can be tried again.
  failed,
}

/// DESIGN `photo-thumb`: a 64 px rounded thumbnail of a receipt photo
/// (Story 11.4, UX-DR69), with an optional round remove button whose touch
/// target is 48 px, a status label (`pending-container` for "Chờ tải",
/// `error-container` for "Chưa tải được") and, for a failed photo, "Thử lại".
///
/// The thumbnail opens the viewer when [onOpen] is set. Screen readers read
/// the thumbnail as a button "Ảnh hoá đơn {index} trên {total}", with the
/// status after it.
class PhotoThumb extends StatelessWidget {
  /// Creates the thumbnail of [bytes] (`null` while they load or cannot be
  /// read) as photo [index] of [total] (1-based).
  const new({
    required this.bytes,
    required this.index,
    required this.total,
    this.status = PhotoThumbStatus.none,
    this.onOpen,
    this.onRemove,
    this.onRetry,
    super.key,
  });

  /// The compressed JPEG, or `null`.
  final Uint8List? bytes;

  /// The position of the photo, from 1.
  final int index;

  /// How many photos the transaction has.
  final int total;

  /// The upload state shown under the thumbnail.
  final PhotoThumbStatus status;

  /// Opens the viewer, or `null` when the thumbnail does nothing.
  final VoidCallback? onOpen;

  /// Removes the photo, or `null` for no remove button.
  final VoidCallback? onRemove;

  /// Tries the upload again; shown with [PhotoThumbStatus.failed] only.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final data = bytes;
    final label = switch (status) {
      PhotoThumbStatus.none => null,
      PhotoThumbStatus.pending => l10n.photoPending,
      PhotoThumbStatus.failed => l10n.photoFailed,
    };
    final spoken = [l10n.photoThumbLabel(index, total), ?label].join('. ');
    final thumb = ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
      child: SizedBox.square(
        dimension: photoThumbSize,
        child: ColoredBox(
          color: colors.surfaceContainerHigh,
          child: data == null
              ? Icon(
                  Symbols.image_rounded,
                  color: colors.onSurfaceVariant,
                  size: AppSpacing.spaceLg,
                )
              : Image.memory(
                  data,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  cacheWidth: (photoThumbSize * 3).round(),
                  excludeFromSemantics: true,
                ),
        ),
      ),
    );
    // The remove button overlaps the top corner of the thumbnail; the
    // stack leaves room for its whole touch target so it can be hit.
    final inset = onRemove == null ? 0.0 : photoRemoveTarget / 2;
    Widget underThumb(Widget child) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: SizedBox(width: photoThumbSize, child: child),
    );
    return SizedBox(
      width: photoThumbSize + inset,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              Padding(
                padding: EdgeInsetsDirectional.only(top: inset, end: inset),
                child: Semantics(
                  button: onOpen != null,
                  label: spoken,
                  excludeSemantics: true,
                  onTap: onOpen,
                  child: InkWell(
                    onTap: onOpen,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppRadius.md),
                    ),
                    child: thumb,
                  ),
                ),
              ),
              if (onRemove != null)
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: Semantics(
                    button: true,
                    label: l10n.photoRemove(index),
                    excludeSemantics: true,
                    onTap: onRemove,
                    child: SizedBox.square(
                      dimension: photoRemoveTarget,
                      child: InkResponse(
                        onTap: onRemove,
                        radius: photoRemoveTarget / 2,
                        child: Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.inverseSurface,
                              shape: BoxShape.circle,
                            ),
                            child: SizedBox.square(
                              dimension: photoRemoveSize,
                              child: Icon(
                                Symbols.close_rounded,
                                size: AppSpacing.spaceMd,
                                color: colors.inverseOnSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (label != null) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            underThumb(
              _StatusLabel(
                text: label,
                background: status == PhotoThumbStatus.failed
                    ? colors.errorContainer
                    : colors.pendingContainer,
                foreground: status == PhotoThumbStatus.failed
                    ? colors.onErrorContainer
                    : colors.onPendingContainer,
              ),
            ),
          ],
          if (status == PhotoThumbStatus.failed && onRetry != null)
            underThumb(
              Semantics(
                button: true,
                label: l10n.photoRetrySpoken(index),
                excludeSemantics: true,
                onTap: onRetry,
                child: TextButton(
                  key: ValueKey('photo-retry-$index'),
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(photoThumbSize, 48),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  child: Text(
                    l10n.photoRetry,
                    style: AppTypography.labelMd.copyWith(
                      color: colors.primary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const new({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.space2xs,
        horizontal: AppSpacing.spaceXs,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 2,
        style: AppTypography.labelSm.copyWith(color: foreground),
      ),
    ),
  );
}
