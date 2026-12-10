import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_quick_notification.dart';
import '../../support/fake_reminder_scheduler.dart';
import '../../support/fake_user_settings_repository.dart';

const String _settingsPath = '/household/settings';

void main() {
  late AppLocalizations vi;
  late FakeQuickNotification notification;
  late FakeReminderScheduler scheduler;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  setUp(() {
    notification = FakeQuickNotification();
    scheduler = FakeReminderScheduler();
  });

  Future<void> pump(
    WidgetTester tester, {
    String? location,
    HouseholdRole role = HouseholdRole.owner,
    FakeUserSettingsRepository? settings,
    FakeHouseholdRepository? households,
  }) => pumpAuthApp(
    tester,
    auth: FakeAuthService.signedIn(),
    households:
        households ?? FakeHouseholdRepository.owner(testHousehold(role: role)),
    quickNotification: notification,
    reminders: scheduler,
    settings: settings,
    location: location,
  );

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  final row = find.byKey(const ValueKey('settings-quick-notification'));
  final openSettings = find.byKey(
    const ValueKey('settings-quick-notification-open-settings'),
  );
  final switchOf = find.descendant(of: row, matching: find.byType(Switch));

  group('S34, Ghi nhanh', () {
    testWidgets('shows to the owner and a Recorder', (tester) async {
      for (final role in [HouseholdRole.owner, HouseholdRole.editor]) {
        await pump(tester, location: _settingsPath, role: role);
        expect(row, findsOneWidget, reason: '$role');
        expect(find.text('Thông báo ghi nhanh'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('does not show to a viewer', (tester) async {
      await pump(tester, location: _settingsPath, role: HouseholdRole.viewer);
      expect(row, findsNothing);
    });

    testWidgets('does not show where there is no such notification', (
      tester,
    ) async {
      notification = FakeQuickNotification(supported: false);
      await pump(tester, location: _settingsPath);
      expect(row, findsNothing);
    });

    testWidgets('is off at first and shows nothing', (tester) async {
      await pump(tester, location: _settingsPath);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(notification.shown, isNull);
      expect(scheduler.requests, 0);
    });

    testWidgets('turning it on with the permission shows it', (tester) async {
      await pump(tester, location: _settingsPath);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(notification.shown, isNotNull);
      expect(notification.shown!.title, 'OurMoney');
      expect(tester.widget<Switch>(switchOf).value, isTrue);
      expect(openSettings, findsNothing);
      expect(scheduler.requests, 0);
    });

    testWidgets('turning it on asks the permission once', (tester) async {
      scheduler.permission = false;
      await pump(tester, location: _settingsPath);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(scheduler.requests, 1);
      expect(notification.shown, isNotNull);
      expect(tester.widget<Switch>(switchOf).value, isTrue);
    });

    testWidgets('a refused permission leaves it off with the reason and '
        'the button to the system settings', (tester) async {
      scheduler
        ..permission = false
        ..grantsOnRequest = false;
      await pump(tester, location: _settingsPath);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(notification.shown, isNull);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(find.text(vi.quickNotificationDeniedHelper), findsOneWidget);
      expect(openSettings, findsOneWidget);

      await tester.tap(openSettings);
      await tester.pump();
      expect(notification.settingsOpened, 1);
    });

    testWidgets('a blocked channel counts as denied', (tester) async {
      notification.allowed = false;
      await pump(tester, location: _settingsPath);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(notification.shown, isNull);
      expect(openSettings, findsOneWidget);
    });

    testWidgets('turning it off removes it', (tester) async {
      notification.enabled = true;
      await pump(tester, location: _settingsPath);
      expect(tester.widget<Switch>(switchOf).value, isTrue);
      notification.cancels = 0;

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(notification.cancels, 1);
      expect(notification.shown, isNull);
      expect(tester.widget<Switch>(switchOf).value, isFalse);
    });

    testWidgets('on whose permission was taken away shows off with the '
        'reason and never asks again', (tester) async {
      notification
        ..enabled = true
        ..allowed = false;
      scheduler.permission = false;
      await pump(tester, location: _settingsPath);

      expect(tester.widget<Switch>(switchOf).value, isFalse);
      expect(find.text(vi.quickNotificationDeniedHelper), findsOneWidget);
      expect(scheduler.requests, 0);
      expect(notification.shown, isNull);
    });
  });

  group('keeping it in line', () {
    testWidgets('one that is on is shown when the app opens', (tester) async {
      notification.enabled = true;
      await pump(tester);
      expect(notification.shown, isNotNull);
      expect(notification.shown!.body, vi.quickNotificationBody);
    });

    testWidgets('nothing is shown while it is off', (tester) async {
      await pump(tester);
      expect(notification.shows, isEmpty);
    });

    testWidgets('a system that blocks it shows nothing', (tester) async {
      notification
        ..enabled = true
        ..allowed = false;
      await pump(tester);
      expect(notification.shows, isEmpty);
    });

    testWidgets('a new language shows it again with the new words', (
      tester,
    ) async {
      notification.enabled = true;
      final settings = FakeUserSettingsRepository();
      await pump(tester, settings: settings);
      expect(notification.shown!.body, 'Chạm để ghi một khoản');

      settings.emit(const UserSettings(language: AppLanguage.en));
      await tester.pumpAndSettle();
      expect(notification.shown!.body, 'Tap to record a transaction');
      expect(notification.shown!.expense.text, 'Expense');
    });

    testWidgets('a viewer has none, and the switch is turned off', (
      tester,
    ) async {
      notification.enabled = true;
      await pump(tester, role: HouseholdRole.viewer);
      expect(notification.shown, isNull);
      expect(notification.enabled, isFalse);
    });

    testWidgets('a locked Recorder has none, and the switch is turned off', (
      tester,
    ) async {
      notification.enabled = true;
      await pump(
        tester,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor, writeLocked: true),
        ),
      );
      expect(notification.shown, isNull);
      expect(notification.enabled, isFalse);
    });

    testWidgets('a Recorder keeps it', (tester) async {
      notification.enabled = true;
      await pump(tester, role: HouseholdRole.editor);
      expect(notification.shown, isNotNull);
    });

    testWidgets('a role that becomes Viewer removes it', (tester) async {
      notification.enabled = true;
      final households = FakeHouseholdRepository.owner(
        testHousehold(role: HouseholdRole.editor),
      );
      await pump(tester, households: households);
      expect(notification.shown, isNotNull);

      households.emit([testHousehold(role: HouseholdRole.viewer)]);
      await tester.pumpAndSettle();
      expect(notification.shown, isNull);
      expect(notification.enabled, isFalse);
    });

    testWidgets('a household that ends removes it', (tester) async {
      notification.enabled = true;
      final households = FakeHouseholdRepository.owner();
      await pump(tester, households: households);
      expect(notification.shown, isNotNull);

      households.emit(const []);
      await tester.pumpAndSettle();
      expect(notification.shown, isNull);
      expect(notification.enabled, isFalse);
    });

    testWidgets('signing out removes it', (tester) async {
      notification.enabled = true;
      await pump(tester);
      expect(notification.shown, isNotNull);

      final signedOut = await containerOf(tester)
          .read(signOutControllerProvider.notifier)
          .signOut();
      await tester.pumpAndSettle();

      expect(signedOut, isTrue);
      expect(notification.shown, isNull);
      expect(notification.enabled, isFalse);
    });

    testWidgets('a platform without it is left alone', (tester) async {
      notification = FakeQuickNotification(supported: false, enabled: true);
      await pump(tester);
      expect(notification.shows, isEmpty);
      expect(notification.cancels, 0);
    });
  });
}
