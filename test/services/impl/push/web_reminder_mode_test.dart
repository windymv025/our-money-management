import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/impl/push/web_reminder_mode.dart';
import 'package:our_money/services/reminder_scheduler.dart';

const String _desktopChrome =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36';

String _iphone(String os) =>
    'Mozilla/5.0 (iPhone; CPU iPhone OS $os like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 '
    'Safari/604.1';

ReminderMode _mode(
  String userAgent, {
  bool standalone = false,
  bool pushApiPresent = true,
  bool vapidConfigured = true,
}) => webReminderMode(
  userAgent: userAgent,
  standalone: standalone,
  pushApiPresent: pushApiPresent,
  vapidConfigured: vapidConfigured,
);

void main() {
  group('webReminderMode', () {
    test('a build without a Web Push key has no reminder', () {
      expect(_mode(_desktopChrome, vapidConfigured: false), ReminderMode.none);
    });

    test('a browser with push can have the reminder', () {
      expect(_mode(_desktopChrome), ReminderMode.webPush);
    });

    test('a browser without push says it cannot', () {
      expect(
        _mode(_desktopChrome, pushApiPresent: false),
        ReminderMode.unsupportedBrowser,
      );
    });

    test('Safari in an iPhone tab must add the app to the Home Screen', () {
      expect(_mode(_iphone('17_2')), ReminderMode.needsHomeScreen);
      expect(_mode(_iphone('16_4')), ReminderMode.needsHomeScreen);
    });

    test('the Home Screen app on iOS 16.4 or later can have it', () {
      expect(_mode(_iphone('17_2'), standalone: true), ReminderMode.webPush);
      expect(_mode(_iphone('16_4'), standalone: true), ReminderMode.webPush);
    });

    test('iOS before 16.4 never can, in a tab or on the Home Screen', () {
      for (final os in ['16_3', '15_8', '14_0']) {
        expect(_mode(_iphone(os)), ReminderMode.unsupportedBrowser, reason: os);
        expect(
          _mode(_iphone(os), standalone: true),
          ReminderMode.unsupportedBrowser,
          reason: os,
        );
      }
    });

    test('an iOS version that is not in the user agent counts as too old', () {
      expect(
        _mode('Mozilla/5.0 (iPhone) Safari/604.1'),
        ReminderMode.unsupportedBrowser,
      );
    });

    test('iOS with no push API on the Home Screen says it cannot', () {
      expect(
        _mode(_iphone('17_2'), standalone: true, pushApiPresent: false),
        ReminderMode.unsupportedBrowser,
      );
    });
  });

  group('iosSupportsWebPush', () {
    test('16.4 and later', () {
      expect(iosSupportsWebPush(_iphone('16_4')), isTrue);
      expect(iosSupportsWebPush(_iphone('16_4_1')), isTrue);
      expect(iosSupportsWebPush(_iphone('18_0')), isTrue);
      expect(iosSupportsWebPush(_iphone('16_3_1')), isFalse);
      expect(iosSupportsWebPush(_iphone('15_8')), isFalse);
    });
  });
}
