import 'dart:js_interop';

import 'package:our_money/services/home_screen_hint_service.dart';
import 'package:our_money/services/impl/home_screen_hint/browser_home_screen_hint_service.dart';

@JS('navigator')
external _Navigator get _navigator;

@JS('matchMedia')
external _MediaQueryList _matchMedia(String query);

@JS('localStorage')
external _Storage get _localStorage;

extension type _Navigator._(JSObject _) implements JSObject {
  external String get userAgent;

  /// Safari on iOS only: `true` when opened from the Home Screen.
  external JSAny? get standalone;
}

extension type _MediaQueryList._(JSObject _) implements JSObject {
  external bool get matches;
}

extension type _Storage._(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

/// The browser's [HomeScreenHintService]: reads `navigator.userAgent`,
/// `navigator.standalone` and the `display-mode` media query once, and
/// remembers S5 in `localStorage`.
HomeScreenHintService createHomeScreenHintService() =>
    BrowserHomeScreenHintService(
      userAgent: _userAgent(),
      standalone: _openedFromHomeScreen(),
      readStored: (key) => _localStorage.getItem(key),
      writeStored: (key, value) => _localStorage.setItem(key, value),
    );

String _userAgent() {
  try {
    return _navigator.userAgent;
  } on Object {
    return '';
  }
}

bool _openedFromHomeScreen() {
  try {
    final standalone = _navigator.standalone;
    if (standalone != null &&
        standalone.isA<JSBoolean>() &&
        (standalone as JSBoolean).toDart) {
      return true;
    }
  } on Object {
    // Not Safari: no `navigator.standalone`.
  }
  try {
    return _matchMedia('(display-mode: standalone)').matches;
  } on Object {
    return false;
  }
}
