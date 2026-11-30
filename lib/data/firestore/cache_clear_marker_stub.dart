import 'package:our_money/data/firestore/cache_clear_marker.dart';

/// The [CacheClearMarker] of this platform. Outside the web nothing is
/// remembered: [NoCacheClearMarker].
CacheClearMarker createCacheClearMarker() => const NoCacheClearMarker();

/// [CacheClearMarker] that keeps nothing: never set.
class NoCacheClearMarker implements CacheClearMarker {
  /// Creates the marker.
  const new();

  @override
  bool get isSet => false;

  @override
  void set() {}

  @override
  void unset() {}
}
