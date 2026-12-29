import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/consent/consent.dart';

import '../support/fake_consent_repository.dart';

final Uri _configured = Uri.parse('https://ourmoney.example/chinh-sach');

void main() {
  group('defaultPrivacyPolicyUrl', () {
    test('is /privacy/ on the origin', () {
      expect(
        defaultPrivacyPolicyUrl(Uri.parse('https://ourmoney.test')),
        Uri.parse('https://ourmoney.test/privacy/'),
      );
      expect(
        defaultPrivacyPolicyUrl(Uri.parse(devWebOrigin)),
        Uri.parse('https://ourmoney-dev.wmv.io.vn/privacy/'),
      );
    });

    test('is null without an origin', () {
      expect(defaultPrivacyPolicyUrl(null), isNull);
    });
  });

  group('privacyPolicyUrlProvider', () {
    Future<Uri?> urlFor({
      required Flavor flavor,
      bool isWeb = false,
      Uri? configured,
      Uri? webOrigin,
    }) async {
      final container = ProviderContainer(
        overrides: [
          flavorProvider.overrideWithValue(flavor),
          isWebProvider.overrideWithValue(isWeb),
          consentStateProvider.overrideWith(
            (ref) => Stream.value(
              acceptedConsent(policy: PolicyInfo(privacyPolicyUrl: configured)),
            ),
          ),
          if (webOrigin != null)
            inviteLinkOriginProvider.overrideWithValue(webOrigin),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        privacyPolicyUrlProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      await container.read(consentStateProvider.future);
      final url = container.read(privacyPolicyUrlProvider);
      return url;
    }

    test('the configured address wins', () async {
      expect(
        await urlFor(flavor: Flavor.dev, configured: _configured),
        _configured,
      );
      expect(
        await urlFor(flavor: Flavor.prod, configured: _configured),
        _configured,
      );
    });

    test('web: the privacy page of the page origin', () async {
      expect(
        await urlFor(
          flavor: Flavor.prod,
          isWeb: true,
          webOrigin: Uri.parse('https://ourmoney.test'),
        ),
        Uri.parse('https://ourmoney.test/privacy/'),
      );
    });

    test('Android dev: the privacy page of the dev web app', () async {
      expect(
        await urlFor(flavor: Flavor.dev),
        Uri.parse('https://ourmoney-dev.wmv.io.vn/privacy/'),
      );
    });

    test('Android prod: the privacy page of the prod web app', () async {
      expect(
        await urlFor(flavor: Flavor.prod),
        Uri.parse('https://ourmoney.wmv.io.vn/privacy/'),
      );
    });
  });
}
