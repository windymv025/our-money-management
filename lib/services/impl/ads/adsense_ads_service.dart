import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, visibleForTesting;
import 'package:flutter/widgets.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/impl/ads/adsense_config.dart';
import 'package:web/web.dart' as web;

/// Where Google serves the AdSense script.
const String adSenseScriptUrl =
    'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js';

/// How long the script may take to load.
const Duration adSenseScriptTimeout = Duration(seconds: 10);

const String _viewType = 'our-money-adsense-banner';

/// Frames to wait for the ad's element to be laid out in the page.
const int _maxLayoutFrames = 120;

/// [AdsService] on Google AdSense, for the web app (AD-32, CR-4): the thin
/// banner only; native cards and videos answer "blocked".
///
/// The script of Google runs in the page of the app and can read what the
/// page holds, so it is added as late as possible: at the first
/// `loadBanner`, which the app calls only when the gate allows ads. It is
/// never added for a household without ads. A page keeps a script it has
/// loaded until it is reloaded, also after [dispose].
///
/// Every request is non-personalized. The app passes nothing of the ledger.
final class AdSenseAdsService implements AdsService {
  /// Creates the service. [testAds] marks requests as tests (`dev`).
  new({
    required this._config,
    required this._testAds,
    @visibleForTesting this._scriptUrl = adSenseScriptUrl,
  });

  final AdSenseConfig _config;
  final bool _testAds;
  final String _scriptUrl;

  static final Map<int, _AdSenseHandle> _handles = {};
  static int _nextId = 0;
  static bool _registered = false;

  bool _ready = false;
  Future<bool>? _script;

  // Bumped by dispose(): a load that started before it must not show.
  int _epoch = 0;

  @override
  Future<void> initialize(AdRequestPolicy policy) async => _ready = true;

  @override
  Future<AdLoadResult> loadNative(AdPlacement placement) async =>
      const AdLoadFailed.blocked();

  @override
  Future<AdLoadResult> loadBanner(AdPlacement placement, double width) async {
    if (!_ready) return const AdLoadFailed.blocked();
    if (!_config.isValid) return const AdLoadFailed(AdFailure.error());
    final size = adSenseBannerSize(width);
    if (size == null) return const AdLoadFailed(AdFailure.noFill());
    final epoch = _epoch;
    final loaded = await (_script ??= _addScript());
    if (!loaded) {
      _script = null;
      return const AdLoadFailed(AdFailure.error());
    }
    if (epoch != _epoch) return const AdLoadFailed.blocked();
    _register();
    final id = _nextId++;
    final handle = _AdSenseHandle(
      id: id,
      placement: placement,
      size: size,
      createElement: () => _createElement(size),
    );
    _handles[id] = handle;
    return AdLoaded(handle);
  }

  @override
  Widget buildView(AdHandle handle) {
    if (handle is! _AdSenseHandle || handle.disposed) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: handle.size.width.toDouble(),
      height: handle.size.height.toDouble(),
      child: HtmlElementView(
        key: ValueKey(handle.id),
        viewType: _viewType,
        creationParams: handle.id,
      ),
    );
  }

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
  Future<void> dispose() async {
    _epoch++;
    _ready = false;
    for (final handle in _handles.values.toList()) {
      handle.dispose();
    }
  }

  static void _register() {
    if (_registered) return;
    _registered = true;
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (
      int viewId, {
      Object? params,
    }) {
      final handle = _handles[params];
      return handle == null ? web.HTMLDivElement() : handle.build();
    });
  }

  /// Adds the script once. Answers whether it loaded; a script that failed
  /// is taken out, so the next load tries again.
  Future<bool> _addScript() async {
    _queue();
    final done = Completer<bool>();
    final script = web.HTMLScriptElement()
      ..async = true
      ..crossOrigin = 'anonymous'
      ..src = _scriptUrl.startsWith('data:')
          ? _scriptUrl
          : '$_scriptUrl?client=${_config.client}'
      ..onload = ((web.Event _) {
        if (!done.isCompleted) done.complete(true);
      }).toJS
      ..onerror = ((web.Event _) {
        if (!done.isCompleted) done.complete(false);
      }).toJS;
    web.document.head!.appendChild(script);
    final loaded = await done.future.timeout(
      adSenseScriptTimeout,
      onTimeout: () => false,
    );
    if (!loaded) script.remove();
    return loaded;
  }

  /// `window.adsbygoogle`, set to ask for non-personalized ads only.
  static JSObject _queue() {
    var queue = globalContext.getProperty<JSObject?>('adsbygoogle'.toJS);
    if (queue == null) {
      queue = JSArray<JSAny?>();
      globalContext.setProperty('adsbygoogle'.toJS, queue);
    }
    queue.setProperty('requestNonPersonalizedAds'.toJS, 1.toJS);
    return queue;
  }

  web.HTMLElement _createElement(({int width, int height}) size) {
    final ins = web.document.createElement('ins') as web.HTMLElement
      ..className = 'adsbygoogle'
      ..setAttribute('data-ad-client', _config.client)
      ..setAttribute('data-ad-slot', _config.bannerSlot);
    if (_testAds) ins.setAttribute('data-adtest', 'on');
    ins.style
      ..display = 'inline-block'
      ..width = '${size.width}px'
      ..height = '${size.height}px';
    return ins;
  }

  /// Asks Google for the ad of the newest `ins` in the page.
  static void _request() {
    try {
      _queue().callMethod<JSAny?>('push'.toJS, JSObject());
    } on Object {
      // The strip stays empty; the network's message is dropped.
    }
  }
}

final class _AdSenseHandle implements AdHandle {
  new({
    required this.id,
    required this.placement,
    required this.size,
    required this.createElement,
  });

  final int id;

  @override
  final AdPlacement placement;

  final ({int width, int height}) size;

  final web.HTMLElement Function() createElement;

  final ValueNotifier<bool> _unfilled = ValueNotifier(false);
  web.MutationObserver? _observer;
  bool disposed = false;

  @override
  ValueListenable<bool>? get unfilled => _unfilled;

  /// A new element of this ad: the strip that hides (an open keyboard) takes
  /// the old one out of the page, which empties it.
  web.HTMLElement build() {
    _observer?.disconnect();
    final ins = createElement();
    _observer =
        web.MutationObserver(
          ((JSArray<JSAny?> _, web.MutationObserver _) {
            if (disposed) return;
            if (ins.getAttribute('data-ad-status') == 'unfilled') {
              _unfilled.value = true;
            }
          }).toJS,
        )..observe(
          ins,
          web.MutationObserverInit(
            attributes: true,
            attributeFilter: ['data-ad-status'.toJS].toJS,
          ),
        );
    _requestWhenLaidOut(ins, 0);
    return ins;
  }

  /// AdSense measures the element, so it must be in the page with a width.
  void _requestWhenLaidOut(web.HTMLElement ins, int frame) {
    web.window.requestAnimationFrame(
      ((JSNumber _) {
        if (disposed) return;
        if (ins.isConnected && ins.offsetWidth > 0) {
          AdSenseAdsService._request();
        } else if (frame < _maxLayoutFrames) {
          _requestWhenLaidOut(ins, frame + 1);
        }
      }).toJS,
    );
  }

  @override
  void dispose() {
    if (disposed) return;
    disposed = true;
    _observer?.disconnect();
    AdSenseAdsService._handles.remove(id);
  }
}
