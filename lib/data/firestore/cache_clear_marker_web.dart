import 'dart:js_interop';

import 'package:our_money/data/firestore/cache_clear_marker.dart';

/// The `localStorage` key of the mark. It holds no user data, only `1`.
const String pendingCacheClearKey = 'ourmoney.pending_cache_clear';

/// The [CacheClearMarker] of this platform: [LocalStorageCacheClearMarker].
CacheClearMarker createCacheClearMarker() =>
    const LocalStorageCacheClearMarker();

/// The browser's `window.localStorage`.
@JS('localStorage')
external _Storage get _localStorage;

extension type _Storage._(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

/// [CacheClearMarker] in `localStorage[`[pendingCacheClearKey]`]`, shared by
/// every tab of the app. When `localStorage` cannot be used (blocked by the
/// browser), nothing is remembered.
class LocalStorageCacheClearMarker implements CacheClearMarker {
  /// Creates the marker.
  const new();

  @override
  bool get isSet {
    try {
      return _localStorage.getItem(pendingCacheClearKey) != null;
    } on Object {
      return false;
    }
  }

  @override
  void set() {
    try {
      _localStorage.setItem(pendingCacheClearKey, '1');
    } on Object {
      // Not remembered: the cache stays until the next sign-out.
    }
  }

  @override
  void unset() {
    try {
      _localStorage.removeItem(pendingCacheClearKey);
    } on Object {
      // Kept: the next start clears again, which does no harm.
    }
  }
}
