import 'dart:async';
import 'dart:js_interop';

import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/services/file_sharer.dart';

/// On the web: a download of each file ([DownloadFileSharer]).
FileSharer createFileSharer() => const DownloadFileSharer();

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external factory(JSArray<JSAny> parts, _BlobOptions options);
}

extension type _BlobOptions._(JSObject _) implements JSObject {
  external factory({String type});
}

@JS('URL')
extension type _Url._(JSObject _) implements JSObject {
  external static String createObjectURL(_Blob blob);
  external static void revokeObjectURL(String url);
}

@JS('document')
external _Document get _document;

extension type _Document._(JSObject _) implements JSObject {
  external _Element get body;
  external _Anchor createElement(String tagName);
}

extension type _Element._(JSObject _) implements JSObject {
  external void append(_Anchor node);
}

extension type _Anchor._(JSObject _) implements JSObject {
  external String get href;
  external set href(String value);
  external String get download;
  external set download(String value);
  external void click();
  external void remove();
}

/// How long a download link stays valid after its click.
const Duration _revokeAfter = Duration(minutes: 1);

/// Between two downloads, so the browser takes each one.
const Duration _downloadGap = Duration(milliseconds: 200);

/// Downloads each file to the device: a `Blob`, an object URL and a link
/// with `download` clicked, then the URL revoked. Web Share would open the
/// system share dialog instead, which cannot save on a desktop.
class DownloadFileSharer implements FileSharer {
  /// Creates the sharer.
  const new();

  @override
  Future<bool> share(List<ExportFile> files) async {
    if (files.isEmpty) return false;
    try {
      for (final (index, file) in files.indexed) {
        if (index > 0) await Future<void>.delayed(_downloadGap);
        final blob = _Blob(
          [file.bytes.toJS].toJS,
          _BlobOptions(type: file.mimeType),
        );
        final url = _Url.createObjectURL(blob);
        final link = _document.createElement('a')
          ..href = url
          ..download = file.name;
        _document.body.append(link);
        link
          ..click()
          ..remove();
        unawaited(
          Future<void>.delayed(_revokeAfter, () => _Url.revokeObjectURL(url)),
        );
      }
      return true;
    } on Object {
      return false;
    }
  }
}
