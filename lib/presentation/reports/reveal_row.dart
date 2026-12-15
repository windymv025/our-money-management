import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';

/// Scrolls the row with [key] of a lazy list into view, 20% from the top of
/// the window. [context] is the list's own context, [index] the place of the
/// row and [estimatedRowExtent] about how tall a row is.
///
/// A row that is built is found by its key in the built part of the tree and
/// shown with [Scrollable.ensureVisible]. A row that is not built yet is
/// reached in two steps: the view jumps to where the row should be (the
/// start of the list plus [index] rows), and once the rows there are built
/// the row is shown the same way.
void revealRow(
  BuildContext context, {
  required Key key,
  required int index,
  required double estimatedRowExtent,
  required bool reduceMotion,
}) {
  if (!context.mounted) return;
  if (_ensureVisible(context, key, reduceMotion)) return;
  final position = Scrollable.maybeOf(context)?.position;
  final box = context.findRenderObject();
  if (position == null || box == null) return;
  // Where the list starts, in scroll offset.
  final start = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
  position.jumpTo(
    (start + index * estimatedRowExtent - position.viewportDimension * 0.2)
        .clamp(position.minScrollExtent, position.maxScrollExtent),
  );
  _settle(context, key, reduceMotion, _maxSteps);
  WidgetsBinding.instance.ensureVisualUpdate();
}

/// How many frames [revealRow] spends stepping towards a row that is taller
/// than estimated.
const int _maxSteps = 5;

/// Once the rows around the jump are built, shows the row with [key]; if it
/// is still not built (rows were taller than estimated, so the jump landed
/// short), steps a window further down and tries again, [steps] more times.
void _settle(BuildContext context, Key key, bool reduceMotion, int steps) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    if (_ensureVisible(context, key, reduceMotion) || steps <= 0) return;
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || position.pixels >= position.maxScrollExtent) {
      return;
    }
    position.jumpTo(
      (position.pixels + position.viewportDimension * 0.8).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
    _settle(context, key, reduceMotion, steps - 1);
    WidgetsBinding.instance.ensureVisualUpdate();
  });
}

/// Shows the built row with [key] under [context]; `false` when it is not
/// built.
bool _ensureVisible(BuildContext context, Key key, bool reduceMotion) {
  Element? found;
  void visit(Element element) {
    if (found != null) return;
    if (element.widget.key == key) {
      found = element;
      return;
    }
    element.visitChildren(visit);
  }

  (context as Element).visitChildren(visit);
  final target = found;
  if (target == null) return false;
  Scrollable.ensureVisible(
    target,
    alignment: 0.2,
    duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 300),
    curve: Curves.easeInOut,
  );
  return true;
}
