import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart';

void main() {
  group('appCheckProviderFor', () {
    test('Android dev uses the debug provider', () {
      expect(
        appCheckProviderFor(
          flavor: Flavor.dev,
          isWeb: false,
          recaptchaSiteKey: '',
        ),
        AppCheckChoice.androidDebug,
      );
    });

    test('Android prod uses Play Integrity', () {
      expect(
        appCheckProviderFor(
          flavor: Flavor.prod,
          isWeb: false,
          recaptchaSiteKey: 'key',
        ),
        AppCheckChoice.androidPlayIntegrity,
      );
    });

    test('web with a site key uses reCAPTCHA Enterprise on both flavors', () {
      for (final flavor in Flavor.values) {
        expect(
          appCheckProviderFor(
            flavor: flavor,
            isWeb: true,
            recaptchaSiteKey: ' key ',
          ),
          AppCheckChoice.webRecaptchaEnterprise,
        );
      }
    });

    test('web dev without a site key uses the debug provider', () {
      expect(
        appCheckProviderFor(
          flavor: Flavor.dev,
          isWeb: true,
          recaptchaSiteKey: '  ',
        ),
        AppCheckChoice.webDebug,
      );
    });

    test('web prod without a site key throws a StateError', () {
      expect(
        () => appCheckProviderFor(
          flavor: Flavor.prod,
          isWeb: true,
          recaptchaSiteKey: ' ',
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('RECAPTCHA_SITE_KEY'),
          ),
        ),
      );
    });
  });
}
