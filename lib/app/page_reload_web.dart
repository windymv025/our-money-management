import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// The browser's `window.location`.
@JS('location')
external _Location get _location;

extension type _Location._(JSObject _) implements JSObject {
  external void reload();
}

/// Reloads the web page (`window.location.reload()`).
void reloadPage() => _location.reload();

/// Reloads the web page into the newest build: calls
/// `window.ourMoneyUpdate()` of `web/sw_client.js`, which asks the next
/// page load to wait for the new build's service worker and switch to it.
/// Without that function (an older `index.html`), reloads the page.
void updateWebApp() {
  final update = globalContext['ourMoneyUpdate'];
  if (update != null && update.isA<JSFunction>()) {
    (update as JSFunction).callAsFunction();
    return;
  }
  reloadPage();
}
