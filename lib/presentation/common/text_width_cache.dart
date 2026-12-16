import 'dart:collection';

import 'package:material_ui/material_ui.dart';

/// The width of one line of text, measured once and kept (riverpod-guide §7:
/// no `TextPainter` per row per build).
///
/// A bounded least-recently-used cache: the key is the text, its style, the
/// text scaler and the direction, so a new font, size or text scale is a
/// different key and a stale width is never used. The cache holds at most
/// [capacity] widths.
class TextWidthCache {
  /// Creates a cache of at most [capacity] widths.
  new({this.capacity = 512});

  /// The most the cache holds.
  final int capacity;

  final LinkedHashMap<_Key, double> _widths = LinkedHashMap();
  bool _listening = false;

  /// How many widths the cache holds.
  @visibleForTesting
  int get length => _widths.length;

  /// How many times a width was measured, not found in the cache.
  @visibleForTesting
  int measures = 0;

  /// How wide [text] is drawn in [style] on one line, at [textScaler].
  double widthOf(
    String text,
    TextStyle style, {
    required TextScaler textScaler,
    required TextDirection textDirection,
  }) {
    if (!_listening) {
      // A font that changes under the app (system fonts loaded or replaced)
      // measures differently: start again.
      _listening = true;
      PaintingBinding.instance.systemFonts.addListener(clear);
    }
    final key = _Key(text, style, textScaler, textDirection);
    final known = _widths.remove(key);
    if (known != null) {
      _widths[key] = known;
      return known;
    }
    measures++;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    _widths[key] = width;
    if (_widths.length > capacity) _widths.remove(_widths.keys.first);
    return width;
  }

  /// Forgets every width, as when the fonts change.
  void clear() => _widths.clear();
}

@immutable
class _Key {
  const new(this.text, this.style, this.textScaler, this.textDirection);

  final String text;
  final TextStyle style;
  final TextScaler textScaler;
  final TextDirection textDirection;

  @override
  bool operator ==(Object other) =>
      other is _Key &&
      other.text == text &&
      other.style == style &&
      other.textScaler == textScaler &&
      other.textDirection == textDirection;

  @override
  int get hashCode => Object.hash(text, style, textScaler, textDirection);
}

/// The cache of the rows of the book, shared by all of them.
final TextWidthCache rowTextWidths = TextWidthCache();
