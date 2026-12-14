// What the guest tab of an event shows (Story 15.4): the live guests of one
// event, filtered, sorted and summed, the guest lookup of the event list and
// the suggestions of the guest form. All pure; nothing is stored.

import 'package:meta/meta.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';

/// How the guest list is ordered.
enum GuestSort {
  /// By name, A to Z.
  name,

  /// By gift money, the most first.
  gift,

  /// By relation, then name.
  relation,

  /// The last added first.
  newest,
}

/// The relations offered as chips before the household's own (Story 15.4).
enum FixedRelation {
  /// Họ hàng.
  relative,

  /// Bạn bè.
  friend,

  /// Đồng nghiệp.
  colleague,

  /// Hàng xóm.
  neighbor,

  /// Bạn cô dâu: weddings and engagements only.
  brideFriend,

  /// Bạn chú rể: weddings and engagements only.
  groomFriend;

  /// Whether the relation is offered for an event of [type].
  bool appliesTo(EventType type) => switch (this) {
    brideFriend ||
    groomFriend => type == EventType.wedding || type == EventType.engagement,
    _ => true,
  };
}

/// The fixed relations offered for an event of [type], in order.
List<FixedRelation> fixedRelationsFor(EventType type) => [
  for (final relation in FixedRelation.values)
    if (relation.appliesTo(type)) relation,
];

/// What narrows the guest list: a [query] (name, relation or note, without
/// case or diacritics), a [relation] (as a chip stores it) and an
/// [attendance].
@immutable
final class GuestFilter {
  /// Creates a filter.
  const new({this.query = '', this.relation, this.attendance});

  /// The words typed in the search box.
  final String query;

  /// The relation chosen, compared without case and spaces, or `null`.
  final String? relation;

  /// The attendance chosen, or `null` for any.
  final GuestAttendance? attendance;

  /// Whether nothing narrows the list.
  bool get isEmpty =>
      query.trim().isEmpty && relation == null && attendance == null;

  /// A copy with the given parts changed; `clearRelation` and
  /// `clearAttendance` remove a chosen value.
  GuestFilter copyWith({
    String? query,
    String? relation,
    GuestAttendance? attendance,
    bool clearRelation = false,
    bool clearAttendance = false,
  }) => GuestFilter(
    query: query ?? this.query,
    relation: clearRelation ? null : relation ?? this.relation,
    attendance: clearAttendance ? null : attendance ?? this.attendance,
  );

  @override
  bool operator ==(Object other) =>
      other is GuestFilter &&
      other.query == query &&
      other.relation == relation &&
      other.attendance == attendance;

  @override
  int get hashCode => Object.hash(query, relation, attendance);

  // A search text is a name: it stays out of logs.
  @override
  String toString() => 'GuestFilter()';
}

/// The live guests of event [eventId] in [snapshot]: not deleted, and none at
/// all when the event is missing or deleted (a deleted event hides its
/// guests).
List<EventGuest> liveGuestsOf(LedgerSnapshot snapshot, String eventId) {
  final event = snapshot.event(eventId);
  if (event == null || event.deletedAt != null) return const [];
  return [
    for (final guest in snapshot.eventGuests)
      if (guest.eventId == eventId && guest.deletedAt == null) guest,
  ];
}

String _fold(String text) => foldForSearch(text.trim()).text;

