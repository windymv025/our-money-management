import 'dart:typed_data';

/// Lets the user take a receipt photo or pick several from the gallery
/// (Story 11.4). The files are read on the device; nothing is uploaded here
/// (AD-15).
abstract interface class PhotoPicker {
  /// Opens the camera for one photo; returns its bytes, or `null` when the
  /// user cancels or the camera is not available. Never throws.
  Future<Uint8List?> takePhoto();

  /// Opens the gallery to pick any number of photos; returns their bytes
  /// (empty when the user cancels). Never throws.
  Future<List<Uint8List>> pickPhotos();
}
