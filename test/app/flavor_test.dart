import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/flavor.dart';

void main() {
  group('resolveFlavor', () {
    test('reads the Android --flavor value', () {
      expect(resolveFlavor(buildFlavor: 'dev', dartDefine: null), Flavor.dev);
      expect(resolveFlavor(buildFlavor: 'prod', dartDefine: ''), Flavor.prod);
    });

    test('reads the web FLAVOR dart-define', () {
      expect(resolveFlavor(buildFlavor: null, dartDefine: 'prod'), Flavor.prod);
      expect(resolveFlavor(buildFlavor: null, dartDefine: 'dev'), Flavor.dev);
    });

    test('accepts both when they agree', () {
      expect(
        resolveFlavor(buildFlavor: 'prod', dartDefine: 'prod'),
        Flavor.prod,
      );
    });

    test('throws StateError when the flavor is missing', () {
      expect(
        () => resolveFlavor(buildFlavor: null, dartDefine: null),
        throwsStateError,
      );
      expect(
        () => resolveFlavor(buildFlavor: '', dartDefine: ' '),
        throwsStateError,
      );
    });

    test('throws StateError when the flavor is unknown', () {
      expect(
        () => resolveFlavor(buildFlavor: null, dartDefine: 'staging'),
        throwsStateError,
      );
      expect(
        () => resolveFlavor(buildFlavor: 'Prod', dartDefine: null),
        throwsStateError,
      );
    });

    test('throws StateError when --flavor and FLAVOR disagree', () {
      expect(
        () => resolveFlavor(buildFlavor: 'dev', dartDefine: 'prod'),
        throwsStateError,
      );
    });
  });

  test('the Android application ID of each flavor, as in build.gradle.kts', () {
    expect(applicationIdOf(Flavor.prod), 'com.ourmoney.app');
    expect(applicationIdOf(Flavor.dev), 'com.ourmoney.app.dev');
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    final id = RegExp('applicationId = "([^"]+)"').firstMatch(gradle)!;
    final suffix = RegExp('applicationIdSuffix = "([^"]+)"')
        .firstMatch(gradle)!;
    expect(applicationIdOf(Flavor.prod), id.group(1));
    expect(applicationIdOf(Flavor.dev), '${id.group(1)}${suffix.group(1)}');
  });

  test('the Google Play page of each flavor', () {
    expect(
      playStoreListing(Flavor.prod).toString(),
      'https://play.google.com/store/apps/details?id=com.ourmoney.app',
    );
    expect(
      playStoreListing(Flavor.dev).toString(),
      'https://play.google.com/store/apps/details?id=com.ourmoney.app.dev',
    );
  });

  group('webOriginOf', () {
    test('dev: the dev web app', () {
      expect(
        webOriginOf(Flavor.dev),
        Uri.parse('https://ourmoney-dev.wmv.io.vn'),
      );
    });

    test('prod: the prod web app, also with a blank WEB_ORIGIN', () {
      final prod = Uri.parse('https://ourmoney.wmv.io.vn');
      expect(webOriginOf(Flavor.prod), prod);
      expect(webOriginOf(Flavor.prod, define: '  '), prod);
    });

    test('WEB_ORIGIN wins for both flavors', () {
      for (final flavor in Flavor.values) {
        expect(
          webOriginOf(flavor, define: ' https://ourmoney.example '),
          Uri.parse('https://ourmoney.example'),
        );
      }
    });
  });

  group('ga4LinkOf', () {
    test('without a define it is the Google Analytics home, for both', () {
      for (final flavor in Flavor.values) {
        expect(ga4LinkOf(flavor, define: ''), ga4HomeUrl);
        expect(ga4LinkOf(flavor, define: '  '), ga4HomeUrl);
      }
    });

    test('an https define is the link', () {
      expect(
        ga4LinkOf(
          Flavor.prod,
          define: ' https://analytics.google.com/analytics/web/#/p123/reports ',
        ),
        Uri.parse('https://analytics.google.com/analytics/web/#/p123/reports'),
      );
    });

    test('a define that is not an https address is ignored', () {
      expect(ga4LinkOf(Flavor.dev, define: 'javascript:alert(1)'), ga4HomeUrl);
      expect(ga4LinkOf(Flavor.dev, define: 'http://example.com'), ga4HomeUrl);
      expect(ga4LinkOf(Flavor.dev, define: 'not a url'), ga4HomeUrl);
    });
  });

  group('playConsoleLinkOf and revenueCatLinkOf', () {
    test('without a define they are the home pages', () {
      for (final flavor in Flavor.values) {
        expect(playConsoleLinkOf(flavor, define: ''), playConsoleHomeUrl);
        expect(revenueCatLinkOf(flavor, define: ' '), revenueCatHomeUrl);
      }
    });

    test('an https define is the link', () {
      expect(
        playConsoleLinkOf(
          Flavor.prod,
          define: 'https://play.google.com/console/u/0/developers/1/app/2',
        ),
        Uri.parse('https://play.google.com/console/u/0/developers/1/app/2'),
      );
      expect(
        revenueCatLinkOf(
          Flavor.dev,
          define: 'https://app.revenuecat.com/projects/abc',
        ),
        Uri.parse('https://app.revenuecat.com/projects/abc'),
      );
    });

    test('a define that is not an https address is ignored', () {
      expect(
        playConsoleLinkOf(Flavor.dev, define: 'javascript:alert(1)'),
        playConsoleHomeUrl,
      );
      expect(
        revenueCatLinkOf(Flavor.dev, define: 'http://example.com'),
        revenueCatHomeUrl,
      );
    });
  });
}