/// The guests of [guests] that [filter] keeps, ordered by [sort] (ties by ID,
/// so the order is stable).
List<EventGuest> filterAndSortGuests(
  Iterable<EventGuest> guests, {
  GuestFilter filter = const GuestFilter(),
  GuestSort sort = GuestSort.name,
}) {
  final needle = _fold(filter.query);
  final relation = filter.relation?.trim().toLowerCase();
  final kept = <(EventGuest, String, String)>[];
  for (final guest in guests) {
    if (filter.attendance != null && guest.attendance != filter.attendance) {
      continue;
    }
    if (relation != null && guest.relation.trim().toLowerCase() != relation) {
      continue;
    }
    final name = _fold(guest.name);
    final relationKey = _fold(guest.relation);
    if (needle.isNotEmpty &&
        !name.contains(needle) &&
        !relationKey.contains(needle) &&
        !_fold(guest.note).contains(needle)) {
      continue;
    }
    kept.add((guest, name, relationKey));
  }
  kept.sort((a, b) {
    final order = switch (sort) {
      GuestSort.name => a.$2.compareTo(b.$2),
      GuestSort.gift => b.$1.gift.minor.compareTo(a.$1.gift.minor),
      GuestSort.relation => switch (a.$3.compareTo(b.$3)) {
        0 => a.$2.compareTo(b.$2),
        final other => other,
      },
      // IDs are UUID v7: a later one sorts higher.
      GuestSort.newest => b.$1.id.compareTo(a.$1.id),
    };
    return order != 0 ? order : a.$1.id.compareTo(b.$1.id);
  });
  return List.unmodifiable([for (final entry in kept) entry.$1]);
}

/// The distinct relations of [guests], each once (the first spelling; the same
/// text without case or spaces is one), sorted without case.
List<String> relationsOf(Iterable<EventGuest> guests) {
  final seen = <String, String>{};
  for (final guest in guests) {
    final relation = guest.relation.trim();
    if (relation.isNotEmpty) {
      seen.putIfAbsent(relation.toLowerCase(), () => relation);
    }
  }
  return List.unmodifiable(
    seen.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
  );
}

/// The strip above the guest list: how many guests, how many people come and
/// the gift money (in-kind gifts count for nothing).
@immutable
final class GuestSummary {
  /// Creates the summary.
  const new({
    required this.guestCount,
    required this.attendeeCount,
    required this.giftTotal,
    this.goldTotals = const [],
  });

  /// How many guests.
  final int guestCount;

  /// The guests who come plus their companions.
  final int attendeeCount;

  /// The gift money in the main currency.
  final Money giftTotal;

  /// The gift gold per gold code (Story 16.5), in the order the codes first
  /// appear among the guests; none when no guest gave gold.
  final List<Money> goldTotals;

  @override
  bool operator ==(Object other) =>
      other is GuestSummary &&
      other.guestCount == guestCount &&
      other.attendeeCount == attendeeCount &&
      other.giftTotal == giftTotal &&
      _sameMoney(other.goldTotals, goldTotals);

  @override
  int get hashCode => Object.hash(
    guestCount,
    attendeeCount,
    giftTotal,
    Object.hashAll(goldTotals),
  );

  static bool _sameMoney(List<Money> a, List<Money> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  String toString() => 'GuestSummary($guestCount, $attendeeCount)';
}

/// The summary of [guests]. Only a gift in [mainCurrency] is summed, as in
/// `eventTotals`.
GuestSummary guestSummary(
  Iterable<EventGuest> guests, {
  required String mainCurrency,
}) {
  var count = 0;
  var attendees = 0;
  var gifts = 0;
  final gold = <String, int>{};
  for (final guest in guests) {
    count++;
    if (guest.giftGold case final given? when given.minor > 0) {
      gold[given.currency] = (gold[given.currency] ?? 0) + given.minor;
    }
    if (guest.attendance == GuestAttendance.yes) {
      attendees += 1 + guest.companions;
    }
    if (guest.gift.currency == mainCurrency) gifts += guest.gift.minor;
  }
  return GuestSummary(
    guestCount: count,
    attendeeCount: attendees,
    giftTotal: Money(gifts, mainCurrency),
    goldTotals: List.unmodifiable([
      for (final MapEntry(:key, :value) in gold.entries) Money(value, key),
    ]),
  );
}

/// The attendance a new guest of [event] starts with: unknown before the
/// event day, yes from that day.
GuestAttendance defaultGuestAttendance(Event event, CalendarDay today) =>
    today.isBefore(event.startsOn)
    ? GuestAttendance.unknown
    : GuestAttendance.yes;

/// Whether event [eventId] already has a live guest named [name] (without
/// case, diacritics or surrounding spaces), other than guest [exceptId].
bool hasGuestNamed(
  LedgerSnapshot snapshot,
  String eventId,
  String name, {
  String? exceptId,
}) {
  final key = _fold(name);
  if (key.isEmpty) return false;
  for (final guest in liveGuestsOf(snapshot, eventId)) {
    if (guest.id != exceptId && _fold(guest.name) == key) return true;
  }
  return false;
}

/// A guest of another event of the household, offered when a name is typed.
@immutable
final class GuestNameSuggestion {
  /// Creates the suggestion.
  const new({
    required this.name,
    required this.relation,
    required this.gift,
    required this.eventName,
  });

