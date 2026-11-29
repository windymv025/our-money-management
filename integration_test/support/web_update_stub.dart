/// Replaces `window.ourMoneyUpdate` (`web/sw_client.js`) with a stub that
/// only counts its calls, so the e2e test can run the real S7 launcher on
/// web without reloading the page. Outside the web it does nothing.
library;

export 'web_update_stub_stub.dart'
    if (dart.library.js_interop) 'web_update_stub_web.dart';
