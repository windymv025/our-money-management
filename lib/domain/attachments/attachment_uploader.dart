import 'dart:async';

import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/services/attachment_storage.dart';
import 'package:our_money/services/pending_photo_store.dart';

/// The name of the background task, in its device lock
/// (`ourmoney.{hid}.upload_attachments`).
const String uploadAttachmentsTaskName = 'upload_attachments';

/// The channels the upload task waits for before it runs: the photos of both
/// zones, so it never acts on a partial list.
const Set<LedgerChannel> uploadAttachmentsChannels = {
  LedgerChannel.sharedAttachments,
  LedgerChannel.privateAttachments,
};

/// The background task that uploads the receipt photos of this device (Story
/// 11.4, AD-21): for every live photo the signed-in user attached that is
/// `pending_upload`, it puts the bytes kept on the device (`PendingPhotoStore`)
/// in Storage at the photo's path; for every `pending_move` photo (AD-22) it
/// copies the file from `sourcePath` to `path` and deletes the old file. It
/// then writes the photo document as `uploaded`, and nothing else: it never
/// writes a transaction. A photo removed while its upload waits has its bytes
/// forgotten; a removed photo that was uploaded has its file deleted.
///
/// A run starts a short delay after a change of the ledger (changes in quick
/// succession make one run), when the device comes back online, and on
/// [retry], through the [BackgroundTaskRunner], so it waits for the server
/// snapshots of [uploadAttachmentsChannels] and never runs twice at once on
/// the device. A photo that could not be uploaded stays `pending_upload` and
/// shows in [failed] (only on this device, nothing is written to Firestore);
/// the next run tries it again, and so does a restart of the app.
final class AttachmentUploader {
  /// Creates the uploader of user [_uid] and starts listening to [_store]
  /// and to [online] (the connectivity of the device).
  new({
    required this._store,
    required this._runner,
    required this._writer,
    required this._storage,
    required this._photos,
    required this._uid,
    Stream<bool> online = const Stream.empty(),
    this._delay = const Duration(milliseconds: 500),
  }) {
    _subscription = _store.watch().listen(
      (_) => _schedule(),
      onError: (Object _, StackTrace _) {},
    );
    var wasOnline = true;
    _onlineSubscription = online.listen((isOnline) {
      if (isOnline && !wasOnline) _schedule();
      wasOnline = isOnline;
    }, onError: (Object _, StackTrace _) {});
  }

  final LedgerStore _store;
  final BackgroundTaskRunner _runner;
  final LedgerWriter _writer;
  final AttachmentStorage _storage;
  final PendingPhotoStore _photos;
  final String _uid;
  final Duration _delay;

  late final StreamSubscription<LedgerState> _subscription;
  late final StreamSubscription<bool> _onlineSubscription;
  final StreamController<Set<String>> _failedChanges =
      StreamController<Set<String>>.broadcast();
  final Set<String> _failed = {};
  final Set<String> _cleaned = {};
  Timer? _timer;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;

  /// The IDs of the photos the last run could not upload or copy.
  Set<String> get failed => Set.unmodifiable(_failed);

  /// [failed] first, then every change, until [dispose].
  Stream<Set<String>> watchFailed() async* {
    yield failed;
    yield* _failedChanges.stream;
  }

  /// Tries the photos again now, the failed ones too (the "Thử lại" of a
  /// photo).
  void retry() {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(Duration.zero, _start);
  }

  void _schedule() {
    if (_disposed) return;
    if (_running) {
      _again = true;
      return;
    }
    _timer?.cancel();
    _timer = Timer(_delay, _start);
  }

  void _start() {
    _timer = null;
    if (_disposed) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    unawaited(
      _runner
          .run(
            uploadAttachmentsTaskName,
            needs: uploadAttachmentsChannels,
            task: _run,
          )
          .then((outcome) {
            _running = false;
            if (_disposed) return;
            if (_again || outcome == BackgroundTaskOutcome.skipped) {
              _again = false;
              _schedule();
            }
          }),
    );
  }

  Future<void> _run() async {
    if (_disposed) return;
    try {
      await _upload();
    } on Object {
      // Nothing reaches the user; the next run tries again.
    }
  }

