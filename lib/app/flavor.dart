import 'package:flutter/services.dart' show appFlavor;

/// The environment the app runs against (AD-16).
enum Flavor {
  /// Test environment, Firebase project `dev`.
  dev,

  /// Production, Firebase project `prod`.
  prod,
}

/// The `--dart-define=FLAVOR=…` value. Web builds have no `--flavor`, so they
/// pass the flavor this way.
const String _flavorDefine = String.fromEnvironment('FLAVOR');

/// Returns the flavor this build was made for.
///
/// Android builds use `--flavor`; web builds use `--dart-define=FLAVOR=…`.
/// Throws a [StateError] when the flavor is missing or unknown, or when both
/// are given and disagree.
Flavor currentFlavor() =>
    resolveFlavor(buildFlavor: appFlavor, dartDefine: _flavorDefine);

/// Resolves the flavor from the `--flavor` value [buildFlavor] and the
/// `FLAVOR` dart-define [dartDefine].
Flavor resolveFlavor({
  required String? buildFlavor,
  required String? dartDefine,
}) {
  final fromBuild = _normalize(buildFlavor);
  final fromDefine = _normalize(dartDefine);
  if (fromBuild != null && fromDefine != null && fromBuild != fromDefine) {
    throw StateError(
      'Flavor mismatch: --flavor $fromBuild but FLAVOR=$fromDefine.',
    );
  }
  final value = fromBuild ?? fromDefine;
  if (value == null) {
    throw StateError(
      'No flavor. Build with --flavor dev|prod on Android or '
      '--dart-define=FLAVOR=dev|prod on web.',
    );
  }
  for (final flavor in Flavor.values) {
    if (flavor.name == value) return flavor;
  }
  throw StateError('Unknown flavor "$value". Expected dev or prod.');
}

String? _normalize(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// The Android application ID of [flavor] (`android/app/build.gradle.kts`:
/// `com.ourmoney.app`, plus `.dev` for `dev`).
String applicationIdOf(Flavor flavor) => switch (flavor) {
  Flavor.dev => 'com.ourmoney.app.dev',
  Flavor.prod => 'com.ourmoney.app',
};

/// The Google Play page of the app of [flavor], where S7 sends Android users
/// to update.
Uri playStoreListing(Flavor flavor) => Uri.https(
  'play.google.com',
  '/store/apps/details',
  {'id': applicationIdOf(flavor)},
);

/// The `--dart-define=WEB_ORIGIN=…` value: the address of the web app that
/// invite links lead to, for builds that are not on the web.
const String _webOriginDefine = String.fromEnvironment('WEB_ORIGIN');

/// The web app of `dev` (Cloudflare Workers).
const String devWebOrigin = 'https://ourmoney-dev.wmv.io.vn';

/// The web app of `prod` (Cloudflare Workers).
const String prodWebOrigin = 'https://ourmoney.wmv.io.vn';

/// The address of the web app of [flavor] that invite links lead to, for an
/// app that does not run on the web: [define] (the `WEB_ORIGIN`
/// dart-define) when given, otherwise [devWebOrigin] or [prodWebOrigin].
Uri webOriginOf(Flavor flavor, {String define = _webOriginDefine}) {
  final given = _normalize(define);
  if (given != null) return Uri.parse(given);
  return switch (flavor) {
    Flavor.dev => Uri.parse(devWebOrigin),
    Flavor.prod => Uri.parse(prodWebOrigin),
  };
}

/// Path of the privacy policy page on the web app (`web/privacy/index.html`,
/// Story 5.5).
const String privacyPolicyPath = '/privacy/';

/// The privacy policy page of the web app at [origin]
/// (`<origin>/privacy/`), or `null` without an origin.
Uri? defaultPrivacyPolicyUrl(Uri? origin) => origin?.resolve(privacyPolicyPath);

/// The `--dart-define=GA4_URL_DEV=…` value: the Google Analytics 4 page of
/// the `dev` project.
const String _ga4UrlDevDefine = String.fromEnvironment('GA4_URL_DEV');

/// The `--dart-define=GA4_URL_PROD=…` value: the Google Analytics 4 page of
/// the `prod` project.
const String _ga4UrlProdDefine = String.fromEnvironment('GA4_URL_PROD');

/// The Google Analytics home, where the user picks the property when a build
/// has no link of its own.
final Uri ga4HomeUrl = Uri.parse('https://analytics.google.com/analytics/web/');

/// The Google Analytics 4 page of [flavor] (Story 18.4, AD-34): [define] (the
/// `GA4_URL_DEV` or `GA4_URL_PROD` dart-define of the build, per flavor) when
/// it is a web address, otherwise [ga4HomeUrl]. The app never calls GA4; the
/// admin overview only opens this link.
Uri ga4LinkOf(Flavor flavor, {String? define}) {
  final given = _normalize(
    define ??
        switch (flavor) {
          Flavor.dev => _ga4UrlDevDefine,
          Flavor.prod => _ga4UrlProdDefine,
        },
  );
  final uri = given == null ? null : Uri.tryParse(given);
  if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) return uri;
  return ga4HomeUrl;
}

