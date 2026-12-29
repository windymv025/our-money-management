import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/impl/ads/adsense_config.dart';

/// [AdsService] of the `dev` web app without an AdSense account: a sample
/// banner drawn by the app, so the places and the accounts without ads can be
/// tried. Loads nothing from the network. Everything but the banner answers
/// "blocked", as on `prod`.
final class SampleAdsService implements AdsService {
  bool _ready = false;

  @override
  Future<void> initialize(AdRequestPolicy policy) async => _ready = true;

  @override
  Future<AdLoadResult> loadNative(AdPlacement placement) async =>
      const AdLoadFailed.blocked();

  @override
  Future<AdLoadResult> loadBanner(AdPlacement placement, double width) async {
    if (!_ready) return const AdLoadFailed.blocked();
    final size = adSenseBannerSize(width);
    if (size == null) return const AdLoadFailed(AdFailure.noFill());
    return AdLoaded(_SampleHandle(placement, size));
  }

  @override
  Widget buildView(AdHandle handle) => handle is _SampleHandle
      ? _SampleBanner(size: handle.size)
      : const SizedBox.shrink();

  @override
  Future<void> preloadInterstitial() async {}

  @override
  Future<AdShowResult> showInterstitial() async =>
      const AdShowFailed(AdFailure.blocked());

  @override
  Future<AdShowResult> showRewarded({
    required String customData,
    required String userId,
  }) async => const AdShowFailed(AdFailure.blocked());

  @override
  Future<void> dispose() async => _ready = false;
}

final class _SampleHandle implements AdHandle {
  const new(this.placement, this.size);

  @override
  final AdPlacement placement;

  final ({int width, int height}) size;

  @override
  ValueListenable<bool>? get unfilled => null;

  @override
  void dispose() {}
}

class _SampleBanner extends StatelessWidget {
  const new({required this.size});

  final ({int width, int height}) size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: size.width.toDouble(),
      height: size.height.toDouble(),
      child: ColoredBox(
        color: colors.surfaceContainerHighest,
        child: Center(
          child: FittedBox(
            child: Text(
              AppLocalizations.of(context).adSampleBanner,
              style: TextStyle(color: colors.onSurface),
            ),
          ),
        ),
      ),
    );
  }
}
