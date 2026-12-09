import 'dart:io';
import 'dart:typed_data';

import 'package:our_money/services/pending_photo_store.dart';
import 'package:path_provider/path_provider.dart';

/// Outside the web: files in the app folder.
PendingPhotoStore createPendingPhotoStore() => const FilePendingPhotoStore();

/// Keeps each photo as a file `pending_photos/{id}.jpg` in the support
/// folder of the app (private to the app, not the gallery).
class FilePendingPhotoStore implements PendingPhotoStore {
  /// Creates the store.
  const new();

  Future<File> _file(String id) async {
    final base = await getApplicationSupportDirectory();
    final folder = Directory('${base.path}/pending_photos');
    if (!folder.existsSync()) await folder.create(recursive: true);
    return File('${folder.path}/$id.jpg');
  }

  @override
  Future<bool> save(String id, Uint8List bytes) async {
    try {
      await (await _file(id)).writeAsBytes(bytes, flush: true);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<Uint8List?> read(String id) async {
    try {
      final file = await _file(id);
      return file.existsSync() ? await file.readAsBytes() : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      final file = await _file(id);
      if (file.existsSync()) await file.delete();
    } on Object {
      // Nothing to do: the file goes with the app data at the latest.
    }
  }
}
