import 'dart:typed_data';

import 'package:our_money/services/import_file_picker.dart';

/// An [ImportFilePicker] that hands out the file a test sets.
class FakeImportFilePicker implements ImportFilePicker {
  /// Starts with [file] to pick, or a cancel when `null`.
  new([this.file]);

  /// What the next [pickSpreadsheet] returns.
  PickedFile? file;

  /// How often the picker was opened.
  int opened = 0;

  /// Picks the file [bytes] named [name] from now on.
  void pick(Uint8List bytes, {String name = 'import.xlsx'}) =>
      file = PickedFile(name: name, bytes: bytes);

  @override
  Future<PickedFile?> pickSpreadsheet() async {
    opened++;
    return file;
  }

  @override
  Future<PickedFile?> pickBackup() async {
    opened++;
    return file;
  }
}
