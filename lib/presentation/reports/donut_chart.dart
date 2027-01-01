import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

/// Space between two slices of a donut.
const double donutGap = 3;

/// Radius of the corners of a slice, smaller in a slice too thin for it.
const double donutSliceRadius = 4;

/// How far a chosen slice stands out of the ring.
const double donutSelectedGrow = 6;

/// A slice of a donut: its `amount` (above 0) and its colour.
typedef DonutSlice = ({int amount, Color color});

/// Which of the `amounts` (all above 0) of a donut of `size` is at
/// [position], or `null` in the hole and outside the ring. The slices run
/// clockwise from the top; the ring is `ring` thick.
int? donutSliceAt(Offset position, Size size, double ring, List<int> amounts) {
  final total = amounts.fold(0, (sum, amount) => sum + amount);
  if (total <= 0) return null;
  final fromCentre = position - size.center(Offset.zero);
  final outer = size.shortestSide / 2;
  final distance = fromCentre.distance;
  if (distance > outer || distance < outer - donutSelectedGrow - ring) {
    return null;
  }
  final turn =
      (math.atan2(fromCentre.dx, -fromCentre.dy) / (2 * math.pi)) % 1.0;
  var end = 0;
  for (final (index, amount) in amounts.indexed) {
    end += amount;
    if (turn * total < end) return index;
  }
  return amounts.length - 1;
}

/// Paints a ring of [slices], clockwise from the top, each as wide as its
/// share. The slice [selected] stands [grow] out of the ring;
/// the ring leaves that much room around it.
class DonutPainter extends CustomPainter {
  /// Creates the painter of [slices].
  const new({
    required this.slices,
    required this.ring,
    this.selected,
    this.grow = donutSelectedGrow,
  });

  /// The slices, in order.
  final List<DonutSlice> slices;

  /// How thick the ring is.
  final double ring;

  /// The place of the chosen slice, if any.
  final int? selected;

  /// The room around the ring for a chosen slice; 0 when none is chosen.
  final double grow;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold(0, (sum, slice) => sum + slice.amount);
    if (total <= 0) return;
    final centre = size.center(Offset.zero);
    final outer = size.shortestSide / 2 - grow;
    final inner = outer - ring;
    if (slices.length == 1) {
      // An arc cannot go all the way round, so one slice is a circle.
      final edge = selected == 0 ? outer + grow : outer;
      canvas.drawCircle(
        centre,
        (edge + inner) / 2,
        Paint()
          ..color = slices.single.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = edge - inner,
      );
      return;
    }
    var start = -math.pi / 2;
    for (final (index, slice) in slices.indexed) {
      final sweep = 2 * math.pi * slice.amount / total;
      _paintSlice(
        canvas,
        centre,
        inner: inner,
        outer: index == selected ? outer + grow : outer,
        start: start,
        sweep: sweep,
        color: slice.color,
      );
      start += sweep;
    }
  }

  /// Paints one slice with round corners: the slice made smaller on every
  /// side by the radius, then a round stroke that brings it back to size.
  void _paintSlice(
    Canvas canvas,
    Offset centre, {
    required double inner,
    required double outer,
    required double start,
    required double sweep,
    required Color color,
  }) {
    // The width of the slice where it is thinnest.
    final width = math.min(sweep, math.pi) * inner;
    final gap = math.min(donutGap, width / 2);
    final radius = math.min(donutSliceRadius, (width - gap) / 2);
    // How far each side is moved in, the same along the whole side.
    final side = gap / 2 + radius;
    double turnAt(double distance) =>
        math.min(math.asin(math.min(1, side / distance)), sweep / 2);
    void arc(Path path, double distance, {required bool back}) {
      final turn = turnAt(distance);
      final length = math.max(sweep - 2 * turn, 0.001);
      path.arcTo(
        Rect.fromCircle(center: centre, radius: distance),
        back ? start + turn + length : start + turn,
        back ? -length : length,
        !back,
      );
    }

    final path = Path();
    arc(path, outer - radius, back: false);
    arc(path, inner + radius, back: true);
    path.close();
    canvas
      ..drawPath(path, Paint()..color = color)
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * radius
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(DonutPainter old) =>
      old.ring != ring ||
      old.selected != selected ||
      old.grow != grow ||
      !listEquals(old.slices, slices);
}
