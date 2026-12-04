/// `createFileSharer()` makes the `FileSharer` of this platform: a
/// download of each file on the web, the system share sheet elsewhere.
library;

export 'file_sharer_stub.dart'
    if (dart.library.js_interop) 'file_sharer_web.dart';