  Future<void> _upload() async {
    final attachments = _store.current.snapshot.attachments.toList();
    final movingFrom = {
      for (final photo in attachments)
        if (!photo.isDeleted && photo.status == AttachmentStatus.pendingMove)
          photo.sourcePath,
    };
    for (final photo in attachments) {
      if (_disposed) return;
      if (photo.createdBy != _uid) continue;
      if (photo.isDeleted) {
        try {
          await _clean(photo, movingFrom);
        } on Object {
          _markFailed(photo.id, isFailed: true);
        }
        continue;
      }
      try {
        switch (photo.status) {
          case AttachmentStatus.uploaded:
            continue;
          case AttachmentStatus.pendingUpload:
            await _put(photo);
          case AttachmentStatus.pendingMove:
            await _move(photo, attachments);
        }
      } on Object {
        // One photo never stops the others; it shows as failed.
        _markFailed(photo.id, isFailed: true);
      }
    }
  }

  /// A removed photo: its bytes go, and so does its file once uploaded,
  /// unless a move still has to copy it.
  Future<void> _clean(Attachment photo, Set<String?> movingFrom) async {
    if (movingFrom.contains(photo.path)) {
      // A move copies this file: a photo that moved before its upload
      // finished is uploaded now, for the copy to find it.
      if (photo.status == AttachmentStatus.pendingUpload) {
        final bytes = await _photos.read(photo.id);
        if (bytes != null) await _storage.put(photo.path, bytes);
      }
      return;
    }
    if (photo.status != AttachmentStatus.uploaded) {
      await _photos.delete(photo.id);
      _markFailed(photo.id, isFailed: false);
      return;
    }
    if (!_cleaned.add(photo.id)) return;
    if (!await _storage.delete(photo.path)) _cleaned.remove(photo.id);
  }

  Future<void> _put(Attachment photo) async {
    final bytes = await _photos.read(photo.id);
    // The bytes are on the device that attached the photo only; without
    // them (a reload on the web) the photo cannot be uploaded from here.
    if (bytes == null) {
      _markFailed(photo.id, isFailed: true);
      return;
    }
    if (!await _storage.put(photo.path, bytes)) {
      _markFailed(photo.id, isFailed: true);
      return;
    }
    await _markUploaded(photo);
  }

  /// Copies the file of a moved photo from `sourcePath` to `path`. A photo
  /// that moved before its upload finished has no file at the source yet:
  /// its bytes are on the device under the ID of the document it moved from.
  Future<void> _move(Attachment photo, List<Attachment> all) async {
    final source = photo.sourcePath;
    if (source == null) return;
    final from = all.where((other) => other.path == source).firstOrNull;
    final local =
        await _photos.read(photo.id) ??
        (from == null ? null : await _photos.read(from.id));
    final ok = local != null
        ? await _storage.put(photo.path, local)
        : await _storage.copy(source, photo.path);
    if (!ok) {
      _markFailed(photo.id, isFailed: true);
      return;
    }
    if (await _markUploaded(photo)) {
      await _storage.delete(source);
      if (from != null) await _photos.delete(from.id);
    }
  }

  /// Writes the photo document as uploaded; `true` when it was written.
  ///
  /// The photo is read again from the store first: one removed while the
  /// upload was waiting stays removed, and its file goes.
  Future<bool> _markUploaded(Attachment stale) async {
    final photo = _store.current.snapshot.attachment(stale.id);
    if (photo == null || photo.isDeleted) {
      // A live move still copies this file and may need these bytes.
      final copied = _store.current.snapshot.attachments.any(
        (other) =>
            !other.isDeleted &&
            other.status == AttachmentStatus.pendingMove &&
            other.sourcePath == stale.path,
      );
      if (!copied) {
        await _storage.delete(stale.path);
        await _photos.delete(stale.id);
      }
      _markFailed(stale.id, isFailed: false);
      return false;
    }
    final result = await _writer.write([
      LedgerOperation(
        AttachmentChange.update(
          before: photo,
          after: photo.copyWith(
            status: AttachmentStatus.uploaded,
            clearSourcePath: true,
          ),
        ),
      ),
    ]);
    if (result is Ok) {
      await _photos.delete(photo.id);
      _markFailed(photo.id, isFailed: false);
      return true;
    }
    // The file is in Storage; the next run writes the document again.
    _markFailed(photo.id, isFailed: true);
    return false;
  }

  void _markFailed(String id, {required bool isFailed}) {
    final changed = isFailed ? _failed.add(id) : _failed.remove(id);
    if (changed && !_failedChanges.isClosed) _failedChanges.add(failed);
  }

  /// Stops listening and timers. Never throws.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    try {
      await _subscription.cancel();
      await _onlineSubscription.cancel();
      await _failedChanges.close();
    } on Object {
      // Never throws by contract.
    }
  }
}
