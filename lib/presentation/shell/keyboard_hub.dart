import 'dart:async';

import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Where the keyboard goes on the expanded layout (Story 11.5): the screens
/// tell the hub where the focus can land (the table, the search field, the
/// action bar of the selection), and the shell, the skip link and the record
/// form ask it to move the focus there.
///
/// It holds no data of the ledger: only focus nodes and callbacks.
class KeyboardHub {
  /// Whether the book shows a table that takes the focus; the skip link
  /// shows only then.
  final ValueNotifier<bool> hasTable = ValueNotifier(false);

  /// The focus of the action bar of the selection (its ✕ button), reached
  /// with Shift+Tab from the table.
  final FocusNode batchBarFocus = FocusNode(debugLabel: 'BatchBar');

  /// The transaction the record form saved last, for the row that takes the
  /// focus once the form closes; `null` once it is used.
  String? savedTransactionId;

  bool _disposed = false;
  // The book stays built under the details of an account, which have a table
  // and a search of their own: the last one registered that is on show wins.
  final List<({FocusNode focus, bool Function(String id) focusRow})> _tables =
      [];
  FocusNode? _skipFocus;
  final List<FocusNode> _searches = [];
  final List<bool Function()> _openSearches = [];

  ({FocusNode focus, bool Function(String id) focusRow})? get _table =>
      _tables.where((table) => _onShow(table.focus)).lastOrNull ??
      _tables.lastOrNull;

  /// Registers the table: [focus] is its focus node, [focusRow] focuses the
  /// row of a transaction and tells whether it can.
  void registerTable(FocusNode focus, bool Function(String id) focusRow) {
    _tables.add((focus: focus, focusRow: focusRow));
    scheduleMicrotask(_syncHasTable);
  }

  // Later than the build that registers, so listeners may rebuild.
  void _syncHasTable() {
    if (!_disposed) hasTable.value = _tables.isNotEmpty;
  }

  /// Takes the table of [focus] out.
  void unregisterTable(FocusNode focus) {
    _tables.removeWhere((table) => identical(table.focus, focus));
    scheduleMicrotask(_syncHasTable);
  }

  /// Registers the focus node of the skip link.
  // ignore: use_setters_to_change_properties
  void registerSkipLink(FocusNode focus) => _skipFocus = focus;

  /// Takes the skip link out, if [focus] is still the one registered.
  void unregisterSkipLink(FocusNode focus) {
    if (identical(_skipFocus, focus)) _skipFocus = null;
  }

  /// Moves the focus to the skip link; `false` while it is not there.
  bool focusSkipLink() {
    final focus = _skipFocus;
    if (focus == null || focus.context == null || !_tableOnShow) return false;
    focus.requestFocus();
    return true;
  }

  /// Whether the table is the one on show: the book keeps its screen built
  /// while another tab is open, and then its focus is not for the keyboard.
  bool get _tableOnShow => _onShow(_table?.focus);

  static bool _onShow(FocusNode? focus) {
    final context = focus?.context;
    return context != null && TickerMode.valuesOf(context).enabled;
  }

  /// Registers a search field.
  void registerSearch(FocusNode focus) => _searches.add(focus);

  /// Takes the search field of [focus] out.
  void unregisterSearch(FocusNode focus) {
    _searches.removeWhere((search) => identical(search, focus));
  }

  /// Registers what opens the search where the field is not always there
  /// (compact windows); it tells whether it did.
  void registerOpenSearch(bool Function() open) => _openSearches.add(open);

  /// Takes [open] out.
  void unregisterOpenSearch(bool Function() open) {
    _openSearches.remove(open);
  }

  /// Moves the focus into the table; `false` when there is none.
  bool focusTable() {
    final focus = _table?.focus;
    if (focus == null || !_tableOnShow) return false;
    focus.requestFocus();
    return true;
  }

  /// Moves the focus to the row of [id] in the table; `false` when the
  /// table cannot take it (none shown).
  bool focusRow(String id) => _table?.focusRow(id) ?? false;

  /// Moves the focus to the search field, opening it first when it is
  /// closed; `false` when the book has no search.
  bool focusSearch() {
    final field = _searches.where(_onShow).lastOrNull;
    if (field != null) {
      field.requestFocus();
      return true;
    }
    // Each one tells whether it is on show.
    return _openSearches.reversed.any((open) => open());
  }

  /// Moves the focus to the action bar of the selection; `false` while it
  /// is not shown.
  bool focusBatchBar() {
    if (batchBarFocus.context == null) return false;
    batchBarFocus.requestFocus();
    return true;
  }

  /// Frees the focus node and the notifier.
  void dispose() {
    _disposed = true;
    batchBarFocus.dispose();
    hasTable.dispose();
  }
}

/// The [KeyboardHub] of the app.
final keyboardHubProvider = Provider<KeyboardHub>((ref) {
  final hub = KeyboardHub();
  ref.onDispose(hub.dispose);
  return hub;
});

