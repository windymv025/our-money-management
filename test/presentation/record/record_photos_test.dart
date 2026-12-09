// S11 with receipt photos (Story 11.4): the "Ảnh" chip, the camera / gallery
// sheet, the `photo-thumb` row with a remove button, and what "Lưu" writes.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/services/pending_photo_store.dart';

import '../../support/book_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_photo_services.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

final Uint8List _one = testPhotoBytes(shade: 10);
final Uint8List _two = testPhotoBytes(shade: 90);
final Uint8List _three = testPhotoBytes(shade: 200);

const String _editLocation = '/transaction/edit/tx-src';

final Transaction _source = expense(
  'tx-src',
  amount: vnd(50000),
  categoryId: bookFoodId,
  account: owned(bookWalletId),
  note: 'Chợ',
  createdBy: testUser.uid,
);

List<Map<String, Object?>> _photoDocs(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.contains('/attachments/')) server.document(path)!,
];

/// Opens the edit form of [_source] with fake photo services.
Future<
  ({
    MemoryLedgerServer server,
    FakePhotoPicker picker,
    MemoryPendingPhotoStore store,
  })
>
_open(
  WidgetTester tester, {
  FakePhotoPicker? picker,
  FakePhotoCompressor? compressor,
  void Function(MemoryLedgerServer server)? seed,
}) async {
  final server = bookServer([_source]);
  seed?.call(server);
  final fake = picker ?? FakePhotoPicker();
  final store = MemoryPendingPhotoStore();
  await pumpRecord(
    tester,
    server,
    location: _editLocation,
    overrides: [
      photoPickerProvider.overrideWithValue(fake),
      photoCompressorProvider.overrideWithValue(
        compressor ?? FakePhotoCompressor(),
      ),
      pendingPhotoStoreProvider.overrideWithValue(store),
    ],
  );
  return (server: server, picker: fake, store: store);
}

