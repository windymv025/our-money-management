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
