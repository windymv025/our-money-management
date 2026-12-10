import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/impl/secure_window/method_channel_secure_window.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sends setSecure to MainActivity on the agreed channel', () async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(secureWindowChannel, (call) async {
            calls.add(call);
            return null;
          });
    addTearDown(
      () => messenger.setMockMethodCallHandler(secureWindowChannel, null),
    );

    const window = MethodChannelSecureWindow();
    await window.setSecure(secure: true);
    await window.setSecure(secure: false);

    expect(secureWindowChannel.name, 'com.ourmoney.app/secure_window');
    expect(calls.map((c) => c.method), ['setSecure', 'setSecure']);
    expect(calls.map((c) => c.arguments), [true, false]);
  });

  test('without a native side it does nothing and never throws', () async {
    await const MethodChannelSecureWindow().setSecure(secure: true);
  });
}
