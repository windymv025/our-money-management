import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Lays out two children across the full width: the first at the start edge
/// and the second at the end edge of the same line when both fit (with
/// [gap] between them), otherwise the second on its own line under the
/// first, still against the end edge. Each child gets the full width to
/// wrap in.
///
/// A `Wrap` with `spaceBetween` cannot do this: a run with one child sits at
/// the start.
class StartEndLayout extends MultiChildRenderObjectWidget {
  /// Creates the layout of [start] and [end].
  new({
    super.key,
    required Widget start,
    required Widget end,
    this.gap = 0,
    this.runGap = 0,
  }) : super(children: [start, end]);

  /// The least space between the two on one line.
  final double gap;

  /// The space between the two lines when the end goes under the start.
  final double runGap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderStartEnd(gap: gap, runGap: runGap);

  @override
  void updateRenderObject(BuildContext context, RenderStartEnd renderObject) {
    renderObject
      ..gap = gap
      ..runGap = runGap;
  }
}

/// The parent data of the two children of a [RenderStartEnd].
class StartEndParentData extends ContainerBoxParentData<RenderBox>;

/// The render object of [StartEndLayout].
class RenderStartEnd extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, StartEndParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, StartEndParentData> {
  /// Creates the render object.
  new({required this._gap, required this._runGap});

  double _gap;
  double _runGap;

  /// The least space between the two on one line.
  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  /// The space between the two lines.
  double get runGap => _runGap;
  set runGap(double value) {
    if (value == _runGap) return;
    _runGap = value;
    markNeedsLayout();
  }

  RenderBox get _start => firstChild!;
  RenderBox get _end => childAfter(_start)!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! StartEndParentData) {
      child.parentData = StartEndParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    final start = _start.getMinIntrinsicWidth(height);
    final end = _end.getMinIntrinsicWidth(height);
    return start > end ? start : end;
  }

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _start.getMaxIntrinsicWidth(height) +
      _gap +
      _end.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _measure(width, dry: true).size.height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_measure(constraints.maxWidth, dry: true).size);

  @override
  void performLayout() {
    final result = _measure(constraints.maxWidth, dry: false);
    size = constraints.constrain(result.size);
    (_start.parentData! as StartEndParentData).offset = result.startOffset;
    (_end.parentData! as StartEndParentData).offset = result.endOffset;
  }

  ({Size size, Offset startOffset, Offset endOffset}) _measure(
    double maxWidth, {
    required bool dry,
  }) {
    final loose = BoxConstraints(maxWidth: maxWidth);
    Size layoutOf(RenderBox child) {
      if (dry) return child.getDryLayout(loose);
      child.layout(loose, parentUsesSize: true);
      return child.size;
    }

    final start = layoutOf(_start);
    final end = layoutOf(_end);
    final width = maxWidth.isFinite ? maxWidth : start.width + _gap + end.width;
    if (start.width + _gap + end.width <= width) {
      final height = start.height > end.height ? start.height : end.height;
      return (
        size: Size(width, height),
        startOffset: Offset(0, (height - start.height) / 2),
        endOffset: Offset(width - end.width, (height - end.height) / 2),
      );
    }
    return (
      size: Size(width, start.height + _runGap + end.height),
      startOffset: Offset.zero,
      endOffset: Offset(width - end.width, start.height + _runGap),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