Future<void> _pickFromGallery(WidgetTester tester) async {
  await tapShown(tester, find.byKey(const ValueKey('record-form-photos')));
  expect(find.text(_vi.photoSourceTitle), findsOneWidget);
  await tester.tap(find.byKey(const ValueKey('photo-source-gallery')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the "Ảnh" chip sits next to "Tag" and opens the camera / '
      'gallery sheet', (tester) async {
    await _open(tester);
    expect(find.text(_vi.recordPhotos), findsOneWidget);
    expect(find.byKey(const ValueKey('record-form-photo-row')), findsNothing);
    await tapShown(tester, find.byKey(const ValueKey('record-form-photos')));
    expect(find.text(_vi.photoSourceCamera), findsOneWidget);
    expect(find.text(_vi.photoSourceGallery), findsOneWidget);
  });

  testWidgets('several photos from the gallery show as a row of thumbnails '
      'each "Chờ tải"; the chip counts them', (tester) async {
    final env = await _open(
      tester,
      picker: FakePhotoPicker(gallery: [_one, _two, _three]),
    );
    await _pickFromGallery(tester);
    expect(env.picker.galleryOpened, 1);
    expect(find.byKey(const ValueKey('record-form-photo-row')), findsOneWidget);
    expect(find.text(_vi.recordPhotosCount(3)), findsOneWidget);
    expect(find.text(_vi.photoPending), findsNWidgets(3));
    expect(find.bySemanticsLabel(_vi.photoRemove(2)), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('${_vi.photoThumbLabel(1, 3)}.*')),
      findsOneWidget,
    );
  });

  testWidgets('a photo from the camera is added; a cancelled camera adds '
      'nothing', (tester) async {
    final picker = FakePhotoPicker(camera: _one);
    await _open(tester, picker: picker);
    await tapShown(tester, find.byKey(const ValueKey('record-form-photos')));
    await tester.tap(find.byKey(const ValueKey('photo-source-camera')));
    await tester.pumpAndSettle();
    expect(picker.cameraOpened, 1);
    expect(find.text(_vi.recordPhotosCount(1)), findsOneWidget);

    picker.camera = null;
    await tapShown(tester, find.byKey(const ValueKey('record-form-photos')));
    await tester.tap(find.byKey(const ValueKey('photo-source-camera')));
    await tester.pumpAndSettle();
    expect(find.text(_vi.recordPhotosCount(1)), findsOneWidget);
  });

  testWidgets('a file that is not an image says so and is left out', (
    tester,
  ) async {
    final bad = Uint8List.fromList([1, 2, 3]);
    await _open(
      tester,
      picker: FakePhotoPicker(gallery: [_one, bad]),
      compressor: FakePhotoCompressor(unreadable: [bad]),
    );
    await _pickFromGallery(tester);
    expect(find.text(_vi.recordPhotosCount(1)), findsOneWidget);
    expect(find.text(_vi.photoReadFailed), findsOneWidget);
  });

  testWidgets('a photo is removed with its round button before saving', (
    tester,
  ) async {
    final env = await _open(
      tester,
      picker: FakePhotoPicker(gallery: [_one, _two, _three]),
    );
    await _pickFromGallery(tester);
    await tapShown(tester, find.bySemanticsLabel(_vi.photoRemove(2)));
    await tester.pumpAndSettle();
    expect(find.text(_vi.recordPhotosCount(2)), findsOneWidget);
    expect(find.text(_vi.photoPending), findsNWidgets(2));

    await tapShown(tester, find.byKey(recordSave));
    // Only the two kept photos are written, in the same batch as the edit.
    final docs = _photoDocs(env.server);
    expect(docs, hasLength(2));
    final edit = storedTransaction(env.server, 'tx-src')!;
    for (final doc in docs) {
      expect(doc['transaction_id'], 'tx-src');
      expect(doc['status'], 'pending_upload');
      expect(doc['write_id'], edit['write_id']);
      expect(
        doc['path'],
        'households/$testHouseholdId/attachments/${doc['id']}.jpg',
      );
      expect(doc['created_by'], testUser.uid);
    }
    // The bytes wait on the device for the upload.
    expect(env.store.ids, {for (final doc in docs) doc['id']});
  });

  testWidgets('a photo the user removed is not written', (tester) async {
    final env = await _open(tester, picker: FakePhotoPicker(gallery: [_one]));
    await _pickFromGallery(tester);
    await tapShown(tester, find.bySemanticsLabel(_vi.photoRemove(1)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('record-form-photo-row')), findsNothing);
    await tapShown(tester, find.byKey(recordSave));
    expect(_photoDocs(env.server), isEmpty);
    expect(env.store.ids, isEmpty);
  });

  testWidgets('a stored photo of the transaction shows in the row and its '
      'removal is saved as a soft delete', (tester) async {
    final stored = attachment(
      'old',
      transactionId: 'tx-src',
      status: AttachmentStatus.uploaded,
      createdBy: testUser.uid,
    );
    final env = await _open(
      tester,
      seed: (server) => seedAttachment(
        server,
        stored.copyWith(
          path: 'households/$testHouseholdId/attachments/old.jpg',
        ),
      ),
    );
    expect(find.text(_vi.recordPhotosCount(1)), findsOneWidget);
    expect(find.byKey(const ValueKey('record-photo-old')), findsOneWidget);
    await tapShown(tester, find.bySemanticsLabel(_vi.photoRemove(1)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('record-form-photo-row')), findsNothing);
    await tapShown(tester, find.byKey(recordSave));
    final doc = env.server.document(
      'households/$testHouseholdId/attachments/old',
    )!;
    expect(doc['deleted_at'], isNotNull);
  });

  testWidgets('a copy never carries the photos of the original', (
    tester,
  ) async {
    final server = bookServer([_source]);
    seedAttachment(
      server,
      attachment(
        'old',
        transactionId: 'tx-src',
        status: AttachmentStatus.uploaded,
      ),
    );
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/expense?copy=tx-src&keepDate=1',
      overrides: [
        pendingPhotoStoreProvider.overrideWithValue(MemoryPendingPhotoStore()),
      ],
    );
    expect(find.text(_vi.recordPhotos), findsOneWidget);
    expect(find.byKey(const ValueKey('record-form-photo-row')), findsNothing);
    await tapShown(tester, find.byKey(recordSave));
    expect([
      for (final doc in _photoDocs(server))
        if (doc['status'] == 'pending_upload') doc,
    ], isEmpty);
  });
}
