import 'package:flutter/foundation.dart' show immutable, listEquals;

/// An unmodifiable list with `==` by its items, for a derived provider to
/// return: a recompute that gives the same items notifies no listener (a
/// plain `List` is `==` only to itself).
@immutable
final class ValueList<T> {
  /// Creates the list of [items].
  new(Iterable<T> items) : items = List.unmodifiable(items);

  /// The items, in order.
  final List<T> items;

  /// The number of items.
  int get length => items.length;

  /// Whether there is no item.
  bool get isEmpty => items.isEmpty;

  /// Whether there is an item.
  bool get isNotEmpty => items.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is ValueList<T> && listEquals(other.items, items);

  @override
  int get hashCode => Object.hashAll(items);
}
