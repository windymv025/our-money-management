import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart';

void main() {
  test('the Emulator options use a well-formed made-up API key', () {
    // The Android Functions SDK checks the shape of the key, even for the
    // Emulator: `A` and 38 more word characters.
    expect(
      RegExp(r'^A[\w-]{38}$').hasMatch(emulatorFirebaseOptions.apiKey),
      isTrue,
    );
    expect(emulatorFirebaseOptions.apiKey, emulatorApiKey);
    expect(emulatorFirebaseOptions.projectId, startsWith('demo-'));
  });

  group('projectOptionsFor', () {
    for (final isWeb in [false, true]) {
      final platform = isWeb ? 'web' : 'Android';

      test('dev on $platform uses project ourmoney-dev', () {
        final options = projectOptionsFor(Flavor.dev, isWeb: isWeb);

        expect(options.projectId, 'ourmoney-dev');
        expect(options.appId, contains(isWeb ? ':web:' : ':android:'));
      });

      test('prod on $platform uses project ourmoney-prod', () {
        final options = projectOptionsFor(Flavor.prod, isWeb: isWeb);

        expect(options.projectId, 'ourmoney-prod');
        expect(options.appId, contains(isWeb ? ':web:' : ':android:'));
      });
    }
  });
}
