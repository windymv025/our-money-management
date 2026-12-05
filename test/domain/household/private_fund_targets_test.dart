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
  List<String> past = const [],
}) => HouseholdMember(
  uid: uid,
  displayName: name,
  role: role,
  status: status,
  membershipId: membershipId ?? 'm-$uid',
  acceptsPrivateTransfers: accepts,
  privateReceivingCurrency: currency,
  pastMembershipIds: past,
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

  test('never a past membership nor a member who left or was removed '
      '(Story 6.6)', () {
    final targets = privateFundTargets([
      _member('minh', name: 'Minh', role: HouseholdRole.owner),
      _member('lan', name: 'Lan', membershipId: 'm-lan-2', past: ['m-lan']),
      _member('hung', name: 'Hùng', status: MemberStatus.left),
      _member('mai', name: 'Mai', status: MemberStatus.removed),
    ], ownMembershipId: 'm-minh');
    expect(targets.map((target) => target.membershipId), ['m-lan-2']);
  });

  group('fundOwnerNamesOf (Story 6.6)', () {
    test('maps the current and every past membership to the name, whatever '
        'the status', () {
      expect(
        fundOwnerNamesOf([
          _member('minh', name: 'Minh', role: HouseholdRole.owner),
          _member('lan', name: 'Lan', membershipId: 'm3', past: ['m1', 'm2']),
          _member('hung', name: 'Hùng', status: MemberStatus.left),
          _member(
            'mai',
            name: 'Thành viên cũ',
            status: MemberStatus.left,
            past: ['m-mai-0'],
          ),
          _member('bin', status: MemberStatus.removed),
        ]),
        {
          'm-minh': 'Minh',
          'm3': 'Lan',
          'm1': 'Lan',
          'm2': 'Lan',
          'm-hung': 'Hùng',
          'm-mai': 'Thành viên cũ',
          'm-mai-0': 'Thành viên cũ',
          'm-bin': null,
        },
      );
    });

    test('a current membership wins over a past one with the same ID', () {
      final names = fundOwnerNamesOf([
        _member('lan', name: 'Lan', membershipId: 'm2', past: ['m1']),
        _member('an', name: 'An', membershipId: 'm1'),
      ]);
      expect(names, {'m1': 'An', 'm2': 'Lan'});
      final reversed = fundOwnerNamesOf([
        _member('an', name: 'An', membershipId: 'm1'),
        _member('lan', name: 'Lan', membershipId: 'm2', past: ['m1']),
      ]);
      expect(reversed, {'m1': 'An', 'm2': 'Lan'});
    });

    test('leaves out a member without any membership', () {
      const noMembership = HouseholdMember(
        uid: 'x',
        displayName: 'X',
        role: HouseholdRole.editor,
        status: MemberStatus.active,
      );
      expect(fundOwnerNamesOf([noMembership]), isEmpty);
      expect(fundOwnerNamesOf(const []), isEmpty);
    });
  });
}
