import 'package:our_money/domain/household/household.dart';

/// The household the app opens from the user's [memberships]: [preferred]
/// when the user's membership there is `active` (the household S4 just
/// joined or opened), otherwise, among the `active` ones, the newest
/// household (the largest `householdId`; UUID v7 IDs sort by creation
/// time). `null` when no membership is active.
///
/// Story 2.5 replaces the newest household with "the household used last".
String? currentHouseholdIdOf(
  Iterable<HouseholdMembership> memberships, {
  String? preferred,
}) {
  String? newest;
  for (final membership in memberships) {
    if (!membership.isActive) continue;
    final id = membership.householdId;
    if (id == preferred) return id;
    if (newest == null || id.compareTo(newest) > 0) newest = id;
  }
  return newest;
}
