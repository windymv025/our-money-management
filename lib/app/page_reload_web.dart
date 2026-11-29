import 'dart:js_interop';

/// The browser's `window.location`.
@JS('location')
external _Location get _location;

extension type _Location._(JSObject _) implements JSObject {
  external void reload();
}

/// Reloads the web page (`window.location.reload()`).
void reloadPage() => _location.reload();
