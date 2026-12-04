import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/services/file_sharer.dart';
import 'package:share_plus/share_plus.dart';

/// Outside the web: the system share sheet ([SystemFileSharer]).
FileSharer createFileSharer() => const SystemFileSharer();

/// Opens the system share sheet with the files. The plugin keeps them in
/// its temporary folder only for the share.
class SystemFileSharer implements FileSharer {
  /// Creates the sharer.
  const new();

  @override
  Future<bool> share(List<ExportFile> files) async {
    if (files.isEmpty) return false;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            for (final file in files)
              XFile.fromData(
                file.bytes,
                mimeType: file.mimeType,
                name: file.name,
              ),
          ],
          fileNameOverrides: [for (final file in files) file.name],
        ),
      );
      // Shared, dismissed or `unavailable`: the sheet opened.
      return true;
    } on Object {
      return false;
    }
  }
}
