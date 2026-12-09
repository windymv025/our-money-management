import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:our_money/services/photo_picker.dart';

/// The system camera and gallery (`image_picker`): the Android camera
/// intent and photo picker, the browser file dialog on the web.
class SystemPhotoPicker implements PhotoPicker {
  /// Creates the picker.
  const new();

  @override
  Future<Uint8List?> takePhoto() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.camera);
      return await file?.readAsBytes();
    } on Object {
      return null;
    }
  }

  @override
  Future<List<Uint8List>> pickPhotos() async {
    try {
      final files = await ImagePicker().pickMultiImage();
      return [for (final file in files) await file.readAsBytes()];
    } on Object {
      return const [];
    }
  }
}
