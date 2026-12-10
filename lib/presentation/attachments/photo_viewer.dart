import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/attachments/attachment_thumb.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The viewer is always dark: light text on the scrim colour in both themes.
final Color _viewerFore = AppColors.dark.onSurface;
final Color _viewerDim = _viewerFore.withValues(alpha: 0.38);

/// Opens the full-screen viewer of [photos] at the one at [initialIndex]
/// (Story 11.4).
Future<void> showPhotoViewer(
  BuildContext context, {
  required List<Attachment> photos,
  int initialIndex = 0,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) =>
        PhotoViewerScreen(photos: photos, initialIndex: initialIndex),
  ),
);

/// The full-screen viewer of the receipt photos of a transaction: swipe or
/// "Trước" / "Sau" between photos, the position "Ảnh 2 trên 5", "Lưu về máy"
/// and "Đóng". Pinch to zoom. A photo that cannot be read says so (offline
/// and not opened before); everything has a screen-reader label.
///
/// The viewer has its own [ScaffoldMessenger]: a snackbar of the screen
/// below, such as "Đã lưu" of the record form that saved the photos, would
/// otherwise show over "Trước" / "Sau" until it hides.
class PhotoViewerScreen extends ConsumerStatefulWidget {
  /// Creates the viewer of [photos], showing the one at [initialIndex].
  const new({required this.photos, this.initialIndex = 0, super.key});

  /// The photos, in the order of the thumbnails.
  final List<Attachment> photos;

  /// The photo shown first, from 0.
  final int initialIndex;

  @override
  ConsumerState<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<PhotoViewerScreen> {
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;
  bool _saving = false;
  final GlobalKey<ScaffoldMessengerState> _messenger = GlobalKey();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _go(int index) async {
    if (index < 0 || index >= widget.photos.length) return;
    await _pages.animateToPage(
      index,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final photo = widget.photos[_index];
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    var saved = false;
    try {
      final bytes = await ref.read(
        attachmentBytesProvider(
          photo.id,
          attachmentReadPath(photo),
          photo.status.wireName,
        ).future,
      );
      if (bytes != null) {
        saved = await ref
            .read(photoSaverProvider)
            .save('receipt-${photo.id}.jpg', bytes);
      }
    } on Object {
      saved = false;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('photo-viewer-snackbar'),
          content: Text(saved ? l10n.photoSaved : l10n.photoSaveFailed),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = widget.photos.length;
    final position = l10n.photoViewerPosition(_index + 1, total);
    return ScaffoldMessenger(
      key: _messenger,
      child: Scaffold(
        key: const ValueKey('photo-viewer'),
        backgroundColor: context.appColors.scrim,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceSm,
                ),
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      label: l10n.photoViewerClose,
                      excludeSemantics: true,
                      child: IconButton(
                        key: const ValueKey('photo-viewer-close'),
                        tooltip: l10n.photoViewerClose,
                        color: _viewerFore,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Symbols.close_rounded),
                      ),
                    ),
                    const Spacer(),
                    Semantics(
                      liveRegion: true,
                      container: true,
                      label: position,
                      excludeSemantics: true,
                      child: Text(
                        position,
                        key: const ValueKey('photo-viewer-position'),
                        style: AppTypography.labelLg.copyWith(
                          color: _viewerFore,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      key: const ValueKey('photo-viewer-save'),
                      onPressed: _saving ? null : () => unawaited(_save()),
                      style: TextButton.styleFrom(foregroundColor: _viewerFore),
                      icon: const Icon(Symbols.download_rounded),
                      label: Text(l10n.photoViewerSave),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  key: const ValueKey('photo-viewer-pages'),
                  controller: _pages,
                  itemCount: total,
                  onPageChanged: (index) => setState(() => _index = index),
                  itemBuilder: (context, index) => _ViewerPage(
                    photo: widget.photos[index],
                    index: index,
                    total: total,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceSm),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      key: const ValueKey('photo-viewer-previous'),
                      onPressed: _index > 0
                          ? () => unawaited(_go(_index - 1))
                          : null,
                      style: TextButton.styleFrom(
                        foregroundColor: _viewerFore,
                        disabledForegroundColor: _viewerDim,
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Symbols.chevron_left_rounded),
                      label: Text(l10n.photoViewerPrevious),
                    ),
                    TextButton.icon(
                      key: const ValueKey('photo-viewer-next'),
                      onPressed: _index < total - 1
                          ? () => unawaited(_go(_index + 1))
                          : null,
                      style: TextButton.styleFrom(
                        foregroundColor: _viewerFore,
                        disabledForegroundColor: _viewerDim,
                        minimumSize: const Size(48, 48),
                      ),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Symbols.chevron_right_rounded),
                      label: Text(l10n.photoViewerNext),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ViewerPage extends ConsumerWidget {
  const new({required this.photo, required this.index, required this.total});

  final Attachment photo;
  final int index;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final bytes = ref.watch(
      attachmentBytesProvider(
        photo.id,
        attachmentReadPath(photo),
        photo.status.wireName,
      ),
    );
    return bytes.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _Unavailable(text: l10n.photoLoadFailed),
      data: (data) => data == null
          ? _Unavailable(text: l10n.photoLoadFailed)
          : Semantics(
              image: true,
              label: l10n.photoThumbLabel(index + 1, total),
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(
                  child: Image.memory(
                    data,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => Icon(
                      Symbols.broken_image_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceLg),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTypography.bodyLg.copyWith(color: _viewerFore),
      ),
    ),
  );
}
