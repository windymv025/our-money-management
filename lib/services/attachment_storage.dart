import 'dart:typed_data';

/// The file store of receipt photos (Story 11.4, AD-19): Cloud Storage in
/// the app. Every method answers `false` or `null` on any failure (no
/// network, refused by the Storage Rules, missing file); it never throws,
/// and it never logs a path (AD-15).
abstract interface class AttachmentStorage {
  /// Uploads [bytes] (a JPEG) to [path], replacing what is there.
  Future<bool> put(String path, Uint8List bytes);

  /// Copies the file at [from] to [to].
  Future<bool> copy(String from, String to);

  /// Deletes the file at [path]; a file that is not there counts as deleted.
  Future<bool> delete(String path);

  /// The file at [path], or `null` when it cannot be read.
  Future<Uint8List?> download(String path);
}

/// An [AttachmentStorage] that holds nothing and takes nothing: the default
/// until `bootstrap` overrides it with Cloud Storage, and the one of tests
/// that do not exercise photos.
class NoAttachmentStorage implements AttachmentStorage {
  /// Creates the store.
  const new();

  @override
  Future<bool> put(String path, Uint8List bytes) async => false;

  @override
  Future<bool> copy(String from, String to) async => false;

  @override
  Future<bool> delete(String path) async => false;

  @override
  Future<Uint8List?> download(String path) async => null;
}
