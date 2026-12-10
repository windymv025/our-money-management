// The receipt photo widgets of Story 11.4: the `photo-thumb`, the full-screen
// viewer, and the photos on S12 (shown to a viewer too).

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/attachments/photo_thumb.dart';
import 'package:our_money/presentation/attachments/photo_viewer.dart';
import 'package:our_money/services/pending_photo_store.dart';

import '../../support/book_harness.dart';
import '../../support/fake_attachment_storage.dart';
import '../../support/fake_photo_services.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/theme_harness.dart';

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

final Uint8List _bytes = testPhotoBytes();

Widget _thumb({
  PhotoThumbStatus status = PhotoThumbStatus.none,
  VoidCallback? onOpen,
  VoidCallback? onRemove,
  VoidCallback? onRetry,
  Uint8List? bytes,
}) => themedApp(
  home: Scaffold(
    body: Center(
      child: PhotoThumb(
        bytes: bytes ?? _bytes,
        index: 2,
        total: 5,
        status: status,
        onOpen: onOpen,
        onRemove: onRemove,
        onRetry: onRetry,
      ),
    ),
  ),
);

/// The photos [count] of transaction `T`, uploaded, with files in [storage].
List<Attachment> _photos(int count, FakeAttachmentStorage storage) => [
  for (var i = 1; i <= count; i++)
    attachment('p$i', status: AttachmentStatus.uploaded, path: 'file-$i.jpg'),
];

