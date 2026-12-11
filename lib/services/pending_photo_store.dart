import 'dart:typed_data';

/// Keeps the compressed bytes of a receipt photo on the device from the
/// moment it is attached until its upload is done (Story 11.4). A file in the
/// app folder (never the gallery); on the web, memory.
abstract interface class PendingPhotoStore {
  /// Keeps [bytes] for attachment [id]; returns whether it worked.
  Future<bool> save(String id, Uint8List bytes);

  /// The bytes kept for attachment [id], or `null` when there are none.
  Future<Uint8List?> read(String id);

  /// Forgets the bytes of attachment [id].
  Future<void> delete(String id);
}

/// A [PendingPhotoStore] in memory: the store of the web, and of tests.
class MemoryPendingPhotoStore implements PendingPhotoStore {
  /// Creates an empty store.
  new();

  final Map<String, Uint8List> _bytes = {};

  /// The IDs that have bytes kept.
  Set<String> get ids => _bytes.keys.toSet();

  @override
  Future<bool> save(String id, Uint8List bytes) async {
    _bytes[id] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> read(String id) async => _bytes[id];

  @override
  Future<void> delete(String id) async {
    _bytes.remove(id);
  }
}
