import 'dart:async';

import 'package:our_money/domain/announcements/announcement_ports.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The key of the dismissed announcement IDs.
const String dismissedAnnouncementsKey = 'ourmoney.dismissed_announcements';

/// The key of the "Thông báo từ OurMoney" setting of this Android device.
const String announcementPushKey = 'ourmoney.announcement_push_enabled';

/// [DismissedAnnouncementStore] in `shared_preferences`: a string list of at
/// most 20 IDs, never a text. Never throws.
final class SharedPreferencesDismissedAnnouncementStore
    implements DismissedAnnouncementStore {
  /// Creates the store; [preferences] defaults to a `SharedPreferencesAsync`,
  /// created at the first use.
  new({SharedPreferencesAsync Function()? preferences})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _store => _preferences ??= _create();

  @override
  Future<List<String>> read() async {
    try {
      return [...?await _store.getStringList(dismissedAnnouncementsKey)];
    } on Object {
      return [];
    }
  }

  @override
  Future<void> write(List<String> ids) async {
    try {
      await _store.setStringList(dismissedAnnouncementsKey, ids);
    } on Object {
      // Not kept: the banner may show again next time.
    }
  }
}

/// [AnnouncementPreferenceStore] in `shared_preferences`: a bool, on when
/// missing. Never throws.
final class SharedPreferencesAnnouncementPreferenceStore
    implements AnnouncementPreferenceStore {
  /// Creates the store; [preferences] defaults to a `SharedPreferencesAsync`,
  /// created at the first use.
  new({SharedPreferencesAsync Function()? preferences})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  SharedPreferencesAsync? _preferences;
  final StreamController<bool> _changes = StreamController.broadcast(
    sync: true,
  );

  SharedPreferencesAsync get _store => _preferences ??= _create();

  Future<bool> _read() async {
    try {
      return await _store.getBool(announcementPushKey) ?? true;
    } on Object {
      return true;
    }
  }

  @override
  Stream<bool> watch() async* {
    yield await _read();
    yield* _changes.stream;
  }

  @override
  Future<void> save({required bool enabled}) async {
    try {
      await _store.setBool(announcementPushKey, enabled);
    } on Object {
      // Not kept this time; it still applies until the app closes.
    }
    _changes.add(enabled);
  }
}