/// Whether the focus is in a text field: typed letters are then the text's.
bool focusIsInTextField() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  return context.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// The one-key shortcuts of the shell (Story 11.5): `N` opens a new
/// transaction ([onNewTransaction], `null` for a member who may not record)
/// and `/` moves the focus to the search of the book. They work only when the
/// focus is not in a text field and no Ctrl, Alt or Cmd key is down.
///
/// The layer holds a focus node that is not in the Tab order and takes the
/// focus at first, so the keys also work before anything is chosen.
class KeyboardShortcutsLayer extends ConsumerWidget {
  /// Creates the layer around [child].
  const new({super.key, required this.child, this.onNewTransaction});

  /// The frame of the shell.
  final Widget child;

  /// Called by `N`, or `null` for no such shortcut.
  final VoidCallback? onNewTransaction;

  KeyEventResult _onKey(BuildContext context, WidgetRef ref, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    // The first Tab, with nothing focused yet, starts at the skip link: the
    // page is a scope of its own, which Tab would otherwise start in.
    if (event.logicalKey == LogicalKeyboardKey.tab &&
        !keyboard.isShiftPressed &&
        FocusManager.instance.primaryFocus is FocusScopeNode) {
      return ref.read(keyboardHubProvider).focusSkipLink()
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed ||
        focusIsInTextField()) {
      return KeyEventResult.ignored;
    }
    // A form or dialog above the shell owns the keys: `N` must not open a
    // second form over an unsaved one.
    if (ModalRoute.of(context)?.isCurrent == false) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.keyN) {
      final open = onNewTransaction;
      if (open == null) return KeyEventResult.ignored;
      open();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.slash) {
      return ref.read(keyboardHubProvider).focusSearch()
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Focus(
    skipTraversal: true,
    onKeyEvent: (_, event) => _onKey(context, ref, event),
    child: child,
  );
}

/// "Bỏ qua tới bảng Giao dịch": the first Tab stop of the expanded layout. It
/// shows only while it has the focus, at the top left; Enter or a tap moves
/// the focus into the table of the book. It is not there while the book shows
/// no table.
class SkipToTableLink extends ConsumerStatefulWidget {
  /// Creates the link.
  const new({super.key});

  @override
  ConsumerState<SkipToTableLink> createState() => _SkipToTableLinkState();
}

class _SkipToTableLinkState extends ConsumerState<SkipToTableLink> {
  final FocusNode _focus = FocusNode(debugLabel: 'SkipToTable');
  bool _focused = false;
  late final KeyboardHub _hub = ref.read(keyboardHubProvider);

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
    _hub.registerSkipLink(_focus);
  }

  @override
  void dispose() {
    _hub.unregisterSkipLink(_focus);
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focus.hasFocus != _focused) setState(() => _focused = _focus.hasFocus);
  }

  void _activate() => ref.read(keyboardHubProvider).focusTable();

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      _activate();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final hub = ref.watch(keyboardHubProvider);
    return ValueListenableBuilder<bool>(
      valueListenable: hub.hasTable,
      builder: (context, hasTable, _) {
        if (!hasTable) return const SizedBox.shrink();
        final colors = context.appColors;
        final label = AppLocalizations.of(context).skipToTable;
        return Focus(
          focusNode: _focus,
          onKeyEvent: _onKey,
          child: Semantics(
            container: true,
            link: true,
            label: label,
            onTap: _activate,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: _activate,
              child: _focused
                  ? Material(
                      key: const ValueKey('skip-to-table'),
                      color: colors.primaryContainer,
                      elevation: 3,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadius.md),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.spaceMd,
                          vertical: AppSpacing.spaceSm,
                        ),
                        child: Text(
                          label,
                          style: AppTypography.labelLg.copyWith(
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                      ),
                    )
                  : const SizedBox(
                      key: ValueKey('skip-to-table'),
                      width: 1,
                      height: 1,
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// Opens the dialog that lists the keyboard shortcuts (Story 11.5).
Future<void> showKeyboardShortcutsDialog(BuildContext context) =>
    showDialog<void>(
      context: context,
      builder: (_) => const _ShortcutsDialog(),
    );

class _ShortcutsDialog extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final rows = <(String, String)>[
      ('Tab', l10n.shortcutsRowTab),
      ('↑ ↓', l10n.shortcutsRowMove),
      ('Home / End', l10n.shortcutsRowEnds),
      ('Page Up / Page Down', l10n.shortcutsRowPage),
      ('Space', l10n.shortcutsRowSelect),
      ('Enter', l10n.shortcutsRowOpen),
      ('Shift + Tab', l10n.shortcutsRowBar),
      ('Esc', l10n.shortcutsRowClear),
      ('N', l10n.shortcutsRowNew),
      ('/', l10n.shortcutsRowSearch),
      ('Enter', l10n.shortcutsRowSave),
      ('Ctrl / Cmd + Enter', l10n.shortcutsRowSaveAny),
    ];
    return AlertDialog(
      key: const ValueKey('keyboard-shortcuts'),
      title: Text(l10n.shortcutsTitle),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (keys, text) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.spaceXs,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 160,
                        child: Text(
                          keys,
                          style: AppTypography.labelLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          text,
                          style: AppTypography.bodyMd.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonClose),
        ),
      ],
    );
  }
}
