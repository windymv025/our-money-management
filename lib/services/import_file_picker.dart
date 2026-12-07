import 'dart:typed_data';

import 'package:meta/meta.dart';

/// A file the user picked to import.
@immutable
final class PickedFile {
  /// Creates a picked file.
  const new({required this.name, required this.bytes});

  /// The file name.
  final String name;

  /// The content, read on the device.
  final Uint8List bytes;

  // The content holds the household's data: kept out of logs.
  @override
  String toString() => 'PickedFile($name, ${bytes.length} bytes)';
}

/// Lets the user pick a spreadsheet to import (Story 9.1). The file is read
/// on the device; nothing is uploaded (AD-15).
abstract interface class ImportFilePicker {
  /// Opens the system file picker for `.xlsx` files; returns the file, or
  /// `null` when the user cancels or the file cannot be read. Never throws.
  Future<PickedFile?> pickSpreadsheet();
}
