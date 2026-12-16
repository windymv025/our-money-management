import 'package:material_ui/material_ui.dart';

/// [builder]'s widget, built again only when [inputs] stop being `==` the
/// inputs of the last build (or when something [builder] reads from the
/// context changes: theme, text scale, locale).
///
/// A list item holding rows that cost to build uses it so that a rebuild of
/// the list, caused by data of other items, hands the same widget back and
/// Flutter skips the whole subtree. [inputs] must hold everything [builder]
/// uses that is not read from the context: a record of values with `==`.
class Memo extends StatefulWidget {
  /// Creates the memo of [builder] over [inputs].
  const new({super.key, required this.inputs, required this.builder});

  /// What [builder] depends on; compared with `==`.
  final Object? inputs;

  /// Builds the child.
  final WidgetBuilder builder;

  @override
  State<Memo> createState() => _MemoState();
}

class _MemoState extends State<Memo> {
  Object? _inputs;
  Widget? _child;

  @override
  void reassemble() {
    super.reassemble();
    // A hot reload may have changed the builder: build it again.
    _child = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The child read something from the context that changed.
    _child = null;
  }

  @override
  Widget build(BuildContext context) {
    final child = _child;
    if (child != null && _inputs == widget.inputs) return child;
    _inputs = widget.inputs;
    return _child = widget.builder(context);
  }
}
