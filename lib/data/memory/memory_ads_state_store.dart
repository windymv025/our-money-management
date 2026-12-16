import 'package:our_money/domain/ads/ads_state_store.dart';

/// [AdsStateStore] in memory: the default of the app before `bootstrap`
/// overrides it, and for tests.
final class MemoryAdsStateStore implements AdsStateStore {
  /// Creates an empty store.
  new();

  /// The stored state by user ID.
  final Map<String, AdsState> states = {};

  @override
  Future<AdsState> read(String uid) async => states[uid] ?? AdsState.empty;

  @override
  Future<void> write(String uid, AdsState state) async {
    states[uid] = state;
  }

  @override
  Future<void> clear() async {
    states.clear();
  }
}
