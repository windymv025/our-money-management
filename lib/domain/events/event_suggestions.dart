import 'package:our_money/domain/ledger/ledger_rules.dart';

/// The type labels to offer for an event (Story 15.1, AD-30): [fixed] first,
/// in their order, then the labels the household's live events carry, each
/// once, in the order of first use. Two labels that differ only in case or
/// surrounding spaces are one; the first spelling stays.
List<String> eventTypeSuggestions(
  LedgerSnapshot snapshot, {
  List<String> fixed = const [],
}) => _suggestions(fixed, [
  for (final event in _sortedById(snapshot.events, (e) => e.id))
    if (event.deletedAt == null) ?event.eventTypeLabel,
]);

/// The relations to offer for a guest (Story 15.1, AD-30), built as
/// [eventTypeSuggestions] from the live guests' `relation`.
List<String> guestRelationSuggestions(
  LedgerSnapshot snapshot, {
  List<String> fixed = const [],
}) => _suggestions(fixed, [
  for (final guest in _sortedById(snapshot.eventGuests, (g) => g.id))
    if (guest.deletedAt == null) guest.relation,
]);

List<T> _sortedById<T>(Iterable<T> items, String Function(T) idOf) =>
    items.toList()..sort((a, b) => idOf(a).compareTo(idOf(b)));

List<String> _suggestions(List<String> fixed, List<String> used) {
  final seen = <String>{};
  final result = <String>[];
  for (final text in [...fixed, ...used]) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || !seen.add(trimmed.toLowerCase())) continue;
    result.add(trimmed);
  }
  return result;
}
