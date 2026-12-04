import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/household_exit_gate.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/destination_page.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_account_repository.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_local_data_repository.dart';
import '../../support/fake_members_repository.dart';

/// A household where the test user is the only member.
const String _aloneId = '019a0000-0000-7000-8000-0000000000a1';
const String _aloneName = 'Quỹ du lịch';

Finder _step1() => find.byKey(const ValueKey('delete-account-step-1'));
Finder _step2() => find.byKey(const ValueKey('delete-account-step-2'));
Finder _confirm() => find.byKey(const ValueKey('delete-account-confirm'));
Finder _goOn() => find.byKey(const ValueKey('delete-account-continue'));
Finder _deleteRow() => find.byKey(const ValueKey('settings-delete-account'));
Finder _owner(String householdId) =>
    find.byKey(ValueKey('delete-account-owner-$householdId'));
Finder _inStep(Finder step, Finder finder) =>
    find.descendant(of: step, matching: finder);

/// The app signed in on S34 (or [location]) with the fakes given.
Future<void> _pump(
  WidgetTester tester, {
  FakeAccountRepository? account,
  FakeAuthService? auth,
  FakeHouseholdRepository? households,
  FakeMembersRepository? members,
  MemoryPendingChangesRepository? pending,
  FakeLocalDataRepository? localData,
  String location = '/household/settings',
  Locale locale = fallbackLocale,
  double textScale = 1,
}) => pumpAuthApp(
  tester,
  auth: auth ?? FakeAuthService.signedIn(),
  account: account,
  households: households,
  members: members,
  pendingChanges: pending,
  localData: localData,
  location: location,
  locale: locale,
  textScale: textScale,
);

Future<void> _openStep1(WidgetTester tester) async {
  await tester.ensureVisible(_deleteRow());
  await tester.pumpAndSettle();
  await tester.tap(_deleteRow());
  await tester.pumpAndSettle();
}

Future<void> _toStep2(WidgetTester tester) async {
  await _openStep1(tester);
  await tester.ensureVisible(_goOn());
  await tester.tap(_goOn());
  await tester.pumpAndSettle();
}

