import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:our_money/services/attachment_storage.dart';

/// Receipt photos in Cloud Storage (`firebase_storage`, AD-19). Paths are
/// the zone paths of the `attachments` documents.
class FirebaseAttachmentStorage implements AttachmentStorage {
  /// Creates the store on [storage] (the default instance, looked up on first
  /// use, when `null`).
  new({FirebaseStorage? storage}) : _given = storage;

  final FirebaseStorage? _given;

  FirebaseStorage get _storage => _given ?? FirebaseStorage.instance;

  @override
  Future<bool> put(String path, Uint8List bytes) async {
    try {
      await _storage
          .ref(path)
          .putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> copy(String from, String to) async {
    final bytes = await download(from);
    return bytes != null && await put(to, bytes);
  }

  @override
  Future<bool> delete(String path) async {
    try {
      await _storage.ref(path).delete();
      return true;
    } on FirebaseException catch (error) {
      return error.code == 'object-not-found';
    } on Object {
      return false;
    }
  }

  @override
  Future<Uint8List?> download(String path) async {
    try {
      return await _storage.ref(path).getData();
    } on Object {
      return null;
    }
  }
}
