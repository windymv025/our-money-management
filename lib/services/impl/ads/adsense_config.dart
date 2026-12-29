import 'package:meta/meta.dart';

/// The AdSense account and ad unit of the web banner (AD-32). Not secret:
/// build-time constants, never Remote Config.
@immutable
final class AdSenseConfig {
  /// Creates the configuration.
  const new({required this.client, required this.bannerSlot});

  /// The values of `--dart-define=ADSENSE_CLIENT` and `ADSENSE_SLOT_BANNER`;
  /// empty until the AdSense account has them (docs/ads.md).
  static const AdSenseConfig fromEnvironment = AdSenseConfig(
    client: String.fromEnvironment('ADSENSE_CLIENT'),
    bannerSlot: String.fromEnvironment('ADSENSE_SLOT_BANNER'),
  );

  static final RegExp _client = RegExp(r'^ca-pub-\d{10,20}$');
  static final RegExp _slot = RegExp(r'^\d{6,20}$');

  /// The publisher ID, `ca-pub-` and digits.
  final String client;

  /// The ID of the banner's ad unit, digits only.
  final String bannerSlot;

  /// Whether both values have the form AdSense gives them. Nothing of Google
  /// is loaded otherwise.
  bool get isValid => _client.hasMatch(client) && _slot.hasMatch(bannerSlot);
}

/// The size of the banner for a strip of [width] logical pixels: the largest
/// standard size that fits and stays within the 64 px of `ad-banner-slot`.
/// `null` when none fits.
({int width, int height})? adSenseBannerSize(double width) {
  if (!width.isFinite) return null;
  if (width >= 468) return (width: 468, height: 60);
  if (width >= 320) return (width: 320, height: 50);
  return null;
}
