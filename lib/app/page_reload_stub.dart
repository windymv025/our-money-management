/// Reloads the web page. Outside the web there is no page: does nothing.
void reloadPage() {}

/// Reloads the web page into the newest build. Outside the web there is no
/// page: does nothing.
void updateWebApp() {}

/// Calls [onReady] once a newer web build is ready. Outside the web there is
/// none: never calls it.
void onWebUpdateReady(void Function() onReady) {}
