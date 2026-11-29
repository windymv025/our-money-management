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

  @override
  bool operator ==(Object other) =>
      other is HouseholdMember &&
      other.uid == uid &&
      other.displayName == displayName &&
      other.role == role &&
      other.status == status;

  @override
  int get hashCode => Object.hash(uid, displayName, role, status);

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
