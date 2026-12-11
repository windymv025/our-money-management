import 'dart:async';

import 'package:our_money/services/app_shortcuts.dart';

/// An [AppShortcuts] that keeps what the app sets and sends the locations a
/// test gives it.
class FakeAppShortcuts implements AppShortcuts {
  /// Creates the shortcuts.
  new();

  /// The shortcuts now.
  List<AppShortcut> current = const [];

  /// Every [set], in order.
  final List<List<AppShortcut>> sets = [];

  /// How many times [clear] was called.
  int clears = 0;

  final StreamController<String> _taps = StreamController.broadcast();

  @override
  bool get isSupported => true;

  @override
  Future<void> set(List<AppShortcut> shortcuts) async {
    sets.add(shortcuts);
    current = shortcuts;
  }

  @override
  Future<void> clear() async {
    clears++;
    current = const [];
  }

  @override
  Stream<String> get taps => _taps.stream;

  /// Sends [type] as a tap on a shortcut.
  void tap(String type) => _taps.add(type);
}
