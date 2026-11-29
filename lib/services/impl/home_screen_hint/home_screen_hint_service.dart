/// `createHomeScreenHintService()` makes the `HomeScreenHintService` of this
/// platform: the browser's on web, `NoHomeScreenHintService` elsewhere.
library;

export 'home_screen_hint_service_stub.dart'
    if (dart.library.js_interop) 'home_screen_hint_service_web.dart';
