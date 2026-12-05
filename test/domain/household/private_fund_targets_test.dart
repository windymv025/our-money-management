import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/private_fund_targets.dart';

HouseholdMember _member(
  String uid, {
  String? name,
  HouseholdRole role = HouseholdRole.editor,
  MemberStatus status = MemberStatus.active,
  String? membershipId,
  bool accepts = true,
  String? currency,
}) => HouseholdMember(
  uid: uid,
  displayName: name,
  role: role,
  status: status,
  membershipId: membershipId ?? 'm-$uid',
  acceptsPrivateTransfers: accepts,
  privateReceivingCurrency: currency,
);

void main() {
  test('the other active owners and editors who take private transfers, in '
      'the order of the members list (Story 6.3)', () {
    final targets = privateFundTargets([
      _member('minh', name: 'Minh', role: HouseholdRole.owner),
      _member('lan', name: 'Lan', currency: 'VND'),
      _member('an', name: 'An'),
      _member('bin', name: 'Bin', accepts: false),
      _member('hung', name: 'Hùng', status: MemberStatus.left),
      _member('viewer', role: HouseholdRole.viewer),
    ], ownMembershipId: 'm-minh');

    expect(targets, const [
      PrivateFundTarget(membershipId: 'm-an', uid: 'an', displayName: 'An'),
      PrivateFundTarget(
        membershipId: 'm-lan',
        uid: 'lan',
        displayName: 'Lan',
        currency: 'VND',
      ),
    ]);
  });

  test('leaves out a member without a membership, and the signed-in one', () {
    const noMembership = HouseholdMember(
      uid: 'x',
      role: HouseholdRole.editor,
      status: MemberStatus.active,
      acceptsPrivateTransfers: true,
    );
    expect(
      privateFundTargets([
        noMembership,
        _member('lan', name: 'Lan'),
      ], ownMembershipId: 'm-lan'),
      isEmpty,
    );
    expect(
      privateFundTargets([_member('lan')], ownMembershipId: null),
      hasLength(1),
    );
  });
}
