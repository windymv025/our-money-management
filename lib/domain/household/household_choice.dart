import 'package:meta/meta.dart';
import 'package:our_money/domain/household/household.dart';

/// One household of the household list (S9): its ID, its name, the
/// signed-in user's role in it, and whether the app shows it now.
@immutable
final class HouseholdChoice {
  /// Creates a choice.
  const new({
    required this.id,
    required this.name,
    required this.role,
    required this.isCurrent,
  });

  /// The household (`hid`).
  final String id;

  /// The name, user data (never logged or reported, AD-15).
  final String name;

  /// The user's role in the household.
  final HouseholdRole role;

  /// Whether this is the household the app shows now.
  final bool isCurrent;

  @override
  bool operator ==(Object other) =>
      other is HouseholdChoice &&
      other.id == id &&
      other.name == name &&
      other.role == role &&
      other.isCurrent == isCurrent;

  @override
  int get hashCode => Object.hash(id, name, role, isCurrent);

  // The name is user data: kept out of logs.
  @override
  String toString() =>
      'HouseholdChoice($id, ${role.wireName}${isCurrent ? ', current' : ''})';
}

/// The households S9 lists: one [HouseholdChoice] per `active` membership
/// of [memberships] whose household in [households] (by ID) is not `null`
/// (a household that is deleted, cannot be read or is missing from the map
/// is left out), with the name and role of that [CurrentHousehold];
/// [currentId] is marked current.
///
/// Sorted by name, ignoring case, then by ID.
List<HouseholdChoice> householdChoicesOf({
  required Iterable<HouseholdMembership> memberships,
  required Map<String, CurrentHousehold?> households,
  required String? currentId,
}) {
  final seen = <String>{};
  final choices = <HouseholdChoice>[
    for (final membership in memberships)
      if (membership.isActive && seen.add(membership.householdId))
        if (households[membership.householdId] case final household?)
          HouseholdChoice(
            id: membership.householdId,
            name: household.name,
            role: household.role,
            isCurrent: membership.householdId == currentId,
          ),
  ];
  return choices..sort((a, b) {
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0 ? byName : a.id.compareTo(b.id);
  });
}