  /// The name as it was written.
  final String name;

  /// The relation they had.
  final String relation;

  /// What they gave.
  final Money gift;

  /// The event they gave it at.
  final String eventName;

  @override
  bool operator ==(Object other) =>
      other is GuestNameSuggestion &&
      other.name == name &&
      other.relation == relation &&
      other.gift == gift &&
      other.eventName == eventName;

  @override
  int get hashCode => Object.hash(name, relation, gift, eventName);

  @override
  String toString() => 'GuestNameSuggestion()';
}

/// At most [limit] names of the live guests of the other live events of the
/// household that contain [query] (without case or diacritics), one per name:
/// the one of the event that started last. Nothing for an empty [query].
List<GuestNameSuggestion> guestNameSuggestions(
  LedgerSnapshot snapshot,
  String query, {
  required String exceptEventId,
  int limit = 3,
}) {
  final needle = _fold(query);
  if (needle.isEmpty) return const [];
  final best = <String, (EventGuest, Event)>{};
  for (final guest in snapshot.eventGuests) {
    if (guest.deletedAt != null || guest.eventId == exceptEventId) continue;
    final event = snapshot.event(guest.eventId);
    if (event == null || event.deletedAt != null) continue;
    final name = _fold(guest.name);
    if (!name.contains(needle)) continue;
    final current = best[name];
    if (current == null ||
        event.startsOn.isAfter(current.$2.startsOn) ||
        (event.startsOn == current.$2.startsOn &&
            guest.id.compareTo(current.$1.id) > 0)) {
      best[name] = (guest, event);
    }
  }
  final sorted = best.entries.toList()
    ..sort((a, b) {
      final starts = b.value.$2.startsOn.compareTo(a.value.$2.startsOn);
      return starts != 0 ? starts : a.key.compareTo(b.key);
    });
  return List.unmodifiable([
    for (final entry in sorted.take(limit))
      GuestNameSuggestion(
        name: entry.value.$1.name,
        relation: entry.value.$1.relation,
        gift: entry.value.$1.gift,
        eventName: entry.value.$2.name,
      ),
  ]);
}

/// One result of the guest lookup of the event list (S48).
@immutable
final class GuestLookupHit {
  /// Creates the hit.
  const new({required this.guest, required this.event});

  /// The guest that matched.
  final EventGuest guest;

  /// The event they are a guest of.
  final Event event;

  @override
  bool operator ==(Object other) =>
      other is GuestLookupHit && other.guest == guest && other.event == event;

  @override
  int get hashCode => Object.hash(guest, event);

  @override
  String toString() => 'GuestLookupHit()';
}

/// The live guests of every live event whose name contains [query] (without
/// case or diacritics), the latest event first, then by name. Nothing for an
/// empty [query].
List<GuestLookupHit> lookupGuests(LedgerSnapshot snapshot, String query) {
  final needle = _fold(query);
  if (needle.isEmpty) return const [];
  final hits = <(GuestLookupHit, String)>[];
  for (final guest in snapshot.eventGuests) {
    if (guest.deletedAt != null) continue;
    final event = snapshot.event(guest.eventId);
    if (event == null || event.deletedAt != null) continue;
    final name = _fold(guest.name);
    if (name.contains(needle)) {
      hits.add((GuestLookupHit(guest: guest, event: event), name));
    }
  }
  hits.sort((a, b) {
    final starts = b.$1.event.startsOn.compareTo(a.$1.event.startsOn);
    if (starts != 0) return starts;
    final names = a.$2.compareTo(b.$2);
    return names != 0 ? names : a.$1.guest.id.compareTo(b.$1.guest.id);
  });
  return List.unmodifiable([for (final hit in hits) hit.$1]);
}
