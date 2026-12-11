import 'dart:typed_data';

/// Saves a receipt photo to the user's device (Story 11.4): the system save
/// dialog on Android, a download on the web.
abstract interface class PhotoSaver {
  /// Saves [bytes] as the file [fileName]; returns whether it was saved.
  /// A cancelled dialog is `false`. Never throws.
  Future<bool> save(String fileName, Uint8List bytes);
}
