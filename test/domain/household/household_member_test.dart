import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';

HouseholdMember _member(
  String uid,
  HouseholdRole role, {
  String? name,
  MemberStatus status = MemberStatus.active,
}) => HouseholdMember(uid: uid, displayName: name, role: role, status: status);

void main() {
  group('membersForDisplay', () {
    test('keeps only active members', () {
      final list = membersForDisplay([
        _member('a', HouseholdRole.editor, name: 'An'),
        _member(
          'l',
          HouseholdRole.editor,
          name: 'Lan',
          status: MemberStatus.left,
        ),
        _member(
          'r',
          HouseholdRole.viewer,
          name: 'Ri',
          status: MemberStatus.removed,
        ),
      ]);
      expect(list.map((m) => m.uid), ['a']);
    });

    test('owner first, then editors, then viewers, each by name', () {
      final list = membersForDisplay([
        _member('v2', HouseholdRole.viewer, name: 'bình'),
        _member('e1', HouseholdRole.editor, name: 'Lan'),
        _member('v1', HouseholdRole.viewer, name: 'An'),
        _member('o', HouseholdRole.owner, name: 'Zed'),
        _member('e2', HouseholdRole.editor, name: 'hà'),
      ]);
      expect(list.map((m) => m.uid), ['o', 'e2', 'e1', 'v1', 'v2']);
    });

    test('members without a name come last in their role, then by uid', () {
      final list = membersForDisplay([
        _member('e-b', HouseholdRole.editor),
        _member('e-a', HouseholdRole.editor),
        _member('e-named', HouseholdRole.editor, name: 'Lan'),
        _member('same-2', HouseholdRole.viewer, name: 'Mai'),
        _member('same-1', HouseholdRole.viewer, name: 'Mai'),
      ]);
      expect(list.map((m) => m.uid), [
        'e-named',
        'e-a',
        'e-b',
        'same-1',
        'same-2',
      ]);
    });

    test('an empty list stays empty', () {
      expect(membersForDisplay(const []), isEmpty);
    });
  });

  test('a member is equal by value; its log line has no name', () {
    final a = _member('u', HouseholdRole.owner, name: 'Minh');
    expect(a, _member('u', HouseholdRole.owner, name: 'Minh'));
    expect(a, isNot(_member('u', HouseholdRole.owner, name: 'Lan')));
    expect(a.toString(), isNot(contains('Minh')));
  });

  test('past membership IDs are part of equality, empty by default '
      '(Story 6.6)', () {
    HouseholdMember withPast(List<String> past) => HouseholdMember(
      uid: 'u',
      role: HouseholdRole.editor,
      status: MemberStatus.active,
      membershipId: 'm3',
      pastMembershipIds: past,
    );
    expect(_member('u', HouseholdRole.editor).pastMembershipIds, isEmpty);
    expect(withPast(['m1', 'm2']), withPast(['m1', 'm2']));
    expect(withPast(['m1', 'm2']).hashCode, withPast(['m1', 'm2']).hashCode);
    expect(withPast(['m1', 'm2']), isNot(withPast(['m2', 'm1'])));
    expect(withPast(['m1']), isNot(withPast(const [])));
    expect(withPast(['m1']).toString(), isNot(contains('m1')));
  });
}
