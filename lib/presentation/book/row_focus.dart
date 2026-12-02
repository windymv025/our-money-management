import 'package:material_ui/material_ui.dart';

/// Where the focus goes once a row of a list of transactions is deleted
/// from its details (S12, Story 3.11): to the row right after it in the
/// order shown before the delete, to the one before it when it was the
/// last, or, when no row is left, to the screen's empty state.
///
/// The list sets [order] each time it builds; each row [attach]es its
/// focus node while it is built; the list wraps its empty state in a
/// [Focus] on [emptyFocus].
class RowFocusController {
  /// The IDs of the rows in the order shown.
  List<String> order = const [];

  final Map<String, FocusNode> _rows = {};

  /// The focus of the empty state shown once no row is left.
  final FocusNode emptyFocus = FocusNode(
    debugLabel: 'RowFocus empty',
    skipTraversal: true,
  );

  /// Row [id] is built and takes the focus with [node].
  void attach(String id, FocusNode node) => _rows[id] = node;

  /// Row [id] is no longer built.
  void detach(String id, FocusNode node) {
    if (identical(_rows[id], node)) _rows.remove(id);
  }

  /// The row to focus once row [id] is gone from [order]: the next one,
  /// otherwise the one before it; `null` when [id] was the only row or is
  /// not in [order].
  static String? neighborOf(List<String> order, String id) {
    final index = order.indexOf(id);
    if (index < 0) return null;
    if (index + 1 < order.length) return order[index + 1];
    if (index > 0) return order[index - 1];
    return null;
  }

  /// Moves the focus after row [id] was deleted, [before] being the order
  /// shown when its details opened. Tries now and, while the list has not
  /// built the target yet, once more after the next frame.
  void focusAfterDelete(String id, List<String> before) {
    final target = neighborOf(before, id);
    bool focus() {
      final node = target == null ? null : _rows[target];
      if (node != null && node.context != null) {
        node.requestFocus();
        return true;
      }
      if (target == null && emptyFocus.context != null) {
        emptyFocus.requestFocus();
        return true;
      }
      return false;
    }

    if (focus()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (focus()) return;
      // The target is not built (scrolled far away): the empty state, if
      // shown, else leave the focus where the navigator puts it.
      if (emptyFocus.context != null) emptyFocus.requestFocus();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Releases the focus node of the empty state.
  void dispose() => emptyFocus.dispose();
}

/// Gives the rows below it one [RowFocusController].
class RowFocusGroup extends StatefulWidget {
  /// Creates the group around [child].
  const new({super.key, required this.child});

  /// The list and its empty state.
  final Widget child;

  /// The controller of the closest group, or `null` when there is none.
  static RowFocusController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_RowFocusScope>()?.controller;

  @override
  State<RowFocusGroup> createState() => _RowFocusGroupState();
}

class _RowFocusGroupState extends State<RowFocusGroup> {
  final RowFocusController _controller = RowFocusController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _RowFocusScope(controller: _controller, child: widget.child);
}

class _RowFocusScope extends InheritedWidget {
  const new({required this.controller, required super.child});

  final RowFocusController controller;

  @override
  bool updateShouldNotify(_RowFocusScope oldWidget) => false;
}
