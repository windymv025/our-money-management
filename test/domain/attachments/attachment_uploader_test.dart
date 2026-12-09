import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/attachments/attachment_uploader.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/services/pending_photo_store.dart';

import '../../support/fake_attachment_storage.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

final Uint8List _bytes = Uint8List.fromList([1, 2, 3]);

/// A device of user `u1` (membership `m1`) on [server], with the upload
/// task running on it.
final class _Device {
  new(this.server, {Stream<bool> online = const Stream.empty()}) {
    const scope = LedgerScope(householdId: 'h1', uid: 'u1', membershipId: 'm1');
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(scope));
    writer = OptimisticLedgerWriter(
      backend.writer(scope, (id) => store.current.snapshot.account(id)),
      store,
    );
    uploader = AttachmentUploader(
      store: store,
      runner: BackgroundTaskRunner(
        store: store,
        lock: InProcessDeviceLock(),
        householdId: 'h1',
      ),
      writer: writer,
      storage: storage,
      photos: photos,
      uid: 'u1',
      online: online,
      delay: const Duration(milliseconds: 10),
    );
  }

  final MemoryLedgerServer server;
  final FakeAttachmentStorage storage = FakeAttachmentStorage();
  final MemoryPendingPhotoStore photos = MemoryPendingPhotoStore();
  late final LedgerStore store;
  late final OptimisticLedgerWriter writer;
  late final AttachmentUploader uploader;

  Attachment? photo(String id) => store.current.snapshot.attachment(id);

  /// Waits until [done] holds, polling the store and the uploader.
  Future<void> until(bool Function() done) async {
    final end = DateTime.now().add(const Duration(seconds: 5));
    while (!done()) {
      if (DateTime.now().isAfter(end)) fail('timed out');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<void> dispose() async {
    await uploader.dispose();
    await store.dispose();
  }
}

void main() {
  late MemoryLedgerServer server;
  late _Device device;

  setUp(() {
    server = MemoryLedgerServer();
  });

  tearDown(() async {
    await device.dispose();
  });

  List<String> transactionWrites() =>
      server.paths.where((path) => path.contains('/transactions/')).toList();

  test('uploads a waiting photo, marks only its document uploaded and '
      'forgets the bytes; no transaction is written', () async {
    seedAttachment(server, attachment('p1'), householdId: 'h1');
    device = _Device(server);
    await device.photos.save('p1', _bytes);
    device.uploader.retry();
    await device.until(
      () => device.photo('p1')?.status == AttachmentStatus.uploaded,
    );
    expect(device.storage.files['households/h1/attachments/p1.jpg'], _bytes);
    expect(device.photos.ids, isEmpty);
    expect(device.uploader.failed, isEmpty);
    expect(transactionWrites(), isEmpty);
    final doc = server.document('households/h1/attachments/p1');
    expect(doc!['status'], 'uploaded');
    expect(doc['write_op'], 'update');
  });

  test('uploads at start: the bytes were kept before the app opened', () async {
    seedAttachment(server, attachment('p1'), householdId: 'h1');
    device = _Device(server);
    await device.photos.save('p1', _bytes);
    await device.until(
      () => device.photo('p1')?.status == AttachmentStatus.uploaded,
    );
  });

  test('a failed upload stays waiting and shows as failed; retry uploads it '
      'once the store takes it', () async {
    seedAttachment(server, attachment('p1'), householdId: 'h1');
    device = _Device(server);
    device.storage.failing = true;
    await device.photos.save('p1', _bytes);
    device.uploader.retry();
    await device.until(() => device.uploader.failed.contains('p1'));
    expect(device.photo('p1')!.status, AttachmentStatus.pendingUpload);
    expect(device.photos.ids, {'p1'});
    expect(await device.uploader.watchFailed().first, {'p1'});
    expect(transactionWrites(), isEmpty);

    device.storage.failing = false;
    device.uploader.retry();
    await device.until(
      () => device.photo('p1')?.status == AttachmentStatus.uploaded,
    );
    expect(device.uploader.failed, isEmpty);
    expect(device.photos.ids, isEmpty);
  });

  test('leaves alone the photos of another user', () async {
    seedAttachment(
      server,
      attachment('other', createdBy: 'someone'),
      householdId: 'h1',
    );
    device = _Device(server);
    await device.photos.save('other', _bytes);
    device.uploader.retry();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(device.storage.puts, isEmpty);
    expect(device.uploader.failed, isEmpty);
    expect(device.photo('other')!.status, AttachmentStatus.pendingUpload);
  });

  test('a photo in the private zone goes to the path of that zone', () async {
    seedAttachment(
      server,
      attachment('p1', membershipId: 'm1'),
      householdId: 'h1',
    );
    device = _Device(server);
    await device.photos.save('p1', _bytes);
    device.uploader.retry();
    await device.until(
      () => device.photo('p1')?.status == AttachmentStatus.uploaded,
    );
    expect(
      device.storage.puts.single,
      'households/h1/private/m1/attachments/p1.jpg',
    );
  });

  test('a moved photo is copied to its new path, the old file deleted and '
      'the document marked uploaded', () async {
    const oldPath = 'households/h1/attachments/old.jpg';
    seedAttachment(
      server,
      attachment(
        'old',
        status: AttachmentStatus.uploaded,
        deletedAt: fixedMoment,
      ),
      householdId: 'h1',
    );
    seedAttachment(
      server,
      attachment(
        'new',
        status: AttachmentStatus.pendingMove,
        sourcePath: oldPath,
        membershipId: 'm1',
      ),
      householdId: 'h1',
    );
    device = _Device(server);
    device.storage.files[oldPath] = _bytes;
    device.uploader.retry();
    await device.until(
      () => device.photo('new')?.status == AttachmentStatus.uploaded,
    );
    const newPath = 'households/h1/private/m1/attachments/new.jpg';
    expect(device.storage.files[newPath], _bytes);
    expect(device.storage.files.containsKey(oldPath), isFalse);
    // The old file is deleted once, after the copy, never before it.
    expect(device.storage.copies, [(oldPath, newPath)]);
    expect(device.photo('new')!.sourcePath, isNull);
    expect(transactionWrites(), isEmpty);
  });

  test('a failed copy keeps the photo moving and shows it as failed', () async {
    const oldPath = 'households/h1/attachments/old.jpg';
    seedAttachment(
      server,
      attachment(
        'new',
        status: AttachmentStatus.pendingMove,
        sourcePath: oldPath,
        membershipId: 'm1',
      ),
      householdId: 'h1',
    );
    device = _Device(server);
    device.uploader.retry();
    await device.until(() => device.uploader.failed.contains('new'));
    expect(device.photo('new')!.status, AttachmentStatus.pendingMove);
  });

  test('a photo that moved before its upload finished uploads from the '
      'bytes kept under the ID of the document it moved from', () async {
    final waiting = attachment('old', deletedAt: fixedMoment);
    seedAttachment(server, waiting, householdId: 'h1');
    seedAttachment(
      server,
      attachment(
        'new',
        status: AttachmentStatus.pendingMove,
        sourcePath: waiting.path,
        membershipId: 'm1',
      ),
      householdId: 'h1',
    );
    device = _Device(server);
    await device.photos.save('old', _bytes);
    device.uploader.retry();
    await device.until(
      () => device.photo('new')?.status == AttachmentStatus.uploaded,
    );
    expect(
      device.storage.files['households/h1/private/m1/attachments/new.jpg'],
      _bytes,
    );
    expect(device.storage.copies, isEmpty);
    await device.until(() => device.photos.ids.isEmpty);
  });

  test('a removed photo: the bytes of a waiting one are forgotten, the '
      'file of an uploaded one is deleted', () async {
    seedAttachment(
      server,
      attachment('w', deletedAt: fixedMoment),
      householdId: 'h1',
    );
    seedAttachment(
      server,
      attachment(
        'u',
        status: AttachmentStatus.uploaded,
        deletedAt: fixedMoment,
      ),
      householdId: 'h1',
    );
    device = _Device(server);
    await device.photos.save('w', _bytes);
    device.storage.files['households/h1/attachments/u.jpg'] = _bytes;
    device.uploader.retry();
    await device.until(
      () =>
          device.photos.ids.isEmpty &&
          !device.storage.files.containsKey('households/h1/attachments/u.jpg'),
    );
    expect(device.storage.puts, isEmpty);
  });

  test('runs again when the device comes back online', () async {
    final online = StreamController<bool>();
    seedAttachment(server, attachment('p1'), householdId: 'h1');
    device = _Device(server, online: online.stream);
    device.storage.failing = true;
    await device.photos.save('p1', _bytes);
    device.uploader.retry();
    await device.until(() => device.uploader.failed.contains('p1'));

    device.storage.failing = false;
    online
      ..add(false)
      ..add(true);
    await device.until(
      () => device.photo('p1')?.status == AttachmentStatus.uploaded,
    );
    await online.close();
  });

  test('a disposed uploader does nothing', () async {
    seedAttachment(server, attachment('p1'), householdId: 'h1');
    device = _Device(server);
    await device.photos.save('p1', _bytes);
    await device.uploader.dispose();
    device.uploader.retry();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(device.storage.puts, isEmpty);
  });

  test('a photo with no bytes on this device shows as failed', () async {
    seedAttachment(server, attachment('nobytes'), householdId: 'h1');
    device = _Device(server);
    device.uploader.retry();
    await device.until(() => device.uploader.failed.contains('nobytes'));
    expect(device.storage.puts, isEmpty);
  });

  test('a photo that throws does not stop the others', () async {
    seedAttachment(server, attachment('a'), householdId: 'h1');
    seedAttachment(server, attachment('b'), householdId: 'h1');
    device = _Device(server);
    await device.photos.save('a', _bytes);
    await device.photos.save('b', _bytes);
    device.storage.throwOn = 'households/h1/attachments/a.jpg';
    device.uploader.retry();
    await device.until(
      () => device.photo('b')?.status == AttachmentStatus.uploaded,
    );
    expect(device.uploader.failed, {'a'});
  });

  test('a photo removed while its upload waits stays removed and its file '
      'goes', () async {
    seedAttachment(server, attachment('p1'), householdId: 'h1');
    device = _Device(server);
    await device.photos.save('p1', _bytes);
    final gate = Completer<void>();
    device.storage.beforePut = () => gate.future;
    device.uploader.retry();
    await device.until(() => device.storage.putting);
    // The user removes the photo now.
    final stored = device.photo('p1')!;
    await device.writer.write([
      LedgerOperation(AttachmentChange.delete(stored)),
    ]);
    gate.complete();
    await device.until(
      () => device.storage.deletes.contains('households/h1/attachments/p1.jpg'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final doc = server.document('households/h1/attachments/p1')!;
    expect(doc['deleted_at'], isNotNull);
    expect(doc['status'], 'pending_upload');
    expect(device.photos.ids, isEmpty);
  });
}
