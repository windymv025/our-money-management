import 'dart:convert';

import 'package:our_money/domain/ads/ads_state_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The key of the ads state of this device: one JSON map, user ID to state.
const String adsStateKey = 'ourmoney.ads_state';

/// [AdsStateStore] in `shared_preferences`: counters and times only, never
/// ledger data. Never throws.
final class SharedPreferencesAdsStateStore implements AdsStateStore {
  /// Creates the store; [preferences] defaults to a `SharedPreferencesAsync`,
  /// created at the first use.
  new({SharedPreferencesAsync Function()? preferences})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _store => _preferences ??= _create();

  Future<Map<String, Object?>> _readAll() async {
    try {
      final text = await _store.getString(adsStateKey);
      if (text == null) return {};
      final json = jsonDecode(text);
      return json is Map<String, Object?> ? json : {};
    } on Object {
      return {};
    }
  }

  @override
  Future<AdsState> read(String uid) async {
    final json = (await _readAll())[uid];
    if (json is! Map<String, Object?>) return AdsState.empty;
    DateTime? time(Object? value) =>
        value is String ? DateTime.tryParse(value) : null;
    final count = json['save_count'];
    final today = json['interstitials_today'];
    final day = json['interstitial_day'];
    return AdsState(
      saveCount: count is int && count >= 0 ? count : 0,
      lastInterstitialAt: time(json['last_interstitial_at']),
      interstitialDay: day is String ? day : null,
      interstitialsToday: today is int && today >= 0 ? today : 0,
      nativeDismissedAt: time(json['native_dismissed_at']),
    );
  }

  @override
  Future<void> write(String uid, AdsState state) async {
    try {
      final all = await _readAll();
      all[uid] = {
        'save_count': state.saveCount,
        'last_interstitial_at': state.lastInterstitialAt
            ?.toUtc()
            .toIso8601String(),
        'interstitial_day': state.interstitialDay,
        'interstitials_today': state.interstitialsToday,
        'native_dismissed_at': state.nativeDismissedAt
            ?.toUtc()
            .toIso8601String(),
      };
      await _store.setString(adsStateKey, jsonEncode(all));
    } on Object {
      // Not kept: an ad may show a little earlier or later.
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _store.remove(adsStateKey);
    } on Object {
      // Nothing was kept, or it cannot be removed.
    }
  }
}
