import 'package:meta/meta.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';

/// The private funds of one other member as a transfer destination
/// (Story 6.3): known only by the member's membership, never by a fund name
/// or balance.
@immutable
final class PrivateFundTarget {
  /// Creates a target.
  const new({
    required this.membershipId,
    required this.uid,
    this.displayName,
    this.currency,
  });

  /// The member's current membership: the `pf:` alias of the destination.
  final String membershipId;

  /// The member's uid.
  final String uid;

  /// The member's name, user data (never logged), or `null`.
  final String? displayName;

  /// The currency of the member's default receiving fund, or `null` when
  /// not published.
  final String? currency;

  @override
  bool operator ==(Object other) =>
      other is PrivateFundTarget &&
      other.membershipId == membershipId &&
      other.uid == uid &&
      other.displayName == displayName &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(membershipId, uid, displayName, currency);

  // The name is user data: kept out of logs.
  @override
  String toString() => 'PrivateFundTarget($membershipId)';
}

/// The name of the member of every membership of [members] by
/// `membership_id` (`null` for a member without a name), whatever the
/// member's status: their current [HouseholdMember.membershipId] and every
/// [HouseholdMember.pastMembershipIds] (Story 6.6), so a transfer to or
/// from the private fund of a membership that ended still reads "Tài khoản
/// riêng của `tên`" after the member joined again. When two members share an
/// ID, a current membership wins over a past one.
Map<String, String?> fundOwnerNamesOf(Iterable<HouseholdMember> members) => {
  for (final member in members)
    for (final id in member.pastMembershipIds) id: member.displayName,
  for (final member in members) ?member.membershipId: member.displayName,
};

/// The other members whose private funds take a transfer from the
/// signed-in member (membership [ownMembershipId]): `active`, taking
/// private transfers, with a membership other than [ownMembershipId], and
/// owner or editor (a viewer cannot write their private zone, so their
/// device could never pin the transfer). One per member, in the order of
/// [membersForDisplay]. Only the current membership is a destination,
/// never a [HouseholdMember.pastMembershipIds] (Story 6.6).
List<PrivateFundTarget> privateFundTargets(
  Iterable<HouseholdMember> members, {
  required String? ownMembershipId,
}) {
  final seen = <String>{};
  return [
    for (final member in membersForDisplay(members))
      if (member.status == MemberStatus.active &&
          member.role != HouseholdRole.viewer &&
          member.acceptsPrivateTransfers)
        if (member.membershipId case final membershipId?)
          if (membershipId != ownMembershipId && seen.add(membershipId))
            PrivateFundTarget(
              membershipId: membershipId,
              uid: member.uid,
              displayName: member.displayName,
              currency: member.privateReceivingCurrency,
            ),
  ];
}