/// The `--dart-define=PLAY_CONSOLE_URL_DEV=…` value: the Play Console page
/// of the `dev` app.
const String _playConsoleUrlDevDefine = String.fromEnvironment(
  'PLAY_CONSOLE_URL_DEV',
);

/// The `--dart-define=PLAY_CONSOLE_URL_PROD=…` value: the Play Console page
/// of the `prod` app.
const String _playConsoleUrlProdDefine = String.fromEnvironment(
  'PLAY_CONSOLE_URL_PROD',
);

/// The Play Console home, where the admin picks the app when a build has no
/// link of its own.
final Uri playConsoleHomeUrl = Uri.parse('https://play.google.com/console');

/// The Play Console page of [flavor] (Story 18.5, AD-34): [define] (the
/// `PLAY_CONSOLE_URL_DEV` or `PLAY_CONSOLE_URL_PROD` dart-define of the
/// build, per flavor) when it is a web address, otherwise
/// [playConsoleHomeUrl]. The admin page of a store source only opens it.
Uri playConsoleLinkOf(Flavor flavor, {String? define}) => _webLinkOf(
  define ??
      switch (flavor) {
        Flavor.dev => _playConsoleUrlDevDefine,
        Flavor.prod => _playConsoleUrlProdDefine,
      },
  playConsoleHomeUrl,
);

/// The `--dart-define=REVENUECAT_URL_DEV=…` value: the RevenueCat page of
/// the `dev` project.
const String _revenueCatUrlDevDefine = String.fromEnvironment(
  'REVENUECAT_URL_DEV',
);

/// The `--dart-define=REVENUECAT_URL_PROD=…` value: the RevenueCat page of
/// the `prod` project.
const String _revenueCatUrlProdDefine = String.fromEnvironment(
  'REVENUECAT_URL_PROD',
);

/// The RevenueCat dashboard, where the admin picks the project when a build
/// has no link of its own.
final Uri revenueCatHomeUrl = Uri.parse('https://app.revenuecat.com');

/// The RevenueCat page of [flavor] (Story 18.5, AD-34): [define] (the
/// `REVENUECAT_URL_DEV` or `REVENUECAT_URL_PROD` dart-define of the build)
/// when it is a web address, otherwise [revenueCatHomeUrl].
Uri revenueCatLinkOf(Flavor flavor, {String? define}) => _webLinkOf(
  define ??
      switch (flavor) {
        Flavor.dev => _revenueCatUrlDevDefine,
        Flavor.prod => _revenueCatUrlProdDefine,
      },
  revenueCatHomeUrl,
);

Uri _webLinkOf(String define, Uri fallback) {
  final given = _normalize(define);
  final uri = given == null ? null : Uri.tryParse(given);
  if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) return uri;
  return fallback;
}
