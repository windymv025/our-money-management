import 'dart:async';

import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/services/file_sharer.dart';

/// A [FileSharer] that keeps the files instead of sharing them.
class FakeFileSharer implements FileSharer {
  /// Whether sharing "works".
  bool succeeds = true;

  /// Whether [share] throws instead.
  bool throws = false;

  /// When set, [share] waits for it before answering.
  Completer<void>? gate;

  /// The files of each call, in order.
  final List<List<ExportFile>> shares = [];

  /// The files of the last call.
  List<ExportFile> get lastFiles => shares.last;

  @override
  Future<bool> share(List<ExportFile> files) async {
    shares.add(files);
    await gate?.future;
    if (throws) throw StateError('share failed');
    return succeeds;
  }
}
