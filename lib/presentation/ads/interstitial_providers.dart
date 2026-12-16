import 'dart:async';

import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState, WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/ads/interstitial_rules.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'interstitial_providers.g.dart';

/// The location of the screen the app shows now (`/book`, `/transaction/...`).
typedef LocationReader = String Function();

/// Reads the router's current location. Tests override it.
@Riverpod(keepAlive: true)
LocationReader currentLocationReader(Ref ref) =>
    () => ref
        .read(routerProvider)
        .routerDelegate
        .currentConfiguration
        .uri
        .toString();

/// A moment after the form closes, when the router already shows the screen
/// below it.
const Duration interstitialSettleDelay = Duration(milliseconds: 50);

/// Whether an interstitial may be loaded and shown now: the gate allows ads
/// and both `ads_enabled` and `ads_interstitial_enabled` are on.
@Riverpod(keepAlive: true)
bool interstitialsOn(Ref ref) =>
    ref.watch(adsEligibilityProvider).isAllowed &&
    ref.watch(
      adsConfigProvider.select(
        (config) => config.enabled && config.interstitialEnabled,
      ),
    );

/// Keeps one video loaded ahead of time while interstitials are on: at once,
/// whenever the app comes back to the foreground, and after each show (see
/// [InterstitialAfterSave]). Watched by the root widget.
@Riverpod(keepAlive: true)
void interstitialPreloader(Ref ref) {
  void preload() {
    if (!ref.mounted || !ref.read(interstitialsOnProvider)) return;
    unawaited(ref.read(adsServiceProvider).preloadInterstitial());
  }

  final lifecycle = AppLifecycleListener(onResume: preload);
  ref
    ..onDispose(lifecycle.dispose)
    ..listen(interstitialsOnProvider, (_, on) {
      if (on) preload();
    }, fireImmediately: true);
}

/// The interstitial that may follow a save of a new transaction (Story 17.4,
/// AD-32): after the "Đã lưu" snackbar has shown for
/// `ads_interstitial_snackbar_ms`, on the screen the form closed onto.
///
/// It never waits for a video and never blocks the save: the write is
/// finished before `afterSave` is called. Nothing it keeps carries ledger
/// data: counters and a time only.
@Riverpod(keepAlive: true)
InterstitialAfterSave interstitialAfterSave(Ref ref) {
  final controller = InterstitialAfterSave._(ref);
  ref.onDispose(controller._dispose);
  return controller;
}

/// See [interstitialAfterSaveProvider].
final class InterstitialAfterSave {
  new _(this._ref) {
    _lifecycle = AppLifecycleListener(
      onHide: cancel,
      onPause: cancel,
      onInactive: cancel,
    );
  }

  final Ref _ref;
  late final AppLifecycleListener _lifecycle;
  int _token = 0;

  void _dispose() {
    _token++;
    _lifecycle.dispose();
  }

  /// Drops the video that waits behind a snackbar: the user opened S11
  /// again, left the screen, locked the app or sent it to the background.
  void cancel() => _token++;

  /// Called by S11 once the transaction of [event] is written and the form
  /// is closing. [isCopy]: the form was opened as a copy.
  void afterSave(SaveEvent event, {bool isCopy = false}) {
    if (isCopy || !event.isValid) return;
    if (!_ref.read(interstitialsOnProvider)) return;
    final token = ++_token;
    unawaited(_run(event, token));
  }

  bool _live(int token) => _ref.mounted && token == _token;

  Future<void> _run(SaveEvent saved, int token) async {
    final uid = _ref.read(authStateProvider).value?.uid;
    final household = _ref.read(currentHouseholdProvider).value;
    if (uid == null || household == null) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final event = SaveEvent(
      isNew: saved.isNew,
      source: saved.source,
      online: saved.online,
      saveAndContinue: saved.saveAndContinue,
      inForeground:
          saved.inForeground &&
          (lifecycle == null || lifecycle == AppLifecycleState.resumed),
    );
    final config = _ref.read(adsConfigProvider);
    final now = _ref.read(appClockProvider)();
    final store = _ref.read(adsStateStoreProvider);
    final state = await store.read(uid);
    if (!_live(token)) return;
    final outcome = interstitialDecision(
      state,
      event,
      config,
      now,
      householdCreatedAt: household.createdAt,
    );
    if (outcome.state != state) await store.write(uid, outcome.state);
    if (outcome.decision is! InterstitialShow || !_live(token)) return;

    final location = _ref.read(currentLocationReaderProvider);
    await Future<void>.delayed(interstitialSettleDelay);
    if (!_live(token)) return;
    final screen = location();
    final wait =
        Duration(milliseconds: config.interstitialSnackbarMs) -
        interstitialSettleDelay;
    await Future<void>.delayed(wait);
    if (!_live(token) ||
        screen.startsWith('/transaction/') ||
        location() != screen ||
        !_ref.read(interstitialsOnProvider) ||
        _ref.read(appLockControllerProvider).locked) {
      return;
    }
    final service = _ref.read(adsServiceProvider);
    // No video loaded yet: skip this time, without waiting and without
    // counting it as shown.
    final result = await service.showInterstitial();
    switch (result) {
      case AdShown() || AdDismissed():
        await _recordShown(uid);
        if (_ref.mounted) {
          final analytics = _ref.read(analyticsServiceProvider);
          for (final event in [AdEvent.shown, AdEvent.closed]) {
            unawaited(
              analytics.logAdEvent(
                event,
                placement: AdPlacement.interstitialAfterSave,
              ),
            );
          }
        }
      case AdShowFailed(:final failure):
        unawaited(
          _ref
              .read(analyticsServiceProvider)
              .logAdEvent(
                AdEvent.failed,
                placement: AdPlacement.interstitialAfterSave,
                reason: failure.reason.key,
              ),
        );
    }
    if (_ref.mounted) unawaited(service.preloadInterstitial());
  }

  /// Writes "shown" over the latest state, so a save counted meanwhile is
  /// not lost.
  Future<void> _recordShown(String uid) async {
    if (!_ref.mounted) return;
    final store = _ref.read(adsStateStoreProvider);
    final latest = await store.read(uid);
    await store.write(
      uid,
      interstitialShown(latest, _ref.read(appClockProvider)()),
    );
  }
}
