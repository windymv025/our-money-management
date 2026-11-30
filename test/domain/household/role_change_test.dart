import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/role_change.dart';

CurrentHousehold _household({
  String id = 'h1',
  String name = 'Nhà Minh',
  HouseholdRole role = HouseholdRole.editor,
  bool writeLocked = false,
  int periodStartDay = 1,
}) => CurrentHousehold(
  id: id,
  name: name,
  role: role,
  writeLocked: writeLocked,
  periodStartDay: periodStartDay,
);

void main() {
  group('roleChangeOf', () {
    test('the same household with another role: the new role', () {
      expect(
        roleChangeOf(_household(), _household(role: HouseholdRole.viewer)),
        HouseholdRole.viewer,
      );
      expect(
        roleChangeOf(_household(role: HouseholdRole.owner), _household()),
        HouseholdRole.editor,
      );
      expect(
        roleChangeOf(_household(), _household(role: HouseholdRole.owner)),
        HouseholdRole.owner,
      );
    });

    test('a role change with a new name too still counts', () {
      expect(
        roleChangeOf(
          _household(),
          _household(name: 'Nhà mới', role: HouseholdRole.viewer),
        ),
        HouseholdRole.viewer,
      );
    });

    test('another household, even with another role: nothing', () {
      expect(
        roleChangeOf(
          _household(),
          _household(id: 'h2', role: HouseholdRole.viewer),
        ),
        isNull,
      );
    });

    test('no household or one that loads (null) on either side: nothing', () {
      expect(roleChangeOf(null, _household()), isNull);
      expect(roleChangeOf(_household(), null), isNull);
      expect(roleChangeOf(null, null), isNull);
    });

    test('the same role: nothing', () {
      expect(roleChangeOf(_household(), _household()), isNull);
    });

    test('only write_locked, the name or the settings change: nothing', () {
      expect(roleChangeOf(_household(), _household(writeLocked: true)), isNull);
      expect(roleChangeOf(_household(), _household(name: 'Nhà mới')), isNull);
      expect(roleChangeOf(_household(), _household(periodStartDay: 5)), isNull);
    });
  });
}
