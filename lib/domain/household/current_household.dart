import 'package:our_money/domain/household/household.dart';

/// The household the app opens from the user's [memberships], looking only
/// at the `active` ones, in this order:
///
/// 1. [preferred], the household of this session (chosen in S9, created in
///    S3 or joined or opened in S4);
/// 2. [lastUsed], the household used last (`users/{uid}.last_household_id`),
///    read once when the session starts;
/// 3. the newest household (the largest `householdId`; UUID v7 IDs sort by
///    creation time).
///
/// A [preferred] or [lastUsed] household where the membership is not
/// `active` (or that is not a membership at all) is skipped. `null` when no
/// membership is active.
String? currentHouseholdIdOf(
  Iterable<HouseholdMembership> memberships, {
  String? preferred,
  String? lastUsed,
}) {
  String? newest;
  var lastUsedActive = false;
  for (final membership in memberships) {
    if (!membership.isActive) continue;
    final id = membership.householdId;
    if (id == preferred) return id;
    if (id == lastUsed) lastUsedActive = true;
    if (newest == null || id.compareTo(newest) > 0) newest = id;
  }
  return lastUsedActive ? lastUsed : newest;
}
