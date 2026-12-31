import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/reports/category_chart.dart'
    show paintChartSlot;

/// Space between two slices of a donut, in degrees.
const double donutGapDegrees = 2;

/// How far a chosen slice stands out of the ring.
const double donutSelectedGrow = 6;

/// A slice of a donut: its `amount` (above 0) and how it is filled.
typedef DonutSlice = ({int amount, Color color, bool hatched});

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
    required this.hatchColor,
    this.selected,
    this.grow = donutSelectedGrow,
  });

  /// The slices, in order.
  final List<DonutSlice> slices;

  /// How thick the ring is.
  final double ring;

  /// The colour of the stripes of a hatched slice.
  final Color hatchColor;

  /// The place of the chosen slice, if any.
  final int? selected;

  /// The room around the ring for a chosen slice; 0 when none is chosen.
  final double grow;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold(0, (sum, slice) => sum + slice.amount);
    if (total <= 0) return;
    final full = Offset.zero & size;
    final outer = full.deflate(grow);
    final inner = outer.deflate(ring);
    final gap = slices.length > 1 ? donutGapDegrees * math.pi / 180 : 0.0;
    var start = -math.pi / 2;
    for (final (index, slice) in slices.indexed) {
      final sweep = 2 * math.pi * slice.amount / total;
      final color = slice.color;
      final edge = index == selected ? full : outer;
      if (slices.length == 1) {
        // An arc cannot go all the way round, so one slice is two ovals.
        final path = Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(edge)
          ..addOval(inner);
        _fill(canvas, path, full, color, slice.hatched);
        return;
      }
      final from = start + gap / 2;
      final length = math.max(sweep - gap, 0.001);
      final path = Path()
        ..arcTo(edge, from, length, true)
        ..arcTo(inner, from + length, -length, false)
        ..close();
      _fill(canvas, path, full, color, slice.hatched);
      start += sweep;
    }
  }

  void _fill(Canvas canvas, Path path, Rect area, Color color, bool hatched) {
    canvas
      ..save()
      ..clipPath(path);
    paintChartSlot(
      canvas,
      area,
      color: color,
      hatched: hatched,
      hatchColor: hatchColor,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(DonutPainter old) =>
      old.ring != ring ||
      old.hatchColor != hatchColor ||
      old.selected != selected ||
      old.grow != grow ||
      !listEquals(old.slices, slices);
}
