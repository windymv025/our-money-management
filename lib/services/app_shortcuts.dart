import 'package:meta/meta.dart';

/// One shortcut on the app icon (Story 12.8): its [type] is the location it
/// opens, its [title] the words shown in the user's language, its [icon] the
/// name of a drawable of the app.
@immutable
class AppShortcut {
  /// Creates the shortcut.
  const new({required this.type, required this.title, required this.icon});

  /// The location a tap opens (`/transaction/new/<kind>?source=shortcut`).
  final String type;

  /// The label, in the language of the app.
  final String title;

  /// The drawable name of the icon.
  final String icon;

  @override
  bool operator ==(Object other) =>
      other is AppShortcut &&
      other.type == type &&
      other.title == title &&
      other.icon == icon;

  @override
  int get hashCode => Object.hash(type, title, icon);
}

/// The dynamic shortcuts of the app icon (Story 12.8, FR-22): the words they
/// show and the locations they send, never a ledger value.
///
/// Every method never throws; one that cannot do its work does nothing.
abstract interface class AppShortcuts {
  /// Whether this platform has such shortcuts.
  bool get isSupported;

  /// Replaces the shortcuts with [shortcuts].
  Future<void> set(List<AppShortcut> shortcuts);

  /// Removes every shortcut.
  Future<void> clear();

  /// The locations a tap sent, while the app runs and the one that started
  /// it. Listen before the first tap can arrive.
  Stream<String> get taps;
}

/// [AppShortcuts] of a platform that has none (web, iOS, tests until they
/// override it).
class NoAppShortcuts implements AppShortcuts {
  /// Creates the shortcuts.
  const new();

  @override
  bool get isSupported => false;

  @override
  Future<void> set(List<AppShortcut> shortcuts) async {}

  @override
  Future<void> clear() async {}

  @override
  Stream<String> get taps => const Stream.empty();
}
