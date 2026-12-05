import 'package:meta/meta.dart';
import 'package:our_money/domain/household/household.dart';

/// One member of a household as the members list shows it: from
/// `households/{hid}/members/{uid}`.
@immutable
final class HouseholdMember {
  /// Creates a member.
  const new({
    required this.uid,
    required this.role,
    required this.status,
    this.displayName,
    this.membershipId,
    this.acceptsPrivateTransfers = false,
    this.privateReceivingCurrency,
  });

  /// The member's uid.
  final String uid;

  /// The name the member chose, user data (never logged or reported), or
  /// `null` when they have not set one.
  final String? displayName;

  /// The member's role.
  final HouseholdRole role;

  /// Whether the membership is current.
  final MemberStatus status;

  /// The ID of the member's current membership (`membership_id`, AD-3): its
  /// private zone and its `pf:` alias; `null` when the document has none.
  final String? membershipId;

  /// Whether the member takes transfers into their private funds
  /// (`accepts_private_transfers`, Story 6.1): `true` while they have a
  /// default receiving fund.
  final bool acceptsPrivateTransfers;

  /// The ISO 4217 code of the member's default receiving fund
  /// (`private_receiving_currency`, Story 6.1), or `null`.
  final String? privateReceivingCurrency;

  @override
  bool operator ==(Object other) =>
      other is HouseholdMember &&
      other.uid == uid &&
      other.displayName == displayName &&
      other.role == role &&
      other.status == status &&
      other.membershipId == membershipId &&
      other.acceptsPrivateTransfers == acceptsPrivateTransfers &&
      other.privateReceivingCurrency == privateReceivingCurrency;

  @override
  int get hashCode => Object.hash(
    uid,
    displayName,
    role,
    status,
    membershipId,
    acceptsPrivateTransfers,
    privateReceivingCurrency,
  );

  // The name is user data: kept out of logs.
  @override
  String toString() =>
      'HouseholdMember($uid, ${role.wireName}, ${status.wireName})';
}

/// The members of [members] the list shows: only `active` ones, the owner
/// first, then editors, then viewers; within a role by name (ignoring
/// case), members without a name last, then by uid.
List<HouseholdMember> membersForDisplay(Iterable<HouseholdMember> members) =>
    [
      for (final member in members)
        if (member.status == MemberStatus.active) member,
    ]..sort((a, b) {
      final byRole = a.role.index.compareTo(b.role.index);
      if (byRole != 0) return byRole;
      final nameA = a.displayName?.toLowerCase();
      final nameB = b.displayName?.toLowerCase();
      if (nameA != nameB) {
        if (nameA == null) return 1;
        if (nameB == null) return -1;
        final byName = nameA.compareTo(nameB);
        if (byName != 0) return byName;
      }
      return a.uid.compareTo(b.uid);
    });
