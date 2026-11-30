import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/household/join_household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/home_screen_hint/home_screen_hint_sheet.dart';
import 'package:our_money/presentation/household/create_household_screen.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/household/join_household_screen.dart';
import 'package:our_money/presentation/shell/app_shell.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_home_screen_hint_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/offline_command_repositories.dart';

/// Operating systems with their own goldens, as for the other goldens: run
/// `flutter test --update-goldens` on both (Linux in WSL on Windows) after
/// an intended UI change.
const Set<String> goldenPlatforms = {'linux', 'windows'};

const String _link = '/join/$testInviteCode';

/// A household of the user newer than [testInviteHouseholdId].
const String _newerHouseholdId = '019b0000-0000-7000-8000-000000000001';

final Finder _codeField = find.byKey(joinCodeFieldKey);

FilledButton _primary(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton));

/// Pumps the app signed in and consented at [location] (by default the
/// invite link), with [households] (by default none).
Future<FakeHouseholdRepository> _pumpS4(
  WidgetTester tester, {
  FakeHouseholdRepository? households,
  String location = _link,
  Locale locale = const Locale('vi'),
  double textScale = 1,
  FakeHomeScreenHintService? homeScreenHint,
}) async {
  final repository = households ?? FakeHouseholdRepository.none();
  await pumpAuthApp(
    tester,
    auth: FakeAuthService.signedIn(),
    households: repository,
    location: location,
    locale: locale,
    textScale: textScale,
    homeScreenHint: homeScreenHint,
  );
  return repository;
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(OurMoneyApp)));

String? _pending(WidgetTester tester) =>
    _container(tester).read(pendingInviteCodeProvider);

String _fieldText(WidgetTester tester) =>
    tester.widget<TextFormField>(_codeField).controller!.text;

/// Answers every check and join of [households] with [failure].
void _failWith(FakeHouseholdRepository households, Failure failure) =>
    households.inviteResultFor = (_, {required join}) => Err(failure);

void _expectHomeOf(
  WidgetTester tester,
  AppLocalizations l10n, {
  required String name,
  required HouseholdRole role,
}) {
  expect(pathOf(tester), AppRoutes.home);
  expect(
    find.descendant(
      of: find.byType(HouseholdSwitcher),
      matching: find.text(name),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: find.byType(RoleChip),
      matching: find.text(roleLabel(l10n, role)),
    ),
    findsOneWidget,
  );
}

