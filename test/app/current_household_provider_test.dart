import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/auth/auth_user.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_household_repository.dart';

const String _olderId = testHouseholdId;
const String _newerId = '019b0000-0000-7000-8000-000000000001';

void main() {
  test('the preferred household starts again from null when the signed-in '
      'user changes', () async {
    final auth = FakeAuthService.signedIn(const AuthUser(uid: 'user-a'));
    // Every user of the fake is active in both households.
    final households = FakeHouseholdRepository.loading()
      ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Nhà mới')]);
    final container = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(auth),
        householdRepositoryProvider.overrideWithValue(households),
      ],
    );
    addTearDown(container.dispose);
    container.listen(currentHouseholdIdProvider, (_, _) {});
    await pumpEventQueue();
    expect(container.read(currentHouseholdIdProvider).value, _newerId);

    // User A opens the older household (as S4 does).
    container.read(preferredHouseholdIdProvider.notifier).set(_olderId);
    await pumpEventQueue();
    expect(container.read(currentHouseholdIdProvider).value, _olderId);

    // User B signs in: the newest household again, not A's choice.
    auth.emit(const AuthUser(uid: 'user-b'));
    await pumpEventQueue();

    expect(container.read(preferredHouseholdIdProvider), isNull);
    expect(container.read(currentHouseholdIdProvider).value, _newerId);
  });
}