Future<void> _tapConfirm(WidgetTester tester) async {
  await tester.ensureVisible(_confirm());
  await tester.tap(_confirm());
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('on a phone, step 1 opens three taps from Home: Hộ › Cài đặt › '
      'Xoá tài khoản', (tester) async {
    await _pump(tester, location: '/home');
    var taps = 0;

    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text(vi.navHousehold),
      ),
    );
    taps++;
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(HubLinkRow),
        matching: find.text(vi.navSettings),
      ),
    );
    taps++;
    await tester.pumpAndSettle();
    await tester.ensureVisible(_deleteRow());
    await tester.pumpAndSettle();
    await tester.tap(_deleteRow());
    taps++;
    await tester.pumpAndSettle();

    expect(taps, 3);
    expect(_step1(), findsOneWidget);
  });

  testWidgets('step 1 says what is deleted, what is kept, the 14 days and to '
      'export first, and offers the new owner of the household the user owns '
      'with others; "Huỷ" is focused first and deletes nothing', (
    tester,
  ) async {
    final account = FakeAccountRepository();
    await _pump(tester, account: account);

    await _openStep1(tester);

    expect(
      _inStep(_step1(), find.text(vi.deleteUserAccountTitle)),
      findsOneWidget,
    );
    final body = [
      vi.deleteUserAccountDeletedBody,
      vi.deleteUserAccountKeptBody,
      vi.deleteHouseholdKeepBody,
    ].join('\n\n');
    expect(_inStep(_step1(), find.text(body)), findsOneWidget);
    expect(body, contains('Quỹ riêng của bạn ở mọi Hộ'));
    expect(body, contains('Thành viên cũ'));
    expect(body, contains('bằng chứng đồng ý'));
    expect(body, contains('14 ngày'));
    expect(body, contains('xuất ra file'));
    expect(_owner(testHouseholdId), findsOneWidget);
    expect(
      _inStep(
        _owner(testHouseholdId),
        find.text(vi.deleteUserAccountOwnerLabel(testHouseholdName)),
      ),
      findsOneWidget,
    );
    expect(
      _inStep(
        _owner(testHouseholdId),
        find.text(vi.deleteUserAccountOwnerAuto),
      ),
      findsOneWidget,
    );
    expect(
      _inStep(_step1(), find.text(vi.deleteUserAccountOwnerRule)),
      findsOneWidget,
    );
    final cancel = tester.widget<TextButton>(
      find.ancestor(
        of: _inStep(_step1(), find.text(vi.commonCancel)),
        matching: find.byType(TextButton),
      ),
    );
    expect(cancel.autofocus, isTrue);

    await tester.tap(_inStep(_step1(), find.text(vi.commonCancel)));
    await tester.pumpAndSettle();
    expect(_step1(), findsNothing);
    expect(_step2(), findsNothing);
    expect(account.calls, isEmpty);
  });

  testWidgets('step 1 names the households deleted with the account; one '
      'without another member needs no new owner', (tester) async {
    final households = FakeHouseholdRepository.owner()
      ..emit([testHousehold(), testHousehold(id: _aloneId, name: _aloneName)]);
    final members = FakeMembersRepository()
      ..membersByHousehold[_aloneId] = const [testOwnerMember];
    await _pump(tester, households: households, members: members);

    await _openStep1(tester);

    expect(
      _inStep(
        _step1(),
        find.textContaining(vi.deleteUserAccountHouseholdsBody(1, _aloneName)),
      ),
      findsOneWidget,
    );
    expect(_owner(testHouseholdId), findsOneWidget);
    expect(_owner(_aloneId), findsNothing);
  });

  testWidgets('while the members load, step 1 waits with "Tiếp tục" off', (
    tester,
  ) async {
    final members = FakeMembersRepository()
      ..membersError = StateError('cannot read');
    await _pump(tester, members: members);

    await tester.ensureVisible(_deleteRow());
    await tester.pumpAndSettle();
    await tester.tap(_deleteRow());
    // The progress ring never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      _inStep(_step1(), find.text(vi.deleteUserAccountLoading)),
      findsOneWidget,
    );
    expect(tester.widget<TextButton>(_goOn()).onPressed, isNull);
  });

  testWidgets('a new owner chosen in step 1 goes to deleteAccount; then the '
      'device is cleared and the app is on S1, without a notice', (
    tester,
  ) async {
    final account = FakeAccountRepository();
    final auth = FakeAuthService.signedIn();
    final localData = FakeLocalDataRepository();
    await _pump(tester, account: account, auth: auth, localData: localData);
    await _openStep1(tester);

    await tester.tap(_owner(testHouseholdId));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lan · ${vi.roleEditor}').last);
    await tester.pumpAndSettle();
    await tester.tap(_goOn());
    await tester.pumpAndSettle();

    expect(_step2(), findsOneWidget);
    expect(
      _inStep(_step2(), find.text(vi.deleteUserAccountFinalTitle)),
      findsOneWidget,
    );
    expect(
      _inStep(_step2(), find.text(vi.deleteUserAccountFinalBody)),
      findsOneWidget,
    );
    expect(
      _inStep(_confirm(), find.text(vi.deleteUserAccountAction)),
      findsOneWidget,
    );

    await _tapConfirm(tester);

    expect(account.calls, [
      {testHouseholdId: 'uid-lan'},
    ]);
    expect(auth.calls.map((call) => call.method), [FakeAuthMethod.signOut]);
    expect(localData.clears, 1);
    expect(_step2(), findsNothing);
    expect(pathOf(tester), AppRoutes.signIn);
    expect(find.byType(HouseholdExitGate), findsOneWidget);
    expect(find.text(vi.householdExitConfirm), findsNothing);
  });

  testWidgets('the chosen owner leaves while step 1 is open: the choice is '
      '"Tự động" again and no owner is sent', (tester) async {
    final account = FakeAccountRepository();
    final members = FakeMembersRepository();
    await _pump(tester, account: account, members: members);
    await _openStep1(tester);
    await tester.tap(_owner(testHouseholdId));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lan · ${vi.roleEditor}').last);
    await tester.pumpAndSettle();

    members.emitMembers([
      for (final member in testMembers)
        if (member.uid == 'uid-lan')
          HouseholdMember(
            uid: member.uid,
            displayName: member.displayName,
            role: member.role,
            status: MemberStatus.left,
          )
        else
          member,
    ]);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.descendant(
        of: _owner(testHouseholdId),
        matching: find.text(vi.deleteUserAccountOwnerAuto),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(_goOn());
    await tester.tap(_goOn());
    await tester.pumpAndSettle();
    await _tapConfirm(tester);

    expect(account.calls, [<String, String>{}]);
  });

  testWidgets('"Tự động" sends no owner', (tester) async {
    final account = FakeAccountRepository();
    await _pump(tester, account: account);

    await _toStep2(tester);
    await _tapConfirm(tester);

    expect(account.calls, [<String, String>{}]);
    expect(pathOf(tester), AppRoutes.signIn);
  });

  testWidgets('changes not synced: step 1 says how many go, step 2 is "Bỏ '
      'thay đổi và xoá tài khoản"', (tester) async {
    await _pump(
      tester,
      pending: MemoryPendingChangesRepository(
        count: 2,
        householdId: testHouseholdId,
      ),
    );

    await _openStep1(tester);
    expect(
      _inStep(
        _step1(),
        find.textContaining(vi.deleteUserAccountPendingBody(2)),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(_goOn());
    await tester.tap(_goOn());
    await tester.pumpAndSettle();

    expect(
      _inStep(_confirm(), find.text(vi.deleteUserAccountDiscardAndDelete)),
      findsOneWidget,
    );
  });

  testWidgets('an old Google sign-in: "Đăng nhập lại và xoá" signs in again '
      'in the tap itself, then deletes', (tester) async {
    final account = FakeAccountRepository();
    final auth = FakeAuthService.signedIn()..lastSignIn = null;
    await _pump(tester, account: account, auth: auth);
    await _toStep2(tester);

    expect(
      _inStep(_step2(), find.textContaining(vi.deleteUserAccountReauthBody)),
      findsOneWidget,
    );
    expect(
      _inStep(_confirm(), find.text(vi.deleteHouseholdReauthAction)),
      findsOneWidget,
    );
    tester.widget<TextButton>(_confirm()).onPressed!();

    // No pump, no await: the call is already made.
    expect(auth.calls.map((c) => c.method), [FakeAuthMethod.reauthGoogle]);
    await tester.pumpAndSettle();
    expect(account.calls, hasLength(1));
    expect(pathOf(tester), AppRoutes.signIn);
  });

  testWidgets('an old email sign-in: a wrong password says so and deletes '
      'nothing; the right one deletes', (tester) async {
    final account = FakeAccountRepository();
    final auth = FakeAuthService.signedIn()
      ..lastSignIn = testNow.subtract(const Duration(minutes: 10))
      ..method = SignInMethod.email
      ..errorFor = ((call) =>
          call.method == FakeAuthMethod.reauthEmail &&
              call.password != 'right-pass'
          ? AuthError.wrongCredentials
          : null);
    await _pump(tester, account: account, auth: auth);
    await _toStep2(tester);
    final password = find.descendant(
      of: find.byKey(const ValueKey('delete-account-password')),
      matching: find.byType(TextField),
    );

    await tester.enterText(password, 'wrong-pass');
    await _tapConfirm(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('delete-account-error')),
        matching: find.text(vi.deleteHouseholdWrongPassword),
      ),
      findsOneWidget,
    );
    expect(account.calls, isEmpty);

    await tester.enterText(password, 'right-pass');
    await _tapConfirm(tester);

    expect(account.calls, hasLength(1));
    expect(pathOf(tester), AppRoutes.signIn);
  });

  testWidgets('the server asks for a recent sign-in: the dialog asks to sign '
      'in again, then deletes', (tester) async {
    final account = FakeAccountRepository()
      ..result = (call) =>
          call == 1 ? const Err(RecentSignInRequiredFailure()) : const Ok(null);
    final auth = FakeAuthService.signedIn();
    await _pump(tester, account: account, auth: auth);
    await _toStep2(tester);

    await _tapConfirm(tester);

    expect(_step2(), findsOneWidget);
    expect(
      _inStep(_confirm(), find.text(vi.deleteHouseholdReauthAction)),
      findsOneWidget,
    );
    expect(auth.calls, isEmpty);

    await _tapConfirm(tester);

    expect(auth.calls.first.method, FakeAuthMethod.reauthGoogle);
    expect(account.calls, hasLength(2));
    expect(pathOf(tester), AppRoutes.signIn);
  });

  testWidgets('offline: "Cần mạng để xoá tài khoản." with "Thử lại", nothing '
      'cleared; "Thử lại" deletes', (tester) async {
    final account = FakeAccountRepository()
      ..result = (call) =>
          call == 1 ? const Err(NetworkRequiredFailure()) : const Ok(null);
    final localData = FakeLocalDataRepository();
    await _pump(tester, account: account, localData: localData);
    await _toStep2(tester);

    await _tapConfirm(tester);

    expect(_step2(), findsNothing);
    expect(find.text(vi.deleteUserAccountNetworkRequired), findsOneWidget);
    expect(localData.clears, 0);
    expect(pathOf(tester), '/household/settings');

    await tester.tap(find.text(vi.authTryAgain));
    await tester.pumpAndSettle();

    expect(account.calls, hasLength(2));
    expect(localData.clears, 1);
    expect(pathOf(tester), AppRoutes.signIn);
  });

  testWidgets('another failure shows its message, without "Thử lại"', (
    tester,
  ) async {
    final account = FakeAccountRepository()
      ..result = (_) => const Err(ConflictFailure());
    await _pump(tester, account: account);
    await _toStep2(tester);

    await _tapConfirm(tester);

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text(vi.authTryAgain), findsNothing);
    expect(pathOf(tester), '/household/settings');
  });

  for (final locale in const [Locale('vi'), Locale('en')]) {
    testWidgets('200% text at 360 in $locale: both steps fit, the owner '
        'choice and the password field included', (tester) async {
      final l10n = locale.languageCode == 'en' ? en : vi;
      final auth = FakeAuthService.signedIn()
        ..lastSignIn = null
        ..method = SignInMethod.email;
      await _pump(
        tester,
        auth: auth,
        locale: locale,
        textScale: 2,
        pending: MemoryPendingChangesRepository(
          count: 2,
          householdId: testHouseholdId,
        ),
      );
      expect(tester.takeException(), isNull);

      await _openStep1(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(_owner(testHouseholdId));
      expect(_owner(testHouseholdId).hitTestable(), findsOneWidget);
      await tester.ensureVisible(_goOn());
      expect(_goOn().hitTestable(), findsOneWidget);
      await tester.tap(_goOn());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('delete-account-password')),
        findsOneWidget,
      );
      await tester.ensureVisible(_confirm());
      expect(_confirm().hitTestable(), findsOneWidget);
      expect(
        _inStep(_confirm(), find.text(l10n.deleteHouseholdReauthAction)),
        findsOneWidget,
      );
    });
  }
}