void main() {
  late AppLocalizations l10n;
  late AppLocalizations l10nEn;

  setUpAll(() async {
    l10n = await vi();
    l10nEn = await en();
  });

  String invitedText(AppLocalizations l10n) =>
      l10n.joinInvited(testInviteHouseholdName, l10n.roleEditor);

  group('the invite link', () {
    testWidgets('signed out: S1, then S2, then S4 with the same code, checked '
        'once', (tester) async {
      final auth = FakeAuthService.signedOut();
      final households = FakeHouseholdRepository.none();
      await pumpAuthApp(
        tester,
        auth: auth,
        consent: FakeConsentRepository.none(),
        households: households,
        location: _link,
      );

      expect(pathOf(tester), AppRoutes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(_pending(tester), testInviteCode);

      auth.emit(testUser);
      await tester.pumpAndSettle();
      expect(pathOf(tester), AppRoutes.consent);
      expect(find.byType(ConsentScreen), findsOneWidget);

      await tapText(tester, l10n.consentAgree);

      expect(pathOf(tester), _link);
      expect(find.byType(JoinHouseholdScreen), findsOneWidget);
      expect(find.byType(CreateHouseholdScreen), findsNothing);
      expect(find.byType(AppShell), findsNothing);
      expect(households.inviteCalls, [(code: testInviteCode, join: false)]);
      expect(find.text(invitedText(l10n)), findsOneWidget);
      expect(find.text(l10n.joinAction), findsOneWidget);
      expect(_pending(tester), testInviteCode);
    });

    testWidgets('signed in without a household: S4, not S3', (tester) async {
      final households = await _pumpS4(tester);

      expect(pathOf(tester), _link);
      expect(find.byType(JoinHouseholdScreen), findsOneWidget);
      expect(find.byType(AuthPage), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(households.inviteCalls, hasLength(1));
      expect(find.text(l10n.joinCreateHousehold), findsOneWidget);
    });

    testWidgets('signed in with a household: S4, not Home', (tester) async {
      await _pumpS4(tester, households: FakeHouseholdRepository.owner());

      expect(pathOf(tester), _link);
      expect(find.text(invitedText(l10n)), findsOneWidget);
      expect(find.text(l10n.commonCancel), findsOneWidget);
    });

    testWidgets('while the households load, S4 stays', (tester) async {
      await _pumpS4(tester, households: FakeHouseholdRepository.loading());

      expect(pathOf(tester), _link);
      expect(find.text(invitedText(l10n)), findsOneWidget);
    });

    for (final (name, households) in [
      ('load', FakeHouseholdRepository.loading),
      (
        'cannot be read',
        () =>
            FakeHouseholdRepository.loading()
              ..emitError(StateError('read failed')),
      ),
    ]) {
      testWidgets('while the households $name, the way out is "Huỷ" and '
          'never leads to S3', (tester) async {
        await _pumpS4(tester, households: households());

        expect(find.text(l10n.commonCancel), findsOneWidget);
        expect(find.text(l10n.joinCreateHousehold), findsNothing);

        await tapText(tester, l10n.commonCancel);

        expect(_pending(tester), isNull);
        expect(find.byType(CreateHouseholdScreen), findsNothing);
        expect(pathOf(tester), AppRoutes.splash);
      });
    }

    testWidgets('a grouped or lower-case code in the link works too', (
      tester,
    ) async {
      final households = await _pumpS4(
        tester,
        location: '/join/${formatInviteCode(testInviteCode).toLowerCase()}',
      );

      expect(households.inviteCalls.single.code, testInviteCode);
    });
  });

  group('joining', () {
    testWidgets('"Vào Hộ" joins and opens Home of that household, even with '
        'a newer household; S5 shows once', (tester) async {
      final hint = FakeHomeScreenHintService();
      final households = await _pumpS4(
        tester,
        households: FakeHouseholdRepository.owner(
          testHousehold(id: _newerHouseholdId),
        ),
        homeScreenHint: hint,
      );

      await tapText(tester, l10n.joinAction);

      expect(households.inviteCalls.last, (code: testInviteCode, join: true));
      _expectHomeOf(
        tester,
        l10n,
        name: testInviteHouseholdName,
        role: HouseholdRole.editor,
      );
      expect(find.byType(HomeScreenHintSheet), findsOneWidget);
      expect(hint.marks, 1);
      expect(_pending(tester), isNull);
      expect(
        _container(tester).read(currentHouseholdIdProvider).value,
        testInviteHouseholdId,
      );
    });

    testWidgets('waits for the new membership before opening Home, never '
        'S3', (tester) async {
      final households = FakeHouseholdRepository.none()..emitOnJoin = false;
      await _pumpS4(tester, households: households);

      await tester.tap(find.text(l10n.joinAction));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // The server answered, but the membership is not on the device yet.
      expect(pathOf(tester), _link);
      expect(find.byType(CreateHouseholdScreen), findsNothing);
      expect(_primary(tester).onPressed, isNull);
      expect(
        find.descendant(
          of: find.byType(FilledButton),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(_pending(tester), isNull);

      households.emit([
        testHousehold(
          id: testInviteHouseholdId,
          name: testInviteHouseholdName,
          role: HouseholdRole.editor,
        ),
      ]);
      await tester.pumpAndSettle();

      _expectHomeOf(
        tester,
        l10n,
        name: testInviteHouseholdName,
        role: HouseholdRole.editor,
      );
    });

    testWidgets('a viewer invite gives the viewer chip', (tester) async {
      final households = FakeHouseholdRepository.none()
        ..inviteResultFor = (_, {required join}) => Ok(
          testJoinAnswer(
            join ? JoinStatus.joined : JoinStatus.invited,
            role: HouseholdRole.viewer,
          ),
        );
      await _pumpS4(tester, households: households);

      expect(
        find.text(l10n.joinInvited(testInviteHouseholdName, l10n.roleViewer)),
        findsOneWidget,
      );
      await tapText(tester, l10n.joinAction);

      _expectHomeOf(
        tester,
        l10n,
        name: testInviteHouseholdName,
        role: HouseholdRole.viewer,
      );
    });

    testWidgets('already a member: "Bạn đã ở trong Hộ", and "Mở Hộ" opens '
        'it without joining', (tester) async {
      final households =
          FakeHouseholdRepository.owner(
              testHousehold(id: _newerHouseholdId, name: 'Nhà mới'),
            )
            ..emit([
              testHousehold(),
              testHousehold(id: _newerHouseholdId, name: 'Nhà mới'),
            ])
            ..inviteResultFor = (_, {required join}) => Ok(
              testJoinAnswer(
                JoinStatus.alreadyMember,
                householdId: testHouseholdId,
                householdName: testHouseholdName,
                role: HouseholdRole.owner,
              ),
            );
      await _pumpS4(tester, households: households);

      expect(
        find.text(l10n.joinAlreadyMember(testHouseholdName)),
        findsOneWidget,
      );
      expect(find.text(l10n.joinAction), findsNothing);
      await tapText(tester, l10n.joinOpenHousehold);

      expect(households.inviteCalls, [(code: testInviteCode, join: false)]);
      _expectHomeOf(
        tester,
        l10n,
        name: testHouseholdName,
        role: HouseholdRole.owner,
      );
      expect(_pending(tester), isNull);
    });

    testWidgets('joining that answers already a member shows "Mở Hộ"', (
      tester,
    ) async {
      final households = FakeHouseholdRepository.owner()
        ..inviteResultFor = (_, {required join}) => Ok(
          join
              ? testJoinAnswer(
                  JoinStatus.alreadyMember,
                  householdId: testHouseholdId,
                  householdName: testHouseholdName,
                )
              : testJoinAnswer(JoinStatus.invited),
        );
      await _pumpS4(tester, households: households);

      await tapText(tester, l10n.joinAction);

      expect(pathOf(tester), _link);
      expect(
        find.text(l10n.joinAlreadyMember(testHouseholdName)),
        findsOneWidget,
      );
      await tapText(tester, l10n.joinOpenHousehold);
      expect(pathOf(tester), AppRoutes.home);
    });
  });

  group('an invite that cannot be used', () {
    for (final (failure, message) in [
      (
        const InviteExpiredFailure(),
        (AppLocalizations l) => l.failureInviteExpired,
      ),
      (const InviteUsedFailure(), (AppLocalizations l) => l.failureInviteUsed),
      (
        const InviteRevokedFailure(),
        (AppLocalizations l) => l.failureInviteRevoked,
      ),
    ]) {
      testWidgets('${failure.name} on the check: the reason, "Hỏi Chủ hộ…" and '
          'the code field', (tester) async {
        final households = FakeHouseholdRepository.none();
        _failWith(households, failure);
        await _pumpS4(tester, households: households);

        expect(find.text(message(l10n)), findsOneWidget);
        expect(find.text(l10n.joinAskOwner), findsOneWidget);
        expect(find.text(l10n.authTryAgain), findsNothing);
        expect(_codeField, findsOneWidget);
        expect(find.text(l10n.joinContinue), findsOneWidget);
        expect(pathOf(tester), _link);
      });

      testWidgets('${failure.name} on joining: back to the code field', (
        tester,
      ) async {
        final households = FakeHouseholdRepository.none()
          ..inviteResultFor = (_, {required join}) =>
              join ? Err(failure) : Ok(testJoinAnswer(JoinStatus.invited));
        await _pumpS4(tester, households: households);

        await tapText(tester, l10n.joinAction);

        expect(find.text(message(l10n)), findsOneWidget);
        expect(find.text(l10n.joinAskOwner), findsOneWidget);
        expect(_codeField, findsOneWidget);
        expect(households.households, isEmpty);
      });
    }

    testWidgets('another code can be checked from the code field', (
      tester,
    ) async {
      const other = '23456789ABCDEFGHJKMNPQRSTVWX';
      final households = FakeHouseholdRepository.none()
        ..inviteResultFor = (code, {required join}) => code == other
            ? Ok(testJoinAnswer(JoinStatus.invited))
            : const Err(InviteRevokedFailure());
      await _pumpS4(tester, households: households);

      await tester.enterText(_codeField, formatInviteCode(other));
      await tapText(tester, l10n.joinContinue);

      expect(households.inviteCalls.last, (code: other, join: false));
      expect(find.text(invitedText(l10n)), findsOneWidget);
      expect(find.text(l10n.failureInviteRevoked), findsNothing);
    });
  });

  group('a wrong code', () {
    testWidgets('the server does not know it: the error under the field, '
        'typing again is possible', (tester) async {
      final households = FakeHouseholdRepository.none();
      _failWith(households, const NotFoundFailure());
      await _pumpS4(tester, households: households);

      expect(
        find.ancestor(
          of: find.text(l10n.joinCodeWrong),
          matching: find.byType(FieldError),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _codeField,
          matching: find.text(l10n.joinCodeWrong),
        ),
        findsOneWidget,
      );
      expect(tester.widget<TextFormField>(_codeField).enabled, isTrue);
      expect(_primary(tester).onPressed, isNotNull);
    });

    testWidgets('a code that cannot be one is refused without a call', (
      tester,
    ) async {
      final households = await _pumpS4(tester, location: AppRoutes.join);

      for (final typed in [
        '',
        'ABCD-1234',
        'U${testInviteCode.substring(1)}',
      ]) {
        await tester.enterText(_codeField, typed);
        await tapText(tester, l10n.joinContinue);
        expect(find.text(l10n.joinCodeWrong), findsOneWidget, reason: typed);
      }
      expect(households.inviteCalls, isEmpty);
    });

    testWidgets('a pasted link and a grouped lower-case code are read', (
      tester,
    ) async {
      final households = await _pumpS4(tester, location: AppRoutes.join);

      await tester.enterText(
        _codeField,
        'https://ourmoney.example/join/$testInviteCode',
      );
      await tapText(tester, l10n.joinContinue);
      expect(households.inviteCalls.single.code, testInviteCode);

      await tapText(tester, l10n.joinUseAnotherCode);
      await tester.enterText(
        _codeField,
        formatInviteCode(testInviteCode).toLowerCase(),
      );
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pumpAndSettle();
      expect(households.inviteCalls, hasLength(2));
      expect(households.inviteCalls.last.code, testInviteCode);
    });

    testWidgets('too many attempts: the block message', (tester) async {
      final households = FakeHouseholdRepository.none();
      _failWith(households, const TooManyAttemptsFailure());
      await _pumpS4(tester, households: households);

      expect(find.text(l10n.failureTooManyAttempts), findsOneWidget);
      expect(find.text(l10n.authTryAgain), findsNothing);
      expect(find.text(l10n.joinAskOwner), findsNothing);
      expect(_codeField, findsOneWidget);
    });
  });

  group('offline', () {
    testWidgets('checking: "Cần mạng để nhận Lời mời", "Thử lại" checks '
        'again; the pending code stays', (tester) async {
      var online = false;
      final households = FakeHouseholdRepository.none()
        ..inviteResultFor = (_, {required join}) => online
            ? Ok(testJoinAnswer(JoinStatus.invited))
            : const Err(NetworkRequiredFailure());
      await _pumpS4(tester, households: households);

      expect(find.text(l10n.joinNetworkRequired), findsOneWidget);
      expect(find.text(l10n.authTryAgain), findsOneWidget);
      expect(_pending(tester), testInviteCode);

      online = true;
      await tapText(tester, l10n.authTryAgain);

      expect(households.inviteCalls, [
        (code: testInviteCode, join: false),
        (code: testInviteCode, join: false),
      ]);
      expect(find.text(invitedText(l10n)), findsOneWidget);
      expect(find.text(l10n.joinNetworkRequired), findsNothing);
    });

    testWidgets('joining: the invite stays, "Thử lại" joins again', (
      tester,
    ) async {
      var online = false;
      final households = FakeHouseholdRepository.none()
        ..inviteResultFor = (_, {required join}) => !join
            ? Ok(testJoinAnswer(JoinStatus.invited))
            : online
            ? Ok(testJoinAnswer(JoinStatus.joined))
            : const Err(NetworkRequiredFailure());
      await _pumpS4(tester, households: households);

      await tapText(tester, l10n.joinAction);

      expect(find.text(l10n.joinNetworkRequired), findsOneWidget);
      expect(find.text(invitedText(l10n)), findsOneWidget);
      expect(_pending(tester), testInviteCode);
      expect(pathOf(tester), _link);

      online = true;
      await tapText(tester, l10n.authTryAgain);

      expect(households.inviteCalls.last, (code: testInviteCode, join: true));
      _expectHomeOf(
        tester,
        l10n,
        name: testInviteHouseholdName,
        role: HouseholdRole.editor,
      );
    });
  });

  testWidgets('joining fails with another error: the general message, the '
      'invite still shows, without "Thử lại"', (tester) async {
    final households = FakeHouseholdRepository.none()
      ..inviteResultFor = (_, {required join}) => join
          ? const Err(SyncRejectedFailure())
          : Ok(testJoinAnswer(JoinStatus.invited));
    await _pumpS4(tester, households: households);

    await tapText(tester, l10n.joinAction);

    expect(find.text(l10n.joinFailed), findsOneWidget);
    expect(find.text(invitedText(l10n)), findsOneWidget);
    expect(find.text(l10n.joinAction), findsOneWidget);
    expect(_primary(tester).onPressed, isNotNull);
    expect(_codeField, findsNothing);
    expect(find.text(l10n.authTryAgain), findsNothing);
    expect(pathOf(tester), _link);
  });

  testWidgets('another error: the general message, without "Thử lại"', (
    tester,
  ) async {
    final households = FakeHouseholdRepository.none();
    _failWith(households, const SyncRejectedFailure());
    await _pumpS4(tester, households: households);

    expect(find.text(l10n.joinFailed), findsOneWidget);
    expect(find.text(l10n.authTryAgain), findsNothing);
    expect(_primary(tester).onPressed, isNotNull);
  });

  testWidgets('while checking, the field and buttons are off', (tester) async {
    final households = FakeHouseholdRepository.none()..inviteHold = Completer();
    await _pumpS4(tester, households: households, location: AppRoutes.join);

    await tester.enterText(_codeField, testInviteCode);
    await tester.tap(find.text(l10n.joinContinue));
    await tester.pump();

    expect(_primary(tester).onPressed, isNull);
    expect(tester.widget<TextFormField>(_codeField).enabled, isFalse);
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, l10n.joinCreateHousehold),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pump();
    expect(households.inviteCalls, hasLength(1));

    households.inviteHold!.complete();
    await tester.pumpAndSettle();
    expect(find.text(invitedText(l10n)), findsOneWidget);
  });

  group('the code field and the ways out', () {
    testWidgets('the link fills in the grouped code', (tester) async {
      final households = FakeHouseholdRepository.none();
      _failWith(households, const NotFoundFailure());
      await _pumpS4(tester, households: households);

      expect(_fieldText(tester), formatInviteCode(testInviteCode));
    });

    testWidgets('S3 "Tôi có mã mời" opens S4 with an empty field; "Tạo Hộ '
        'mới" goes back to S3', (tester) async {
      final households = await _pumpS4(
        tester,
        location: AppRoutes.createHousehold,
      );
      expect(pathOf(tester), AppRoutes.createHousehold);

      await tapText(tester, l10n.createHouseholdHaveInvite);

      expect(pathOf(tester), AppRoutes.join);
      expect(find.byType(JoinHouseholdScreen), findsOneWidget);
      expect(_fieldText(tester), isEmpty);
      expect(find.text(l10n.joinTitle), findsOneWidget);
      expect(find.text(l10n.joinIntro), findsOneWidget);
      expect(households.inviteCalls, isEmpty);

      await tapText(tester, l10n.joinCreateHousehold);

      expect(pathOf(tester), AppRoutes.createHousehold);
    });

    testWidgets('"Tạo Hộ mới" clears the pending code: S3 stays', (
      tester,
    ) async {
      final households = await _pumpS4(tester);
      expect(_pending(tester), testInviteCode);

      await tapText(tester, l10n.joinCreateHousehold);

      expect(pathOf(tester), AppRoutes.createHousehold);
      expect(_pending(tester), isNull);
      // A change of the households does not lead back to S4.
      households.emit(const []);
      await tester.pumpAndSettle();
      expect(pathOf(tester), AppRoutes.createHousehold);
    });

    testWidgets('"Huỷ" with a household clears the pending code and goes '
        'Home for good', (tester) async {
      final households = await _pumpS4(
        tester,
        households: FakeHouseholdRepository.owner(),
      );

      await tapText(tester, l10n.commonCancel);

      expect(pathOf(tester), AppRoutes.home);
      expect(_pending(tester), isNull);
      households.emit([testHousehold()]);
      await tester.pumpAndSettle();
      routerOf(tester).go('/reports');
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/reports');
    });

    testWidgets('"Dùng mã khác" empties the field', (tester) async {
      await _pumpS4(tester);

      await tapText(tester, l10n.joinUseAnotherCode);

      expect(find.text(invitedText(l10n)), findsNothing);
      expect(_fieldText(tester), isEmpty);
      expect(find.text(l10n.joinContinue), findsOneWidget);
    });

    testWidgets('only one main button in every state', (tester) async {
      await _pumpS4(tester);
      expect(find.byType(FilledButton), findsOneWidget);
      await tapText(tester, l10n.joinUseAnotherCode);
      expect(find.byType(FilledButton), findsOneWidget);
    });
  });

  group('in English', () {
    testWidgets('the strings are English', (tester) async {
      await _pumpS4(tester, locale: const Locale('en'));

      expect(find.text(l10nEn.joinTitle), findsOneWidget);
      expect(find.text(invitedText(l10nEn)), findsOneWidget);
      expect(find.text(l10nEn.joinAction), findsOneWidget);
      expect(find.text(l10nEn.joinCreateHousehold), findsOneWidget);
    });
  });

  testWidgets('200% text at 360: nothing overflows', (tester) async {
    final households = FakeHouseholdRepository.none()
      ..inviteResultFor = (_, {required join}) => join
          ? const Err(NetworkRequiredFailure())
          : Ok(testJoinAnswer(JoinStatus.invited));
    await _pumpS4(tester, households: households, textScale: 2);
    expect(tester.takeException(), isNull);

    await tapText(tester, l10n.joinAction);
    expect(tester.takeException(), isNull);
    expect(find.text(l10n.joinNetworkRequired), findsOneWidget);

    households.inviteResultFor = (_, {required join}) =>
        const Err(InviteExpiredFailure());
    await tapText(tester, l10n.joinUseAnotherCode);
    await tester.enterText(_codeField, testInviteCode);
    await tapText(tester, l10n.joinContinue);
    expect(tester.takeException(), isNull);
    expect(find.text(l10n.joinAskOwner), findsOneWidget);
  });

  testWidgets('S4 compact light golden', (tester) async {
    await _pumpS4(tester);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/join_household_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('offline through the Firestore adapter (Story 2.8): "Cần mạng '
      'để nhận Lời mời" with "Thử lại" at once, and no Command is called', (
    tester,
  ) async {
    final connectivity = FakeConnectivityService.offline();
    final households = OfflineCommandsHouseholdRepository(
      FakeHouseholdRepository.none(),
      connectivity: connectivity,
    );
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      households: households,
      connectivity: connectivity,
      location: _link,
    );

    expect(find.text(l10n.joinNetworkRequired), findsOneWidget);
    expect(find.text(l10n.authTryAgain), findsOneWidget);
    expect(_pending(tester), testInviteCode);

    await tapText(tester, l10n.authTryAgain);
    expect(find.text(l10n.joinNetworkRequired), findsOneWidget);
    expect(connectivity.checks, 2);
    expect(households.functions.names, isEmpty);
    expect(households.reporter.recorded, isEmpty);
  });
}
