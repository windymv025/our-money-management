import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/quick_notification/quick_notification_controller.dart';
import 'package:our_money/services/impl/notifications/method_channel_quick_notification.dart';

const _channel = MethodChannel('test/quick_notification');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  var flag = true;
  var fail = false;

  setUp(() {
    calls.clear();
    flag = true;
    fail = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          if (fail) throw PlatformException(code: 'boom');
          return switch (call.method) {
            'isEnabled' || 'isAllowedBySystem' => flag,
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  const notification = MethodChannelQuickNotification(channel: _channel);

  test('talks on the channel MainActivity listens on', () {
    expect(
      quickNotificationChannel.name,
      'com.ourmoney.app/quick_notification',
    );
  });

  test('is supported', () {
    expect(notification.isSupported, isTrue);
  });

  test('show sends the JSON of the data', () async {
    final data = quickNotificationDataFor(AppLanguage.vi);
    await notification.show(data);
    expect(calls.single.method, 'show');
    expect(calls.single.arguments, data.toJsonString());
  });

  test('cancel and openSystemSettings call the native side', () async {
    await notification.cancel();
    await notification.openSystemSettings();
    expect(calls.map((c) => c.method), ['cancel', 'openSystemSettings']);
  });

  test('the flags are what the native side says', () async {
    expect(await notification.isEnabled(), isTrue);
    expect(await notification.isAllowedBySystem(), isTrue);
    flag = false;
    expect(await notification.isEnabled(), isFalse);
    expect(await notification.isAllowedBySystem(), isFalse);
  });

  test('a native side that fails never throws', () async {
    fail = true;
    expect(await notification.isEnabled(), isFalse);
    expect(await notification.isAllowedBySystem(), isFalse);
    await notification.show(quickNotificationDataFor(AppLanguage.en));
    await notification.cancel();
    await notification.openSystemSettings();
  });
}
