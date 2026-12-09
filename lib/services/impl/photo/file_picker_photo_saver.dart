import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:our_money/services/photo_saver.dart';

/// Saves a photo with the system save dialog (`file_picker`): a download on
/// the web.
class FilePickerPhotoSaver implements PhotoSaver {
  /// Creates the saver.
  const new();

  @override
  Future<bool> save(String fileName, Uint8List bytes) async {
    try {
      final saved = await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: 'image/jpeg',
      );
      // On the web a download starts without telling where; elsewhere a
      // cancelled dialog gives no location.
      return saved != null || kIsWeb;
    } on Object {
      return false;
    }
  }
}
