import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/app_shortcuts.dart';
import 'package:our_money/services/impl/shortcuts/quick_actions_app_shortcuts.dart';
import 'package:quick_actions/quick_actions.dart';

class _FakeQuickActions implements QuickActions {
  QuickActionHandler? handler;
  List<ShortcutItem> items = const [];
  int clears = 0;
  bool fails = false;

  @override
  Future<void> initialize(QuickActionHandler handler) async {
    if (fails) throw StateError('no native side');
    this.handler = handler;
  }

  @override
  Future<void> setShortcutItems(List<ShortcutItem> items) async {
    if (fails) throw StateError('no native side');
    this.items = items;
  }

  @override
  Future<void> clearShortcutItems() async {
    if (fails) throw StateError('no native side');
    clears++;
    items = const [];
  }
}

void main() {
  late _FakeQuickActions actions;
  late QuickActionsAppShortcuts shortcuts;

  setUp(() {
    actions = _FakeQuickActions();
    shortcuts = QuickActionsAppShortcuts(actions: actions);
  });

  test('set passes the type, title and icon of each shortcut', () async {
    await shortcuts.set(const [
      AppShortcut(
        type: '/transaction/new/expense?source=shortcut',
        title: 'Ghi Chi',
        icon: 'ic_shortcut_expense',
      ),
    ]);
    final item = actions.items.single;
    expect(item.type, '/transaction/new/expense?source=shortcut');
    expect(item.localizedTitle, 'Ghi Chi');
    expect(item.icon, 'ic_shortcut_expense');
  });

  test('clear removes the shortcuts', () async {
    await shortcuts.clear();
    expect(actions.clears, 1);
  });

  test('the plugin starts on the first listener and sends the types', () async {
    final types = <String>[];
    shortcuts.taps.listen(types.add);
    await Future<void>.delayed(Duration.zero);
    actions.handler!('/transaction/new/income?source=shortcut');
    actions.handler!('');
    await Future<void>.delayed(Duration.zero);
    expect(types, ['/transaction/new/income?source=shortcut']);
  });

  test('a plugin that fails throws nothing', () async {
    actions.fails = true;
    shortcuts.taps.listen((_) {});
    await shortcuts.set(const []);
    await shortcuts.clear();
  });
}
