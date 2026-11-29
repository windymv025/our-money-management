import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_choice.dart';

const String _lanId = '019a0000-0000-7000-8000-000000000001';
const String _minhId = '019b0000-0000-7000-8000-000000000001';
const String _otherId = '019c0000-0000-7000-8000-000000000001';

HouseholdMembership _membership(
  String householdId, {
  HouseholdRole role = HouseholdRole.owner,
  MemberStatus status = MemberStatus.active,
}) => HouseholdMembership(
  householdId: householdId,
  uid: 'u1',
  role: role,
  status: status,
  membershipId: 'm-$householdId',
);

CurrentHousehold _household(String id, String name, HouseholdRole role) =>
    CurrentHousehold(id: id, name: name, role: role);

void main() {
  test('lists every active household by name, with the role and the '
      'current one marked', () {
    final choices = householdChoicesOf(
      memberships: [_membership(_minhId), _membership(_lanId)],
      households: {
        _minhId: _household(_minhId, 'Nhà Minh', HouseholdRole.owner),
        _lanId: _household(_lanId, 'Nhà Lan', HouseholdRole.viewer),
      },
      currentId: _minhId,
    );

    expect(choices, const [
      HouseholdChoice(
        id: _lanId,
        name: 'Nhà Lan',
        role: HouseholdRole.viewer,
        isCurrent: false,
      ),
      HouseholdChoice(
        id: _minhId,
        name: 'Nhà Minh',
        role: HouseholdRole.owner,
        isCurrent: true,
      ),
    ]);
  });

  test('sorts by name ignoring case, then by ID', () {
    final choices = householdChoicesOf(
      memberships: [
        _membership(_otherId),
        _membership(_minhId),
        _membership(_lanId),
      ],
      households: {
        _otherId: _household(_otherId, 'nhà B', HouseholdRole.editor),
        _minhId: _household(_minhId, 'Nhà A', HouseholdRole.owner),
        _lanId: _household(_lanId, 'nhà a', HouseholdRole.viewer),
      },
      currentId: null,
    );

    expect(choices.map((c) => c.id), [_lanId, _minhId, _otherId]);
    expect(choices.where((c) => c.isCurrent), isEmpty);
  });

  test('leaves out memberships that ended and households that are null or '
      'missing', () {
    final choices = householdChoicesOf(
      memberships: [
        _membership(_minhId),
        _membership(_lanId, status: MemberStatus.left),
        _membership(_otherId),
        _membership('019d0000-0000-7000-8000-000000000001'),
      ],
      households: {
        _minhId: _household(_minhId, 'Nhà Minh', HouseholdRole.owner),
        _lanId: _household(_lanId, 'Nhà Lan', HouseholdRole.viewer),
        _otherId: null,
      },
      currentId: _minhId,
    );

    expect(choices.map((c) => c.id), [_minhId]);
  });

  test('the role comes from the household as read, not the membership', () {
    final choices = householdChoicesOf(
      memberships: [_membership(_minhId)],
      households: {
        _minhId: _household(_minhId, 'Nhà Minh', HouseholdRole.editor),
      },
      currentId: _minhId,
    );

    expect(choices.single.role, HouseholdRole.editor);
  });

  test('no membership gives an empty list', () {
    expect(
      householdChoicesOf(
        memberships: const [],
        households: const {},
        currentId: null,
      ),
      isEmpty,
    );
  });

  test('keeps the household name out of toString', () {
    const choice = HouseholdChoice(
      id: _minhId,
      name: 'Nhà Minh',
      role: HouseholdRole.owner,
      isCurrent: true,
    );
    expect('$choice', 'HouseholdChoice($_minhId, owner, current)');
    expect('$choice', isNot(contains('Minh')));
    expect(
      choice,
      const HouseholdChoice(
        id: _minhId,
        name: 'Nhà Minh',
        role: HouseholdRole.owner,
        isCurrent: true,
      ),
    );
    expect(choice.hashCode, isNot(0));
  });
}
