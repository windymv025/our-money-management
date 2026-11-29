/// Reloads the web page; does nothing on other platforms.
///
/// Sign-out reloads the page on web because a terminated Firestore web
/// instance cannot be used again (AD-15).
library;

export 'page_reload_stub.dart'
    if (dart.library.js_interop) 'page_reload_web.dart';
