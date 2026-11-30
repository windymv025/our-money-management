import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/household/create_household_screen.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/household/join_household_screen.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/offline_command_repositories.dart';

/// Operating systems with their own goldens, as for the other goldens: run
/// `flutter test --update-goldens` on both (Linux in WSL on Windows) after
/// an intended UI change.
const Set<String> goldenPlatforms = {'linux', 'windows'};

final RegExp _uuidV7 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

final Finder _nameField = find.byType(TextFormField);
final Finder _periodField = find.byKey(
  const ValueKey('create-household-period'),
);
final Finder _currencyField = find.byKey(
  const ValueKey('create-household-currency'),
);

FilledButton _createButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton));

/// Pumps the app signed in, consented, with [households] (by default none),
/// so S3 shows.
Future<FakeHouseholdRepository> _pumpS3(
  WidgetTester tester, {
  FakeHouseholdRepository? households,
  Locale locale = const Locale('vi'),
  double textScale = 1,
  String? location,
}) async {
  final repository = households ?? FakeHouseholdRepository.none();
  await pumpAuthApp(
    tester,
    auth: FakeAuthService.signedIn(),
    households: repository,
    locale: locale,
    textScale: textScale,
    location: location,
  );
  return repository;
}

/// Chooses [label] in the dropdown [field].
Future<void> _choose(WidgetTester tester, Finder field, String label) async {
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> _create(WidgetTester tester, AppLocalizations l10n) =>
    tapText(tester, l10n.createHouseholdSubmit);

void main() {
  late AppLocalizations l10n;
  late AppLocalizations l10nEn;

  setUpAll(() async {
    l10n = await vi();
    l10nEn = await en();
  });

  group('routing', () {
    testWidgets('signed in and consented without a household: S3, with no '
        'top bar and no way back', (tester) async {
      await _pumpS3(tester);

      expect(pathOf(tester), AppRoutes.createHousehold);
      expect(find.byType(CreateHouseholdScreen), findsOneWidget);
      expect(find.byType(AuthPage), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(find.byType(AppShell), findsNothing);
    });

    testWidgets('a user whose only membership ended goes to S3', (
      tester,
    ) async {
      final households = FakeHouseholdRepository.owner()
        ..statuses[testHouseholdId] = MemberStatus.left;
      await _pumpS3(tester, households: households, location: '/reports');

      expect(pathOf(tester), AppRoutes.createHousehold);
      expect(find.byType(CreateHouseholdScreen), findsOneWidget);
    });

    testWidgets('an ended newer membership is skipped for the active older '
        'one', (tester) async {
      const newerId = '019a0000-0000-7000-8000-000000000002';
      final households = FakeHouseholdRepository.loading()
        ..emit([testHousehold(), testHousehold(id: newerId, name: 'Nhà cũ')])
        ..statuses[newerId] = MemberStatus.removed;
      await _pumpS3(tester, households: households);

      expect(pathOf(tester), AppRoutes.home);
      expect(
        find.descendant(
          of: find.byType(HouseholdSwitcher),
          matching: find.text(testHouseholdName),
        ),
        findsOneWidget,
      );
      expect(find.text('Nhà cũ'), findsNothing);
    });

    testWidgets('a deep link goes to S3 while there is no household', (
      tester,
    ) async {
      await _pumpS3(tester, location: '/reports');

      expect(pathOf(tester), AppRoutes.createHousehold);
    });

    testWidgets('the splash screen shows while the households load, then the '
        'deep link opens', (tester) async {
      final households = FakeHouseholdRepository.loading();
      await _pumpS3(tester, households: households, location: '/reports');

      expect(find.byType(SplashScreen), findsOneWidget);

      households.emit([testHousehold()]);
      await tester.pumpAndSettle();

      expect(pathOf(tester), '/reports');
    });

    testWidgets('a failed household stream waits on the splash screen, '
        'never S3', (tester) async {
      final households = FakeHouseholdRepository.loading()
        ..emitError(StateError('read failed'));
      await _pumpS3(tester, households: households, location: '/reports');

      expect(pathOf(tester), AppRoutes.splash);
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(CreateHouseholdScreen), findsNothing);
      expect(households.calls, isEmpty);
    });

    testWidgets('a household stream failing after an owner reached a screen '
        'goes to the splash screen, keeping the location', (tester) async {
      final households = FakeHouseholdRepository.owner();
      await _pumpS3(tester, households: households, location: '/reports');
      expect(pathOf(tester), '/reports');

      households.emitError(StateError('read failed'));
      await tester.pumpAndSettle();

      final uri = routerOf(tester).state.uri;
      expect(uri.path, AppRoutes.splash);
      expect(uri.queryParameters[AppRoutes.fromParameter], '/reports');
      expect(find.byType(CreateHouseholdScreen), findsNothing);
    });

    testWidgets('a household stream failing on S3 leaves S3 open', (
      tester,
    ) async {
      final households = FakeHouseholdRepository.none();
      await _pumpS3(tester, households: households);
      expect(pathOf(tester), AppRoutes.createHousehold);

      households.emitError(StateError('read failed'));
      await tester.pumpAndSettle();

      expect(pathOf(tester), AppRoutes.createHousehold);
      expect(find.byType(CreateHouseholdScreen), findsOneWidget);
    });

    testWidgets('with a household, /create-household stays on S3, with '
        '"Huỷ" back to Home', (tester) async {
      await _pumpS3(tester, households: FakeHouseholdRepository.owner());
      expect(pathOf(tester), AppRoutes.home);

      routerOf(tester).go(AppRoutes.createHousehold);
      await tester.pumpAndSettle();

      expect(pathOf(tester), AppRoutes.createHousehold);
      expect(find.byType(CreateHouseholdScreen), findsOneWidget);
      expect(find.text(l10n.commonCancel), findsOneWidget);

      await tapText(tester, l10n.commonCancel);

      expect(pathOf(tester), AppRoutes.home);
      expect(find.text(testHouseholdName), findsOneWidget);
    });

    testWidgets('without a household, S3 has no "Huỷ"', (tester) async {
      await _pumpS3(tester);

      expect(pathOf(tester), AppRoutes.createHousehold);
      expect(find.text(l10n.commonCancel), findsNothing);
    });

    testWidgets('while the households load, S3 has no "Huỷ"', (tester) async {
      await _pumpS3(tester, households: FakeHouseholdRepository.loading());
      routerOf(tester).go(AppRoutes.createHousehold);
      await tester.pumpAndSettle();

      expect(pathOf(tester), AppRoutes.createHousehold);
      expect(find.text(l10n.commonCancel), findsNothing);
    });

    testWidgets('with a household, creating another one opens Home of the '
        'new household, never the one from before', (tester) async {
      final households = FakeHouseholdRepository.owner(
        testHousehold(role: HouseholdRole.viewer),
      );
      await _pumpS3(tester, households: households);
      routerOf(tester).go(AppRoutes.createHousehold);
      await tester.pumpAndSettle();
      expect(pathOf(tester), AppRoutes.createHousehold);

      await tester.enterText(_nameField, 'Nhà 2');
      await _create(tester, l10n);

      expect(pathOf(tester), AppRoutes.home);
      expect(
        find.descendant(
          of: find.byType(HouseholdSwitcher),
          matching: find.text('Nhà 2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(RoleChip),
          matching: find.text(l10n.roleOwner),
        ),
        findsOneWidget,
      );
      expect(households.households, hasLength(2));
    });

    testWidgets('a household that arrives late still opens Home once it is '
        'shown', (tester) async {
      final households = FakeHouseholdRepository.owner();
      await _pumpS3(tester, households: households);
      routerOf(tester).go(AppRoutes.createHousehold);
      await tester.pumpAndSettle();
      final hold = Completer<void>();
      households.hold = hold;

      await tester.enterText(_nameField, 'Nhà 2');
      await tester.tap(find.text(l10n.createHouseholdSubmit).last);
      await tester.pump();
      // Still S3 while creating: the old household never shows.
      expect(pathOf(tester), AppRoutes.createHousehold);

      hold.complete();
      await tester.pumpAndSettle();

      expect(pathOf(tester), AppRoutes.home);
      expect(
        find.descendant(
          of: find.byType(HouseholdSwitcher),
          matching: find.text('Nhà 2'),
        ),
        findsOneWidget,
      );
    });
  });

  group('the form', () {
    testWidgets('shows the name field, day 1, VND and the invite code way', (
      tester,
    ) async {
      await _pumpS3(tester);

      // The title and the button both say "Tạo Hộ".
      expect(find.text(l10n.createHouseholdTitle), findsNWidgets(2));
      expect(find.text(l10n.createHouseholdNameLabel), findsOneWidget);
      expect(find.text(l10n.createHouseholdPeriodLabel), findsOneWidget);
      expect(find.text(l10n.createHouseholdPeriodDay(1)), findsOneWidget);
      expect(find.text(l10n.createHouseholdCurrencyLabel), findsOneWidget);
      expect(find.text(l10n.currencyNameVnd), findsOneWidget);
      expect(find.text(l10n.createHouseholdHaveInvite), findsOneWidget);
      expect(_createButton(tester).onPressed, isNotNull);
    });

    testWidgets('offers the days 1 to 28 and three currencies', (tester) async {
      await _pumpS3(tester);

      final period = tester.widget<DropdownButtonFormField<int>>(_periodField);
      expect(period.initialValue, 1);
      await tester.tap(_periodField);
      await tester.pumpAndSettle();
      expect(find.text(l10n.createHouseholdPeriodDay(2)), findsOneWidget);
      // The menu scrolls down to day 28, and no further.
      await tester.drag(
        find.text(l10n.createHouseholdPeriodDay(2)),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.createHouseholdPeriodDay(28)), findsOneWidget);
      expect(find.text(l10n.createHouseholdPeriodDay(29)), findsNothing);
      await tester.tap(find.text(l10n.createHouseholdPeriodDay(28)));
      await tester.pumpAndSettle();
      expect(find.text(l10n.createHouseholdPeriodDay(28)), findsOneWidget);

      await tester.tap(_currencyField);
      await tester.pumpAndSettle();
      final currencies = tester
          .widgetList<DropdownMenuItem<String>>(
            find.byType(DropdownMenuItem<String>),
          )
          .map((item) => item.value)
          .toSet();
      expect(currencies, {'VND', 'USD', 'EUR'});
    });

    testWidgets('an empty name shows the error under the field and calls '
        'nothing', (tester) async {
      final households = await _pumpS3(tester);

      for (final name in ['', '   ']) {
        await tester.enterText(_nameField, name);
        await _create(tester, l10n);

        expect(find.text(l10n.createHouseholdNameEmpty), findsOneWidget);
        expect(
          find.ancestor(
            of: find.text(l10n.createHouseholdNameEmpty),
            matching: find.byType(FieldError),
          ),
          findsOneWidget,
        );
      }
      expect(households.calls, isEmpty);
      expect(_createButton(tester).onPressed, isNotNull);
    });

    testWidgets('a name of 51 characters is refused; 50 are fine', (
      tester,
    ) async {
      final households = await _pumpS3(tester);

      await tester.enterText(_nameField, 'ữ' * 51);
      await _create(tester, l10n);

      expect(find.text(l10n.createHouseholdNameTooLong(50)), findsOneWidget);
      expect(households.calls, isEmpty);

      await tester.enterText(_nameField, ' ${'ữ' * 50} ');
      await _create(tester, l10n);

      expect(households.calls.single.name, 'ữ' * 50);
    });

    testWidgets('"Tạo Hộ" sends the trimmed name, the choices and the app '
        'language with a UUID v7, then opens Home of the new household', (
      tester,
    ) async {
      final households = await _pumpS3(tester);

      await tester.enterText(_nameField, '  Nhà E2E ');
      await _choose(tester, _periodField, l10n.createHouseholdPeriodDay(5));
      await _choose(tester, _currencyField, l10n.currencyNameUsd);
      await _create(tester, l10n);

      final call = households.calls.single;
      expect(call.name, 'Nhà E2E');
      expect(call.periodStartDay, 5);
      expect(call.mainCurrency, 'USD');
      expect(call.language, AppLanguage.vi);
      expect(call.householdId, matches(_uuidV7));

      expect(pathOf(tester), AppRoutes.home);
      expect(find.byType(HouseholdSwitcher), findsOneWidget);
      expect(find.text('Nhà E2E'), findsOneWidget);
      expect(find.text(l10n.roleOwner), findsWidgets);
    });

    testWidgets('while creating, the form is off and the button shows '
        'progress', (tester) async {
      final households = FakeHouseholdRepository.none()..hold = Completer();
      await _pumpS3(tester, households: households);

      await tester.enterText(_nameField, 'Nhà Minh');
      await tester.tap(find.text(l10n.createHouseholdSubmit).last);
      await tester.pump();

      expect(_createButton(tester).onPressed, isNull);
      expect(
        find.descendant(
          of: find.byType(FilledButton),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(tester.widget<TextFormField>(_nameField).enabled, isFalse);
      final period = tester.widget<DropdownButtonFormField<int>>(_periodField);
      expect(period.onChanged, isNull);
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      await tester.pump();
      expect(households.calls, hasLength(1));

      households.hold!.complete();
      await tester.pumpAndSettle();
      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('offline: "Cần mạng để tạo Hộ", and "Thử lại" sends the same '
        'household ID', (tester) async {
      var online = false;
      final households = FakeHouseholdRepository.none()
        ..resultFor = (_) =>
            online ? const Ok(null) : const Err(NetworkRequiredFailure());
      await _pumpS3(tester, households: households);

      await tester.enterText(_nameField, 'Nhà Minh');
      await _create(tester, l10n);

      expect(find.text(l10n.createHouseholdNetworkRequired), findsOneWidget);
      expect(find.text(l10n.authTryAgain), findsOneWidget);
      expect(pathOf(tester), AppRoutes.createHousehold);
      expect(households.households, isEmpty);
      expect(_createButton(tester).onPressed, isNotNull);

      await tapText(tester, l10n.authTryAgain);
      expect(households.calls, hasLength(2));
      expect(
        households.calls.last.householdId,
        households.calls.first.householdId,
      );
      expect(find.text(l10n.createHouseholdNetworkRequired), findsOneWidget);

      online = true;
      await tapText(tester, l10n.authTryAgain);

      expect(households.calls, hasLength(3));
      expect(
        households.calls.map((call) => call.householdId).toSet(),
        hasLength(1),
      );
      expect(pathOf(tester), AppRoutes.home);
    });

    for (final failure in const <Failure>[
      ConflictFailure(),
      InvalidDataFailure(),
      SyncRejectedFailure(),
    ]) {
      testWidgets('${failure.name}: the general message, without "Thử lại"', (
        tester,
      ) async {
        final households = FakeHouseholdRepository.none()
          ..resultFor = (_) => Err(failure);
        await _pumpS3(tester, households: households);

        await tester.enterText(_nameField, 'Nhà Minh');
        await _create(tester, l10n);

        expect(find.text(l10n.createHouseholdFailed), findsOneWidget);
        expect(find.text(l10n.authTryAgain), findsNothing);
        expect(_createButton(tester).onPressed, isNotNull);
        expect(pathOf(tester), AppRoutes.createHousehold);
      });
    }

    testWidgets('a new visit of S3 makes a new household ID', (tester) async {
      final households = FakeHouseholdRepository.none()
        ..resultFor = (_) => const Err(NetworkRequiredFailure());
      await _pumpS3(tester, households: households);
      await tester.enterText(_nameField, 'Nhà Minh');
      await _create(tester, l10n);

      // Leave the app, then open it again.
      await tester.pumpWidget(const SizedBox());
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        households: households,
      );
      await tester.enterText(_nameField, 'Nhà Minh');
      await _create(tester, l10n);

      expect(households.calls, hasLength(2));
      expect(
        households.calls.last.householdId,
        isNot(households.calls.first.householdId),
      );
    });

    testWidgets('"Tôi có mã mời" opens S4 with an empty code field', (
      tester,
    ) async {
      final households = await _pumpS3(tester);

      await tapText(tester, l10n.createHouseholdHaveInvite);

      expect(pathOf(tester), AppRoutes.join);
      expect(find.byType(JoinHouseholdScreen), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byKey(joinCodeFieldKey))
            .controller!
            .text,
        isEmpty,
      );
      expect(households.calls, isEmpty);
      expect(households.inviteCalls, isEmpty);
    });
  });

  group('in English', () {
    testWidgets('the labels are English and the categories language is en', (
      tester,
    ) async {
      final households = await _pumpS3(tester, locale: const Locale('en'));

      expect(find.text(l10nEn.createHouseholdTitle), findsOneWidget);
      expect(find.text(l10nEn.currencyNameVnd), findsOneWidget);
      expect(find.text(l10nEn.createHouseholdPeriodDay(1)), findsOneWidget);

      await tester.enterText(_nameField, "Minh's home");
      await _create(tester, l10nEn);

      expect(households.calls.single.language, AppLanguage.en);
      expect(find.text(l10nEn.roleOwner), findsWidgets);
    });
  });

  testWidgets('200% text at 360: nothing overflows, the error included', (
    tester,
  ) async {
    final households = FakeHouseholdRepository.none()
      ..resultFor = (_) => const Err(NetworkRequiredFailure());
    await _pumpS3(tester, households: households, textScale: 2);
    expect(tester.takeException(), isNull);

    await tester.enterText(_nameField, 'Nhà Minh');
    await _create(tester, l10n);

    expect(tester.takeException(), isNull);
    expect(find.text(l10n.createHouseholdNetworkRequired), findsOneWidget);
  });

  testWidgets('S3 compact light golden', (tester) async {
    await _pumpS3(tester);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/create_household_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('offline through the Firestore adapter (Story 2.8): "Cần mạng '
      'để tạo Hộ" with "Thử lại" at once, and no Command is called', (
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
    );

    await tester.enterText(_nameField, 'Nhà Minh');
    await _create(tester, l10n);

    expect(find.text(l10n.createHouseholdNetworkRequired), findsOneWidget);
    expect(find.text(l10n.authTryAgain), findsOneWidget);
    expect(find.text(l10n.offlineBanner), findsOneWidget);
    expect(pathOf(tester), AppRoutes.createHousehold);

    await tapText(tester, l10n.authTryAgain);
    expect(find.text(l10n.createHouseholdNetworkRequired), findsOneWidget);
    expect(connectivity.checks, 2);
    expect(households.functions.names, isEmpty);
    expect(households.reporter.recorded, isEmpty);
  });
}
