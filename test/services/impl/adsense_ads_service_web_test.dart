@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/impl/ads/adsense_ads_service.dart';
import 'package:our_money/services/impl/ads/adsense_config.dart';
import 'package:web/web.dart' as web;

const _config = AdSenseConfig(
  client: 'ca-pub-1234567890123456',
  bannerSlot: '1234567890',
);

/// Stands in for Google's script: nothing here calls Google.
const _emptyScript = 'data:text/javascript,void(0)';

AdSenseAdsService _service([String script = _emptyScript]) =>
    AdSenseAdsService(config: _config, testAds: true, scriptUrl: script);

int _scripts() => web.document.querySelectorAll('script[src^="data:"]').length;

Future<AdLoadResult> _load(AdsService service) =>
    service.loadBanner(AdPlacement.bannerReports, 390);

void main() {
  tearDown(() {
    final scripts = web.document.querySelectorAll('script[src^="data:"]');
    for (var i = scripts.length - 1; i >= 0; i--) {
      (scripts.item(i)! as web.Element).remove();
    }
    globalContext.delete('adsbygoogle'.toJS);
  });

  test('adds no script before a banner is asked for', () async {
    final service = _service();
    expect(await _load(service), isA<AdLoadFailed>());
    await service.initialize(AdRequestPolicy());
    await service.loadNative(AdPlacement.homeNative);
    await service.preloadInterstitial();

    expect(_scripts(), 0);
  });

  test('adds the script once and asks for non-personalized ads', () async {
    final service = _service();
    await service.initialize(AdRequestPolicy());

    expect(await _load(service), isA<AdLoaded>());
    expect(await _load(service), isA<AdLoaded>());

    expect(_scripts(), 1);
    final queue = globalContext.getProperty<JSObject>('adsbygoogle'.toJS);
    expect(
      queue.getProperty<JSNumber>('requestNonPersonalizedAds'.toJS).toDartInt,
      1,
    );
  });

  test('a blocked script fails the load, is removed and tried again', () async {
    // Not a well-formed data URL: the browser reports an error at once.
    final failing = _service('data:invalid');
    await failing.initialize(AdRequestPolicy());

    expect(await _load(failing), isA<AdLoadFailed>());
    expect(_scripts(), 0);
  });

  test('dispose releases the banners and blocks new ones', () async {
    final service = _service();
    await service.initialize(AdRequestPolicy());
    final handle = (await _load(service) as AdLoaded).handle;
    await service.dispose();

    expect(service.buildView(handle), isA<SizedBox>());
    expect((service.buildView(handle) as SizedBox).child, isNull);
    expect(await _load(service), isA<AdLoadFailed>());
  });
}
