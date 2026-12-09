import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/data/memory/memory_reminder_settings_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:our_money/presentation/reminders/reminder_controller.dart';
import 'package:our_money/services/reminder_scheduler.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_reminder_scheduler.dart';
import '../../support/fake_user_settings_repository.dart';

const String _settingsPath = '/household/settings';
const String _deviceId = '01900000-0000-7000-8000-000000000001';

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;
  late FakeReminderScheduler scheduler;
  late MemoryReminderSettingsRepository repository;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  setUp(() {
    scheduler = FakeReminderScheduler();
    repository = MemoryReminderSettingsRepository();
  });

  Future<void> pump(
    WidgetTester tester, {
    String? location,
    HouseholdRole role = HouseholdRole.owner,
    bool writeLocked = false,
    Locale locale = fallbackLocale,
    FakeAuthService? auth,
    FakeUserSettingsRepository? settings,
    bool settle = true,
  }) => pumpAuthApp(
    tester,
    auth: auth ?? FakeAuthService.signedIn(),
    households: FakeHouseholdRepository.owner(
      testHousehold(role: role, writeLocked: writeLocked),
    ),
    reminders: scheduler,
    reminderSettings: repository,
    settings: settings,
    location: location,
    locale: locale,
    settle: settle,
  );

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  final row = find.byKey(const ValueKey('settings-reminder'));
  final timeRow = find.byKey(const ValueKey('settings-reminder-time'));
  final switchOf = find.descendant(of: row, matching: find.byType(Switch));

  Finder snackBarText(String text) =>
      find.descendant(of: find.byType(SnackBar), matching: find.text(text));

  group('S34, Nhắc ghi sổ', () {
    testWidgets('shows for the owner, a Recorder and a locked Recorder', (
      tester,
    ) async {
      for (final (role, locked) in [
        (HouseholdRole.owner, false),
        (HouseholdRole.editor, false),
        (HouseholdRole.editor, true),
      ]) {
        await pump(
          tester,
          location: _settingsPath,
          role: role,
          writeLocked: locked,
        );
        expect(find.text('Nhắc ghi sổ'), findsOneWidget, reason: '$role');
        expect(row, findsOneWidget, reason: '$role');
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('does not show to a viewer', (tester) async {
      await pump(tester, location: _settingsPath, role: HouseholdRole.viewer);
      expect(row, findsNothing);
      expect(find.text('Nhắc ghi sổ'), findsNothing);
    });

    testWidgets('does not show where reminders are not supported', (
      tester,
    ) async {
      scheduler = FakeReminderScheduler(supported: false);
      await pump(tester, location: _settingsPath);
      expect(row, findsNothing);
    });

    testWidgets('is off at first, with no time row and no schedule', (
      tester,
    ) async {
      await pump(tester, location: _settingsPath);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(timeRow, findsNothing);
      expect(scheduler.scheduled, isEmpty);
      expect(scheduler.requests, 0);
    });

    testWidgets('turning it on asks the permission, schedules 20:00 and '
        'saves the device document', (tester) async {
      scheduler.permission = false;
      await pump(tester, location: _settingsPath);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(scheduler.requests, 1);
      expect(scheduler.active, isNotNull);
      expect(scheduler.active!.time, ReminderTime.defaultTime);
      expect(scheduler.active!.location, reminderRecordLocation);
      expect(scheduler.active!.text.title, vi.reminderNotificationTitle);
      expect(scheduler.active!.text.actionLabel, 'Ghi ngay');
      expect(repository.saves.single.uid, testUser.uid);
      expect(repository.saves.single.deviceId, _deviceId);
      expect(
        repository.saves.single.settings,
        const ReminderSettings(enabled: true),
      );
      expect(tester.widget<Switch>(switchOf).value, isTrue);
      expect(timeRow, findsOneWidget);
      expect(find.text('20:00'), findsOneWidget);
    });

    testWidgets('a refused permission leaves it off, locked, with the '
        'explanation, and never asks again by itself', (tester) async {
      scheduler
        ..permission = false
        ..grantsOnRequest = false;
      await pump(tester, location: _settingsPath);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(scheduler.requests, 1);
      expect(scheduler.scheduled, isEmpty);
      expect(repository.saves, isEmpty);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(timeRow, findsNothing);
      expect(find.text(vi.reminderDeniedHelper), findsOneWidget);

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(scheduler.requests, 1);
      expect(repository.saves, isEmpty);
    });

    testWidgets('turning it off cancels the schedule and saves', (
      tester,
    ) async {
      repository.seed(
        testUser.uid,
        _deviceId,
        const ReminderSettings(enabled: true),
      );
      await pump(tester, location: _settingsPath);
      expect(tester.widget<Switch>(switchOf).value, isTrue);
      scheduler.cancels = 0;

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(scheduler.cancels, greaterThan(0));
      expect(scheduler.active, isNull);
      expect(repository.saves.single.settings.enabled, isFalse);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(timeRow, findsNothing);
    });

    testWidgets('a save that fails keeps the schedule and says so', (
      tester,
    ) async {
      repository.failSaves = const SyncRejectedFailure();
      await pump(tester, location: _settingsPath);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(scheduler.active, isNotNull);
      expect(snackBarText(vi.reminderSaveFailed), findsOneWidget);
    });

    testWidgets('a reminder on whose permission is gone shows as denied', (
      tester,
    ) async {
      repository.seed(
        testUser.uid,
        _deviceId,
        const ReminderSettings(enabled: true),
      );
      scheduler.permission = false;
      await pump(tester, location: _settingsPath);
      expect(find.text(vi.reminderDeniedHelper), findsOneWidget);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
    });

    testWidgets('the English labels', (tester) async {
      await pump(tester, location: _settingsPath, locale: const Locale('en'));
      expect(find.text(en.reminderRowLabel), findsOneWidget);
    });
  });

  group('the controller', () {
    testWidgets('a new time while on schedules again at that time and saves', (
      tester,
    ) async {
      repository.seed(
        testUser.uid,
        _deviceId,
        const ReminderSettings(enabled: true),
      );
      await pump(tester, location: _settingsPath);
      scheduler.cancels = 0;
      scheduler.scheduled.clear();

      final saved = await containerOf(tester)
          .read(reminderControllerProvider.notifier)
          .setTime(const ReminderTime(hour: 6, minute: 45));
      await tester.pumpAndSettle();

      expect(saved, isTrue);
      expect(scheduler.cancels, greaterThan(0));
      expect(scheduler.active!.time, const ReminderTime(hour: 6, minute: 45));
      expect(
        repository.saves.last.settings,
        const ReminderSettings(
          enabled: true,
          time: ReminderTime(hour: 6, minute: 45),
        ),
      );
      expect(find.text('06:45'), findsOneWidget);
    });

    testWidgets('a new time while off only saves it', (tester) async {
      await pump(tester, location: _settingsPath);
      final saved = await containerOf(tester)
          .read(reminderControllerProvider.notifier)
          .setTime(const ReminderTime(hour: 7, minute: 0));
      expect(saved, isTrue);
      expect(scheduler.scheduled, isEmpty);
      expect(repository.saves.single.settings.time.hour, 7);
      expect(repository.saves.single.settings.enabled, isFalse);
    });
  });

  group('keeping the schedule in line', () {
    const on = ReminderSettings(
      enabled: true,
      time: ReminderTime(hour: 21, minute: 15),
    );

    testWidgets('a reminder that is on is scheduled when the app opens', (
      tester,
    ) async {
      repository.seed(testUser.uid, _deviceId, on);
      await pump(tester);
      expect(scheduler.active!.time, on.time);
      expect(scheduler.active!.text.title, vi.reminderNotificationTitle);
      expect(scheduler.active!.text.body, vi.reminderNotificationBody);
    });

    testWidgets('the words follow the language of the app', (tester) async {
      repository.seed(testUser.uid, _deviceId, on);
      await pump(tester, locale: const Locale('en'));
      expect(scheduler.active!.text.title, en.reminderNotificationTitle);
      expect(scheduler.active!.text.actionLabel, en.reminderNotificationAction);
    });

    testWidgets('a new language schedules it again in that language', (
      tester,
    ) async {
      repository.seed(testUser.uid, _deviceId, on);
      final settings = FakeUserSettingsRepository();
      await pump(tester, settings: settings);
      expect(scheduler.active!.text.title, vi.reminderNotificationTitle);

      settings.emit(const UserSettings(language: AppLanguage.en));
      await tester.pumpAndSettle();
      expect(scheduler.active!.text.title, en.reminderNotificationTitle);
    });

    testWidgets('nothing is scheduled while it is off', (tester) async {
      await pump(tester);
      expect(scheduler.scheduled, isEmpty);
      expect(scheduler.active, isNull);
    });

    testWidgets('a permission that was taken away schedules nothing', (
      tester,
    ) async {
      repository.seed(testUser.uid, _deviceId, on);
      scheduler.permission = false;
      await pump(tester);
      expect(scheduler.scheduled, isEmpty);
      expect(scheduler.active, isNull);
    });

    testWidgets('a viewer has no reminder', (tester) async {
      repository.seed(testUser.uid, _deviceId, on);
      await pump(tester, role: HouseholdRole.viewer);
      expect(scheduler.scheduled, isEmpty);
      expect(scheduler.active, isNull);
    });

    testWidgets('a locked Recorder keeps it', (tester) async {
      repository.seed(testUser.uid, _deviceId, on);
      await pump(tester, role: HouseholdRole.editor, writeLocked: true);
      expect(scheduler.active, isNotNull);
    });

    testWidgets('a platform without reminders is left alone', (tester) async {
      scheduler = FakeReminderScheduler(supported: false);
      repository.seed(testUser.uid, _deviceId, on);
      await pump(tester);
      expect(scheduler.scheduled, isEmpty);
      expect(scheduler.cancels, 0);
    });

    testWidgets('signing out cancels it', (tester) async {
      repository.seed(testUser.uid, _deviceId, on);
      await pump(tester);
      expect(scheduler.active, isNotNull);

      final signedOut = await containerOf(tester)
          .read(signOutControllerProvider.notifier)
          .signOut();
      await tester.pumpAndSettle();

      expect(signedOut, isTrue);
      expect(scheduler.active, isNull);
    });

    testWidgets('a household that ends cancels it', (tester) async {
      repository.seed(testUser.uid, _deviceId, on);
      final households = FakeHouseholdRepository.owner();
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        households: households,
        reminders: scheduler,
        reminderSettings: repository,
      );
      expect(scheduler.active, isNotNull);

      households.emit(const []);
      await tester.pumpAndSettle();
      expect(scheduler.active, isNull);
    });
  });

  group('taps on the reminder (AD-28)', () {
    testWidgets('a tap opens S11, the expense tab', (tester) async {
      await pump(tester);
      scheduler.tap(reminderRecordLocation);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(pathOf(tester), '/transaction/new/expense');
    });

    testWidgets('the notification that started the app opens S11', (
      tester,
    ) async {
      scheduler.launchLocation = reminderRecordLocation;
      await pump(tester, settle: false);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(pathOf(tester), '/transaction/new/expense');
    });

    testWidgets('a location outside the list goes Home', (tester) async {
      await pump(tester, location: _settingsPath);
      for (final location in [
        '/household/settings',
        '//x',
        '/transaction/new/debt',
      ]) {
        scheduler.tap(location);
        await tester.pumpAndSettle();
        expect(pathOf(tester), '/home', reason: location);
        routerOf(tester).go(_settingsPath);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a viewer goes Home with the snackbar', (tester) async {
      await pump(tester, role: HouseholdRole.viewer);
      scheduler.tap(reminderRecordLocation);
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/home');
      expect(snackBarText(vi.viewerCannotRecord), findsOneWidget);
    });

    testWidgets('a locked Recorder goes Home with the snackbar', (
      tester,
    ) async {
      await pump(tester, role: HouseholdRole.editor, writeLocked: true);
      scheduler.tap(reminderRecordLocation);
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/home');
      expect(snackBarText(vi.viewerCannotRecord), findsOneWidget);
    });

    testWidgets('a viewer who started the app from it also goes Home', (
      tester,
    ) async {
      scheduler.launchLocation = reminderRecordLocation;
      await pump(tester, role: HouseholdRole.viewer);
      expect(pathOf(tester), '/home');
      expect(snackBarText(vi.viewerCannotRecord), findsOneWidget);
    });

    testWidgets('nobody signed in goes to S1', (tester) async {
      scheduler.launchLocation = reminderRecordLocation;
      await pump(tester, auth: FakeAuthService.signedOut());
      expect(pathOf(tester), '/sign-in');
    });
  });

  group('on the web (Story 12.3)', () {
    const registration = PushRegistration(
      token: 'tok-1',
      timeZone: 'Asia/Ho_Chi_Minh',
    );
    const onWithToken = ReminderSettings(
      enabled: true,
      pushToken: 'tok-1',
      timeZone: 'Asia/Ho_Chi_Minh',
    );

    FakeReminderScheduler web({
      ReminderMode mode = ReminderMode.webPush,
      PushRegistration? push = registration,
    }) => FakeReminderScheduler(reminderMode: mode, registration: push);

    testWidgets('the row says the reminder may be late or not arrive', (
      tester,
    ) async {
      scheduler = web();
      await pump(tester, location: _settingsPath);
      expect(row, findsOneWidget);
      expect(find.text(vi.reminderWebHelper), findsOneWidget);
      expect(find.textContaining('Có thể trễ hoặc không tới'), findsOneWidget);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
    });

    testWidgets('turning it on asks the permission, registers the browser and '
        'saves the token, time zone and time', (tester) async {
      scheduler = web()..permission = false;
      await pump(tester, location: _settingsPath);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(scheduler.requests, 1);
      expect(scheduler.registrations, greaterThan(0));
      expect(repository.saves.single.settings, onWithToken);
      expect(tester.widget<Switch>(switchOf).value, isTrue);
      expect(find.text('20:00'), findsOneWidget);
    });

    testWidgets('a browser that gives no token leaves it off and says so', (
      tester,
    ) async {
      scheduler = web(push: null);
      await pump(tester, location: _settingsPath);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(repository.saves, isEmpty);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(snackBarText(vi.reminderSaveFailed), findsOneWidget);
    });

    testWidgets('a refused permission says how to allow it in the browser', (
      tester,
    ) async {
      scheduler = web()
        ..permission = false
        ..grantsOnRequest = false;
      await pump(tester, location: _settingsPath);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(repository.saves, isEmpty);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(find.text(vi.reminderDeniedWebHelper), findsOneWidget);
    });

    testWidgets('turning it off drops the token from the browser and the '
        'document', (tester) async {
      scheduler = web();
      repository.seed(
        testUser.uid,
        _deviceId,
        onWithToken.copyWith(announcementsEnabled: false),
      );
      await pump(tester, location: _settingsPath);
      scheduler.cancels = 0;
      repository.tokenClears = 0;

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(scheduler.cancels, greaterThan(0));
      expect(repository.tokenClears, greaterThan(0));
      expect(repository.saves.single.settings.enabled, isFalse);
      expect(repository.saves.single.settings.pushToken, isNull);
    });

    testWidgets('turning it off keeps the token while the notifications from '
        'OurMoney are on (Story 12.9)', (tester) async {
      scheduler = web();
      repository.seed(testUser.uid, _deviceId, onWithToken);
      await pump(tester, location: _settingsPath);
      scheduler.cancels = 0;
      repository.tokenClears = 0;

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(scheduler.cancels, 0);
      expect(repository.tokenClears, 0);
      expect(repository.saves.single.settings.enabled, isFalse);
    });

    testWidgets('changing the time keeps the token and saves the time', (
      tester,
    ) async {
      scheduler = web();
      repository.seed(testUser.uid, _deviceId, onWithToken);
      await pump(tester, location: _settingsPath);
      scheduler.cancels = 0;
      await containerOf(tester)
          .read(reminderControllerProvider.notifier)
          .setTime(const ReminderTime(hour: 7, minute: 30));
      await tester.pumpAndSettle();

      expect(scheduler.cancels, 0);
      final saved = repository.saves.single.settings;
      expect(saved.time, const ReminderTime(hour: 7, minute: 30));
      expect(saved.pushToken, 'tok-1');
    });

    testWidgets('opening the app saves a token the browser changed', (
      tester,
    ) async {
      scheduler = web(
        push: const PushRegistration(token: 'tok-2', timeZone: 'UTC'),
      );
      repository.seed(testUser.uid, _deviceId, onWithToken);
      await pump(tester, location: _settingsPath);
      await tester.pumpAndSettle();
      expect(repository.saves, isNotEmpty);
      expect(repository.saves.last.settings.pushToken, 'tok-2');
      expect(repository.saves.last.settings.timeZone, 'UTC');
    });

    testWidgets('opening the app with the same token saves nothing', (
      tester,
    ) async {
      scheduler = web();
      repository.seed(testUser.uid, _deviceId, onWithToken);
      await pump(tester, location: _settingsPath);
      await tester.pumpAndSettle();
      expect(scheduler.registrations, greaterThan(0));
      expect(repository.saves, isEmpty);
    });

    testWidgets('a reminder that is off with a token left removes the token', (
      tester,
    ) async {
      scheduler = web();
      repository.seed(
        testUser.uid,
        _deviceId,
        const ReminderSettings(pushToken: 'tok-1', announcementsEnabled: false),
      );
      await pump(tester, location: _settingsPath);
      await tester.pumpAndSettle();
      expect(repository.tokenClears, greaterThan(0));
      expect(scheduler.cancels, greaterThan(0));
    });

    testWidgets('a reminder that is off keeps the token while the '
        'notifications from OurMoney are on (Story 12.9)', (tester) async {
      scheduler = web();
      repository.seed(
        testUser.uid,
        _deviceId,
        const ReminderSettings(pushToken: 'tok-1'),
      );
      await pump(tester, location: _settingsPath);
      await tester.pumpAndSettle();
      expect(repository.tokenClears, 0);
      expect(scheduler.cancels, 0);
    });

    testWidgets('a reminder that is off and has no token touches nothing', (
      tester,
    ) async {
      scheduler = web();
      await pump(tester, location: _settingsPath);
      await tester.pumpAndSettle();
      expect(repository.tokenClears, 0);
      expect(scheduler.requests, 0);
    });

    testWidgets('Safari on an iPhone outside the Home Screen: the switch is '
        'off and locked, with the steps to add the app', (tester) async {
      scheduler = web(mode: ReminderMode.needsHomeScreen);
      await pump(tester, location: _settingsPath);
      expect(row, findsOneWidget);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(tester.widget<Switch>(switchOf).onChanged, isNull);
      expect(find.text(vi.reminderNeedsHomeScreenHelper), findsOneWidget);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(scheduler.requests, 0);
      expect(repository.saves, isEmpty);
    });

    testWidgets('a browser without Web Push: the switch is locked and the '
        'reason is shown, also in English', (tester) async {
      scheduler = web(mode: ReminderMode.unsupportedBrowser);
      await pump(tester, location: _settingsPath, locale: const Locale('en'));
      expect(tester.widget<Switch>(switchOf).onChanged, isNull);
      expect(find.text(en.reminderUnsupportedBrowserHelper), findsOneWidget);
      expect(timeRow, findsNothing);
    });

    testWidgets('a viewer does not see the row on the web either', (
      tester,
    ) async {
      scheduler = web();
      await pump(tester, location: _settingsPath, role: HouseholdRole.viewer);
      expect(row, findsNothing);
    });

    testWidgets('no row where the build has no Web Push key', (tester) async {
      scheduler = web(mode: ReminderMode.none);
      await pump(tester, location: _settingsPath);
      expect(row, findsNothing);
    });
  });
}
