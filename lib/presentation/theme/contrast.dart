import 'dart:math' as math;
import 'dart:ui' show Color;

/// The WCAG 2.x relative luminance of the opaque sRGB [color] (0 to 1).
double relativeLuminance(Color color) {
  double linear(double channel) => channel <= 0.04045
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linear(color.r) +
      0.7152 * linear(color.g) +
      0.0722 * linear(color.b);
}

/// The WCAG 2.x contrast ratio between two opaque colours, from 1 to 21.
///
/// The order does not matter: the lighter colour is always the numerator.
double contrastRatio(Color a, Color b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}
