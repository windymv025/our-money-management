import 'package:our_money/domain/import_export/export_table.dart';

/// Hands the files of an export to the user (Story 5.1): on Android the
/// system share sheet, on the web a download of each file.
abstract interface class FileSharer {
  /// Shares or downloads [files]; returns whether that worked. Every
  /// answer of a share sheet that opened (shared or dismissed) is `true`.
  /// Never throws.
  Future<bool> share(List<ExportFile> files);
}
