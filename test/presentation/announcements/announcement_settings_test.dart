import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_announcement_stores.dart';
import 'package:our_money/data/memory/memory_reminder_settings_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/domain/reminders/reminder_settings_repository.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/announcement_messaging.dart';
import 'package:our_money/services/reminder_scheduler.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_analytics_service.dart';
import '../../support/fake_announcement_messaging.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_reminder_scheduler.dart';
import '../../support/fake_user_settings_repository.dart';

const String _settingsPath = '/household/settings';
const String _deviceId = '01900000-0000-7000-8000-000000000001';

/// A repository whose device document cannot be read.
class _UnreadableRepository implements ReminderSettingsRepository {
  final List<({String uid, String deviceId, ReminderSettings settings})> saves =
      [];

  @override
  Stream<ReminderSettings> watch(String uid, String deviceId) =>
      Stream.error(StateError('unreadable'));

  @override
  Future<Result<void, Failure>> save(
    String uid,
    String deviceId,
    ReminderSettings settings,
  ) async {
    saves.add((uid: uid, deviceId: deviceId, settings: settings));
    return const Ok(null);
  }

  @override
  Future<Result<void, Failure>> clearPushToken(
    String uid,
    String deviceId,
  ) async => const Ok(null);
}

void main() {
  late AppLocalizations vi;
  late FakeReminderScheduler scheduler;
  late FakeAnnouncementMessaging messaging;
  late FakeAnnouncementTopicCommand command;
  late MemoryAnnouncementPreferenceStore preference;
  late MemoryReminderSettingsRepository repository;
  late FakeAnalyticsService analytics;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  setUp(() {
    scheduler = FakeReminderScheduler();
    messaging = FakeAnnouncementMessaging();
    command = FakeAnnouncementTopicCommand();
    preference = MemoryAnnouncementPreferenceStore();
    repository = MemoryReminderSettingsRepository();
    analytics = FakeAnalyticsService();
  });

  Future<void> pump(
    WidgetTester tester, {
    String? location = _settingsPath,
    HouseholdRole role = HouseholdRole.owner,
    Locale locale = fallbackLocale,
    FakeAuthService? auth,
    FakeUserSettingsRepository? settings,
    bool isWeb = false,
    ReminderSettingsRepository? reminderRepository,
  }) => pumpAuthApp(
    tester,
    auth: auth ?? FakeAuthService.signedIn(),
    households: FakeHouseholdRepository.owner(testHousehold(role: role)),
    reminders: scheduler,
    reminderSettings: reminderRepository ?? repository,
    settings: settings,
    analytics: analytics,
    location: location,
    locale: locale,
    isWeb: isWeb,
    overrides: [
      announcementMessagingProvider.overrideWithValue(messaging),
      announcementTopicCommandProvider.overrideWithValue(command),
      announcementPreferenceStoreProvider.overrideWithValue(preference),
    ],
  );

  final row = find.byKey(const ValueKey('settings-announcements'));
  final switchOf = find.descendant(of: row, matching: find.byType(Switch));

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  group('S34, Thông báo từ OurMoney on Android', () {
    testWidgets('shows to every role, after Nhắc ghi sổ, on by default, with '
        'the group "Thông báo"', (tester) async {
      for (final role in HouseholdRole.values) {
        await pump(tester, role: role);
        expect(find.text(vi.announcementHeading), findsOneWidget);
        expect(row, findsOneWidget, reason: '$role');
        expect(find.text('Thông báo từ OurMoney'), findsOneWidget);
        expect(find.text(vi.announcementRowHelper), findsOneWidget);
        expect(tester.widget<Switch>(switchOf).value, isTrue);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('does not show where there is no push (no scheduler)', (
      tester,
    ) async {
      scheduler = FakeReminderScheduler(supported: false);
      await pump(tester);
      expect(row, findsNothing);
      expect(find.text(vi.announcementHeading), findsNothing);
    });

    testWidgets('signed in, on: the device is in the topic of the language, '
        'whether it has a household or not', (tester) async {
      await pump(tester, location: null);
      expect(messaging.topics, {'announcements_vi'});
      expect(messaging.channels, contains('Thông báo chung'));
    });

    testWidgets('never asks the notification permission at start', (
      tester,
    ) async {
      scheduler.permission = false;
      await pump(tester, location: null);
      expect(scheduler.requests, 0);
      expect(messaging.topics, {'announcements_vi'});
    });

    testWidgets('a new language leaves the old topic and joins the new one, '
        'and renames the channel', (tester) async {
      final settings = FakeUserSettingsRepository();
      await pump(tester, settings: settings, location: null);
      expect(messaging.topics, {'announcements_vi'});

      settings.emit(const UserSettings(language: AppLanguage.en));
      await tester.pumpAndSettle();

      expect(messaging.topics, {'announcements_en'});
      expect(messaging.channels.last, 'Announcements');
    });

    testWidgets('turning it off leaves the topic, on again joins it, and the '
        'setting is kept on the device', (tester) async {
      await pump(tester);

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(messaging.topics, isEmpty);
      expect(preference.enabled, isFalse);

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(switchOf).value, isTrue);
      expect(messaging.topics, {'announcements_vi'});
      expect(preference.enabled, isTrue);
    });

    testWidgets('a setting turned off at an earlier start keeps the device out '
        'of both topics', (tester) async {
      preference = MemoryAnnouncementPreferenceStore(enabled: false);
      await pump(tester);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(messaging.topics, isEmpty);
    });

    testWidgets('a change while offline is kept and joins the topic when the '
        'connection returns', (tester) async {
      messaging.failing = true;
      await pump(tester, location: null);
      expect(messaging.topics, isEmpty);

      messaging.failing = false;
      // The next change of anything the sync watches runs it again.
      await preference.save(enabled: false);
      await tester.pumpAndSettle();
      await preference.save(enabled: true);
      await tester.pumpAndSettle();
      expect(messaging.topics, {'announcements_vi'});
    });

    testWidgets('signing out leaves the topic', (tester) async {
      final auth = FakeAuthService.signedIn();
      await pump(tester, auth: auth, location: null);
      expect(messaging.topics, {'announcements_vi'});

      await auth.signOut();
      await tester.pumpAndSettle();

      expect(messaging.topics, isEmpty);
    });

    testWidgets('while the permission is missing: off, with the line that says '
        'so; the banner is not affected', (tester) async {
      scheduler.permission = false;
      await pump(tester);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(find.text(vi.announcementPermissionNeeded), findsOneWidget);
      expect(scheduler.requests, 0);
    });

    testWidgets('a tap explains first, and asks the system only after '
        '"Tiếp tục"', (tester) async {
      scheduler.permission = false;
      await pump(tester);

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text(vi.announcementPermissionExplain), findsOneWidget);
      expect(scheduler.requests, 0);

      await tester.tap(find.text(vi.announcementPermissionContinue));
      await tester.pumpAndSettle();

      expect(scheduler.requests, 1);
      expect(tester.widget<Switch>(switchOf).value, isTrue);
      expect(find.text(vi.announcementPermissionNeeded), findsNothing);
      expect(preference.enabled, isTrue);
    });

    testWidgets('"Để sau" asks nothing', (tester) async {
      scheduler.permission = false;
      await pump(tester);

      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.announcementPermissionLater));
      await tester.pumpAndSettle();

      expect(scheduler.requests, 0);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
    });

    testWidgets('a refusal leaves it off, says how to allow it and never asks '
        'again by itself', (tester) async {
      scheduler
        ..permission = false
        ..grantsOnRequest = false;
      await pump(tester);

      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.announcementPermissionContinue));
      await tester.pumpAndSettle();

      expect(scheduler.requests, 1);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(find.text(vi.announcementDeniedHelper), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(scheduler.requests, 1);
    });

    testWidgets('the words are in English too', (tester) async {
      await pump(tester, locale: const Locale('en'));
      expect(find.text('News from OurMoney'), findsOneWidget);
      expect(find.text('Notifications'), findsOneWidget);
    });
  });

  group('taps on an announcement notification', () {
    testWidgets('a tap while the app runs opens the allowed route, logs the '
        'event with the id only', (tester) async {
      await pump(tester, location: '/home');

      messaging.tap(const AnnouncementTap(id: 'sale_1', route: '/book'));
      await tester.pumpAndSettle();

      expect(pathOf(tester), '/book');
      expect(
        analytics.announcementEvents.single.event,
        AnnouncementEvent.pushOpened,
      );
      expect(analytics.announcementEvents.single.parameters, {
        'announcement_id': 'sale_1',
      });
    });

    testWidgets('a /plan route opens Home while there is no plan screen', (
      tester,
    ) async {
      await pump(tester, location: '/book');

      messaging.tap(
        const AnnouncementTap(id: 'flash', route: '/plan?offering=flash_test'),
      );
      await tester.pumpAndSettle();

      expect(pathOf(tester), '/home');
    });

    testWidgets('a strange route or none opens Home', (tester) async {
      for (final route in <String?>[
        null,
        'https://evil.test',
        '/transaction/new/expense',
        '/x',
      ]) {
        await pump(tester, location: '/book');
        messaging.tap(AnnouncementTap(id: 'a1', route: route));
        await tester.pumpAndSettle();
        expect(pathOf(tester), '/home', reason: '$route');
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('the tap that started the app opens its place', (tester) async {
      messaging.launchTap = const AnnouncementTap(id: 'a1', route: '/reports');
      await pump(tester, location: '/home');
      expect(pathOf(tester), '/reports');
    });

    testWidgets('the tap on a notification shown while the app was open comes '
        'with the reminder taps', (tester) async {
      await pump(tester, location: '/home');

      scheduler.tap(announcementPayload(id: 'a1', route: '/accounts'));
      await tester.pumpAndSettle();

      expect(pathOf(tester), '/accounts');
      expect(
        analytics.announcementEvents.single.event,
        AnnouncementEvent.pushOpened,
      );
    });

    testWidgets('signed out, a tap goes through the gates: to sign-in', (
      tester,
    ) async {
      await pump(tester, auth: FakeAuthService.signedOut(), location: null);
      messaging.tap(const AnnouncementTap(id: 'a1', route: '/book'));
      await tester.pumpAndSettle();
      expect(pathOf(tester), isNot('/book'));
    });
  });

  group('on the web', () {
    const registration = PushRegistration(token: 'tok-1', timeZone: 'UTC');
    const hasToken = ReminderSettings(pushToken: 'tok-1', timeZone: 'UTC');

    FakeReminderScheduler web({
      ReminderMode mode = ReminderMode.webPush,
      PushRegistration? push = registration,
    }) => FakeReminderScheduler(reminderMode: mode, registration: push);

    setUp(() {
      messaging = FakeAnnouncementMessaging(supported: false);
    });

    testWidgets('turning it on registers the browser, saves the token and '
        'announcements_enabled, and the Command joins the topic', (
      tester,
    ) async {
      scheduler = web()..permission = false;
      repository.seed(
        testUser.uid,
        _deviceId,
        const ReminderSettings(announcementsEnabled: false),
      );
      await pump(tester, isWeb: true);
      expect(tester.widget<Switch>(switchOf).value, isFalse);

      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.announcementPermissionContinue));
      await tester.pumpAndSettle();

      expect(scheduler.requests, 1);
      final saved = repository.saves.last.settings;
      expect(saved.announcementsEnabled, isTrue);
      expect(saved.pushToken, 'tok-1');
      expect(saved.timeZone, 'UTC');
      expect(command.calls.last.enabled, isTrue);
      expect(command.calls.last.language, AppLanguage.vi);
      expect(command.calls.last.deviceId, _deviceId);
      expect(tester.widget<Switch>(switchOf).value, isTrue);
    });

    testWidgets('a browser with a token is put in its topic at start, and the '
        'token is never sent to the Command', (tester) async {
      scheduler = web();
      repository.seed(testUser.uid, _deviceId, hasToken);
      await pump(tester, isWeb: true, location: null);

      expect(command.calls, hasLength(1));
      expect(command.calls.single.enabled, isTrue);
      expect('${command.calls.single}', isNot(contains('tok-1')));
    });

    testWidgets('a browser without a token asks for nothing', (tester) async {
      scheduler = web();
      await pump(tester, isWeb: true, location: null);
      expect(command.calls, isEmpty);
    });

    testWidgets('settings that cannot be read are never saved over: the switch '
        'fails and writes nothing', (tester) async {
      scheduler = web();
      final unreadable = _UnreadableRepository();
      await pump(tester, isWeb: true, reminderRepository: unreadable);

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(unreadable.saves, isEmpty);
      expect(find.text(vi.reminderSaveFailed), findsOneWidget);
      expect(command.calls, isEmpty);
    });

    testWidgets('turning it off saves announcements_enabled false, tells the '
        'Command, and drops the token when the reminder is off too', (
      tester,
    ) async {
      scheduler = web();
      repository.seed(testUser.uid, _deviceId, hasToken);
      await pump(tester, isWeb: true);
      command.calls.clear();
      repository.saves.clear();
      scheduler.cancels = 0;

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(repository.saves.first.settings.announcementsEnabled, isFalse);
      expect(command.calls.map((c) => c.enabled), contains(false));
      expect(scheduler.cancels, greaterThan(0));
      expect(repository.tokenClears, greaterThan(0));
    });

    testWidgets('turning it off keeps the token while the reminder is on', (
      tester,
    ) async {
      scheduler = web();
      repository.seed(
        testUser.uid,
        _deviceId,
        hasToken.copyWith(enabled: true),
      );
      await pump(tester, isWeb: true);
      scheduler.cancels = 0;
      repository.tokenClears = 0;

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(scheduler.cancels, 0);
      expect(repository.tokenClears, 0);
      expect(repository.saves.first.settings.announcementsEnabled, isFalse);
    });

    testWidgets('a new language asks the Command again', (tester) async {
      scheduler = web();
      repository.seed(testUser.uid, _deviceId, hasToken);
      final settings = FakeUserSettingsRepository();
      await pump(tester, isWeb: true, settings: settings, location: null);
      expect(command.calls.single.language, AppLanguage.vi);

      settings.emit(const UserSettings(language: AppLanguage.en));
      await tester.pumpAndSettle();

      expect(command.calls.last.language, AppLanguage.en);
    });

    testWidgets('a viewer, who has no reminder, can get notifications too '
        'and keeps the token', (tester) async {
      scheduler = web();
      repository.seed(testUser.uid, _deviceId, hasToken);
      await pump(tester, isWeb: true, role: HouseholdRole.viewer);
      expect(row, findsOneWidget);
      expect(scheduler.cancels, 0);
    });

    testWidgets('Safari on an iPhone outside the Home Screen: off and locked, '
        'with the reason; the banner is all there is', (tester) async {
      scheduler = web(mode: ReminderMode.needsHomeScreen);
      await pump(tester, isWeb: true);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(find.text(vi.announcementNeedsHomeScreenHelper), findsOneWidget);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(scheduler.requests, 0);
      expect(command.calls, isEmpty);
    });

    testWidgets('a browser without Web Push: locked, with the reason', (
      tester,
    ) async {
      scheduler = web(mode: ReminderMode.unsupportedBrowser);
      await pump(tester, isWeb: true);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(
        find.text(vi.announcementUnsupportedBrowserHelper),
        findsOneWidget,
      );
    });

    testWidgets('a refusal of the browser leaves it off with the web line', (
      tester,
    ) async {
      scheduler = web()
        ..permission = false
        ..grantsOnRequest = false;
      await pump(tester, isWeb: true);
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.announcementPermissionContinue));
      await tester.pumpAndSettle();
      expect(find.text(vi.announcementDeniedWebHelper), findsOneWidget);
      expect(containerOf(tester), isNotNull);
    });
  });
}
