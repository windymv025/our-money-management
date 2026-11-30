/// Remembers, across page loads, that clearing the Firestore cache failed
/// and must be tried again at the next start (AD-15, Story 2.8).
///
/// On web the cache is shared by every tab of the app, and
/// `clearPersistence` fails while another tab holds it. Elsewhere clearing
/// does not fail that way, so there is nothing to remember.
library;

export 'cache_clear_marker_stub.dart'
    if (dart.library.js_interop) 'cache_clear_marker_web.dart';

/// A mark kept on this device that the cache still has to be cleared.
abstract interface class CacheClearMarker {
  /// Whether the mark is there.
  bool get isSet;

  /// Leaves the mark. Never throws.
  void set();

  /// Removes the mark. Never throws.
  void unset();
}
