import 'dart:async';

import 'package:our_money/services/app_shortcuts.dart';
import 'package:quick_actions/quick_actions.dart';

/// [AppShortcuts] on Android over the `quick_actions` package: the `type` of
/// a shortcut is the location it sends.
class QuickActionsAppShortcuts implements AppShortcuts {
  /// Creates the shortcuts over the plugin.
  new({this._actions = const QuickActions()}) {
    // The plugin hands over the shortcut that started the app as soon as it
    // is initialized, so the stream starts on its first listener.
    _taps = StreamController<String>.broadcast(
      onListen: () {
        if (_initialized) return;
        _initialized = true;
        unawaited(_initialize());
      },
    );
  }

  final QuickActions _actions;
  late final StreamController<String> _taps;
  bool _initialized = false;

  Future<void> _initialize() async {
    try {
      await _actions.initialize((type) {
        if (type.isNotEmpty && !_taps.isClosed) _taps.add(type);
      });
    } on Object {
      // No native side: no shortcut taps.
    }
  }

  @override
  bool get isSupported => true;

  @override
  Future<void> set(List<AppShortcut> shortcuts) async {
    try {
      await _actions.setShortcutItems([
        for (final shortcut in shortcuts)
          ShortcutItem(
            type: shortcut.type,
            localizedTitle: shortcut.title,
            icon: shortcut.icon,
          ),
      ]);
    } on Object {
      // No native side: no shortcuts to set.
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _actions.clearShortcutItems();
    } on Object {
      // No native side: no shortcuts to clear.
    }
  }

  @override
  Stream<String> get taps => _taps.stream;
}