void main() {
  group('PhotoThumb', () {
    testWidgets('is 64 px; a remove button has a 48 px touch target', (
      tester,
    ) async {
      var removed = 0;
      await tester.pumpWidget(_thumb(onRemove: () => removed++));
      final image = find.byType(Image);
      expect(tester.getSize(image).width, photoThumbSize);
      final remove = find.bySemanticsLabel(_vi.photoRemove(2));
      expect(tester.getSize(remove).shortestSide, 48);
      await tester.tap(remove);
      expect(removed, 1);
    });

    testWidgets('"Chờ tải" is in a pending-container label and read after '
        'the photo label', (tester) async {
      await tester.pumpWidget(_thumb(status: PhotoThumbStatus.pending));
      expect(find.text(_vi.photoPending), findsOneWidget);
      expect(find.text(_vi.photoRetry), findsNothing);
      expect(
        find.bySemanticsLabel(
          '${_vi.photoThumbLabel(2, 5)}. ${_vi.photoPending}',
        ),
        findsOneWidget,
      );
    });

    testWidgets('"Chưa tải được" comes with "Thử lại" on that photo', (
      tester,
    ) async {
      var retried = 0;
      await tester.pumpWidget(
        _thumb(status: PhotoThumbStatus.failed, onRetry: () => retried++),
      );
      expect(find.text(_vi.photoFailed), findsOneWidget);
      await tester.tap(find.text(_vi.photoRetry));
      expect(retried, 1);
      expect(find.bySemanticsLabel(_vi.photoRetrySpoken(2)), findsOneWidget);
    });

    testWidgets('an uploaded photo has no label; a tap opens it', (
      tester,
    ) async {
      var opened = 0;
      await tester.pumpWidget(_thumb(onOpen: () => opened++));
      expect(find.text(_vi.photoPending), findsNothing);
      expect(find.text(_vi.photoFailed), findsNothing);
      await tester.tap(find.byType(Image));
      expect(opened, 1);
    });

    testWidgets('a photo with no bytes yet shows a placeholder', (
      tester,
    ) async {
      await tester.pumpWidget(
        themedApp(
          home: const Scaffold(
            body: PhotoThumb(bytes: null, index: 1, total: 1),
          ),
        ),
      );
      expect(find.byType(Image), findsNothing);
    });
  });

  group('PhotoViewerScreen', () {
    late FakeAttachmentStorage storage;
    late FakePhotoSaver saver;

    Future<void> openViewer(
      WidgetTester tester, {
      int count = 5,
      int initial = 1,
      List<int> missing = const [],
      String? snackBarBefore,
    }) async {
      setUpTestView(tester);
      storage = FakeAttachmentStorage();
      saver = FakePhotoSaver();
      final photos = _photos(count, storage);
      for (final (i, photo) in photos.indexed) {
        if (!missing.contains(i)) {
          storage.files[photo.path] = testPhotoBytes(shade: 30 * (i + 1));
        }
      }
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            attachmentStorageProvider.overrideWithValue(storage),
            pendingPhotoStoreProvider.overrideWithValue(
              MemoryPendingPhotoStore(),
            ),
            photoSaverProvider.overrideWithValue(saver),
          ],
          child: themedApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    if (snackBarBefore != null) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(snackBarBefore)));
                    }
                    unawaited(
                      showPhotoViewer(
                        context,
                        photos: photos,
                        initialIndex: initial,
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows "Ảnh 2 trên 5", Trước / Sau, "Lưu về máy" and "Đóng"', (
      tester,
    ) async {
      await openViewer(tester);
      expect(find.text(_vi.photoViewerPosition(2, 5)), findsOneWidget);
      expect(find.text(_vi.photoViewerPrevious), findsOneWidget);
      expect(find.text(_vi.photoViewerNext), findsOneWidget);
      expect(find.text(_vi.photoViewerSave), findsOneWidget);
      expect(find.byTooltip(_vi.photoViewerClose), findsOneWidget);
      expect(
        find.bySemanticsLabel(_vi.photoViewerPosition(2, 5)),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(_vi.photoThumbLabel(2, 5)), findsOneWidget);
    });

    testWidgets('Sau and Trước move between photos, and are off at the '
        'ends', (tester) async {
      await openViewer(tester, count: 3, initial: 0);
      TextButton button(String key) =>
          tester.widget<TextButton>(find.byKey(ValueKey(key)));
      expect(button('photo-viewer-previous').onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('photo-viewer-next')));
      await tester.pumpAndSettle();
      expect(find.text(_vi.photoViewerPosition(2, 3)), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('photo-viewer-next')));
      await tester.pumpAndSettle();
      expect(find.text(_vi.photoViewerPosition(3, 3)), findsOneWidget);
      expect(button('photo-viewer-next').onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('photo-viewer-previous')));
      await tester.pumpAndSettle();
      expect(find.text(_vi.photoViewerPosition(2, 3)), findsOneWidget);
    });

    testWidgets('a snackbar of the screen below does not cover Trước / '
        'Sau', (tester) async {
      await openViewer(tester, count: 3, initial: 0, snackBarBefore: 'Đã lưu');
      expect(find.text('Đã lưu'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('photo-viewer-next')));
      await tester.pumpAndSettle();
      expect(find.text(_vi.photoViewerPosition(2, 3)), findsOneWidget);
    });

    testWidgets('a swipe goes to the next photo', (tester) async {
      await openViewer(tester, count: 3, initial: 0);
      await tester.fling(
        find.byKey(const ValueKey('photo-viewer-pages')),
        const Offset(-300, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text(_vi.photoViewerPosition(2, 3)), findsOneWidget);
    });

    testWidgets('"Lưu về máy" saves the photo on view and says so; a failed '
        'save says so too', (tester) async {
      await openViewer(tester);
      await tester.tap(find.byKey(const ValueKey('photo-viewer-save')));
      await tester.pumpAndSettle();
      expect(saver.saved, ['receipt-p2.jpg']);
      expect(find.text(_vi.photoSaved), findsOneWidget);

      saver.works = false;
      await tester.tap(find.byKey(const ValueKey('photo-viewer-save')));
      await tester.pumpAndSettle();
      expect(find.text(_vi.photoSaveFailed), findsOneWidget);
    });

    testWidgets('a photo whose file cannot be read says so; save fails', (
      tester,
    ) async {
      await openViewer(tester, missing: [1]);
      expect(find.text(_vi.photoLoadFailed), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('photo-viewer-save')));
      await tester.pumpAndSettle();
      expect(saver.saved, isEmpty);
      expect(find.text(_vi.photoSaveFailed), findsOneWidget);
    });

    testWidgets('"Đóng" closes the viewer', (tester) async {
      await openViewer(tester);
      await tester.tap(find.byKey(const ValueKey('photo-viewer-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('photo-viewer')), findsNothing);
    });
  });

  group('photos on S12', () {
    final source = expense(
      'tx-src',
      amount: vnd(50000),
      categoryId: bookFoodId,
      account: owned(bookWalletId),
      note: 'Chợ',
    );

    Future<FakeAttachmentStorage> open(
      WidgetTester tester, {
      HouseholdRole role = HouseholdRole.owner,
      List<Attachment>? photos,
    }) async {
      final server = bookServer([source]);
      final storage = FakeAttachmentStorage();
      final list =
          photos ??
          [
            attachment(
              'a',
              transactionId: 'tx-src',
              status: AttachmentStatus.uploaded,
              path: 'file-a.jpg',
            ),
            attachment('b', transactionId: 'tx-src'),
          ];
      for (final photo in list) {
        seedAttachment(server, photo);
        storage.files[photo.path] = _bytes;
      }
      await pumpRecord(
        tester,
        server,
        role: role,
        location: '/book/transaction/tx-src',
        overrides: [
          attachmentStorageProvider.overrideWithValue(storage),
          pendingPhotoStoreProvider.overrideWithValue(
            MemoryPendingPhotoStore(),
          ),
        ],
      );
      return storage;
    }

    testWidgets('shows each photo with its status; a viewer sees them too, '
        'with no remove button', (tester) async {
      await open(tester, role: HouseholdRole.viewer);
      final section = find.byKey(const ValueKey('transaction-detail-photos'));
      await tester.ensureVisible(section);
      await tester.pumpAndSettle();
      expect(find.text(_vi.detailPhotosTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('detail-photo-a')), findsOneWidget);
      expect(find.byKey(const ValueKey('detail-photo-b')), findsOneWidget);
      // The one waiting for its upload says so; the other says nothing.
      expect(find.text(_vi.photoPending), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Xoá ảnh')), findsNothing);
    });

    testWidgets('a tap on a photo opens the viewer at it: "Ảnh 2 trên 2"', (
      tester,
    ) async {
      await open(tester);
      final thumb = find.byKey(const ValueKey('detail-photo-b'));
      await tester.ensureVisible(thumb);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: thumb, matching: find.byType(Image)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('photo-viewer')), findsOneWidget);
      expect(find.text(_vi.photoViewerPosition(2, 2)), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('photo-viewer-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('photo-viewer')), findsNothing);
    });

    testWidgets('a removed photo is not shown; no photos, no section', (
      tester,
    ) async {
      await open(
        tester,
        photos: [
          attachment('gone', transactionId: 'tx-src', deletedAt: fixedMoment),
        ],
      );
      expect(
        find.byKey(const ValueKey('transaction-detail-photos')),
        findsNothing,
      );
    });
  });
}
