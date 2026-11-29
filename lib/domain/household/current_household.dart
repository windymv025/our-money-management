import 'package:our_money/domain/household/household.dart';

/// The household the app opens from the user's [memberships]: among the
/// `active` ones, the newest household (the largest `householdId`; UUID v7
/// IDs sort by creation time). `null` when no membership is active.
///
/// Story 2.5 replaces this with "the household used last".
String? currentHouseholdIdOf(Iterable<HouseholdMembership> memberships) {
  String? newest;
  for (final membership in memberships) {
    if (!membership.isActive) continue;
    final id = membership.householdId;
    if (newest == null || id.compareTo(newest) > 0) newest = id;
  }
  return newest;
}
