import 'dart:convert';

import 'package:our_money/domain/admin/usage_marker.dart';
import 'package:our_money/domain/admin/usage_marker_ports.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The key of the usage marker state of this device: one JSON map, user ID to
/// state.
const String usageMarkerStateKey = 'ourmoney.usage_markers';

/// [UsageMarkerStore] in `shared_preferences`: days and one count only, never
/// ledger data. Never throws.
final class SharedPreferencesUsageMarkerStore implements UsageMarkerStore {
  /// Creates the store; [preferences] defaults to a `SharedPreferencesAsync`,
  /// created at the first use.
  new({SharedPreferencesAsync Function()? preferences})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _store => _preferences ??= _create();

  Future<Map<String, Object?>> _readAll() async {
    try {
      final text = await _store.getString(usageMarkerStateKey);
      if (text == null) return {};
      final json = jsonDecode(text);
      return json is Map<String, Object?> ? json : {};
    } on Object {
      return {};
    }
  }

  @override
  Future<UsageMarkerState> read(String uid) async {
    final json = (await _readAll())[uid];
    if (json is! Map<String, Object?>) return UsageMarkerState.empty;
    String? day(Object? value) =>
        value is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)
        ? value
        : null;
    final count = json['writes_on_day'];
    return UsageMarkerState(
      lastActiveDay: day(json['last_active_day']),
      lastRecordedDay: day(json['last_recorded_day']),
      writesDay: day(json['writes_day']),
      writesOnDay: count is int && count >= 0 ? count : 0,
    );
  }

  @override
  Future<void> write(String uid, UsageMarkerState state) async {
    try {
      final all = await _readAll();
      all[uid] = {
        'last_active_day': state.lastActiveDay,
        'last_recorded_day': state.lastRecordedDay,
        'writes_day': state.writesDay,
        'writes_on_day': state.writesOnDay,
      };
      await _store.setString(usageMarkerStateKey, jsonEncode(all));
    } on Object {
      // A marker is not worth an error.
    }
  }
}
