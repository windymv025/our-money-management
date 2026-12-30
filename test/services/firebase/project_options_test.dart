import 'dart:io';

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

  test('web signs in on the address of the app, served by its Worker', () {
    // `firebaseapp.com` is blocked by some networks.
    for (final (flavor, address, config) in [
      (Flavor.dev, 'ourmoney-dev.wmv.io.vn', 'wrangler.jsonc'),
      (Flavor.prod, 'ourmoney.wmv.io.vn', 'wrangler.prod.jsonc'),
    ]) {
      final options = projectOptionsFor(flavor, isWeb: true);
      final worker = File(config).readAsStringSync();

      expect(options.authDomain, address);
      expect(worker, contains('"pattern": "$address"'));
      expect(
        worker,
        contains(
          '"FIREBASE_AUTH_HOST": "${options.projectId}.firebaseapp.com"',
        ),
      );
      expect(worker, contains('"run_worker_first": ["/__/auth/*"'));
    }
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
