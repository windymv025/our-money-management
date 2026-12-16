import 'package:file_picker/file_picker.dart';
import 'package:our_money/services/import_file_picker.dart';

/// The system file picker (`file_picker`): the Android document picker, the
/// browser's file dialog on the web.
class SystemImportFilePicker implements ImportFilePicker {
  /// Creates the picker.
  const new();

  @override
  Future<PickedFile?> pickSpreadsheet() => _pick(const ['xlsx']);

  // `.mmbak` has no system file type: any file can be picked and the import
  // checks its content.
  @override
  Future<PickedFile?> pickBackup() => _pick(null);

  Future<PickedFile?> _pick(List<String>? extensions) async {
    try {
      final file = await FilePicker.pickFile(
        type: extensions == null ? FileType.any : FileType.custom,
        allowedExtensions: extensions,
      );
      if (file == null) return null;
      return PickedFile(name: file.name, bytes: await file.readAsBytes());
    } on Object {
      return null;
    }
  }
}
