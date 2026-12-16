import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:our_money/app/announcement_location.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/ads/native_ad_rules.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'native_ad_providers.g.dart';

/// A place for one native ad card: Home, or the `index`th card of the Book.
typedef NativeAdSlot = ({AdPlacement placement, int index});

/// The slot of the Home card.
const NativeAdSlot homeNativeSlot = (
  placement: AdPlacement.homeNative,
  index: 0,
);

/// The slot of the `index`th Book card (0-based).
NativeAdSlot bookNativeSlot(int index) =>
    (placement: AdPlacement.bookNative, index: index);

/// When the user hid the native cards on this device (`null`: never, or the
/// time is unknown yet). Kept in the `AdsStateStore`, not synced.
@Riverpod(keepAlive: true)
class NativeAdDismissal extends _$NativeAdDismissal {
  @override
  Future<DateTime?> build() async {
    final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
    if (uid == null) return null;
    return (await ref.read(adsStateStoreProvider).read(uid)).nativeDismissedAt;
  }

  /// Hides the native cards from now on.
  Future<void> dismiss() async {
    final uid = ref.read(authStateProvider).value?.uid;
    final now = ref.read(appClockProvider)();
    state = AsyncData(now);
    if (uid == null) return;
    final store = ref.read(adsStateStoreProvider);
    await store.write(
      uid,
      (await store.read(uid)).copyWith(nativeDismissedAt: now),
    );
  }
}

/// Whether the "Bỏ quảng cáo" link shows under a card: only once the Plan
/// screen exists. Tests override it.
@Riverpod(keepAlive: true)
bool removeAdsAvailable(Ref ref) => planScreenExists;

/// Whether native cards may show now: the gate allows ads and the cards are
/// not hidden on this device. Not visible while the hidden time is unknown,
/// so a card never flashes up and goes.
@Riverpod(keepAlive: true)
bool nativeAdsVisible(Ref ref) {
  if (!ref.watch(adsEligibilityProvider).isAllowed) return false;
  final dismissal = ref.watch(nativeAdDismissalProvider);
  if (!dismissal.hasValue) return false;
  return nativeAdVisible(
    dismissedAt: dismissal.value,
    now: ref.watch(appClockProvider)(),
    dismissHours: ref.watch(
      adsConfigProvider.select((config) => config.nativeDismissHours),
    ),
  );
}

/// The native ads loaded ahead of time, one per [NativeAdSlot]. A screen takes
/// the ad of its slot once, when it is built: an ad that loads later waits
/// for the next build, so nothing is inserted into a screen being read.
///
/// Loads start when native cards may show and the slot's switch is on; every
/// ad is released when they may not, or the user hides them.
@Riverpod(keepAlive: true)
class NativeAdPool extends _$NativeAdPool {
  final List<AdHandle> _held = [];
  int _epoch = 0;

  @override
  Map<NativeAdSlot, AdHandle> build() {
    final epoch = ++_epoch;
    ref.onDispose(() {
      _epoch++;
      for (final handle in _held) {
        handle.dispose();
      }
      _held.clear();
    });
    if (!ref.watch(nativeAdsVisibleProvider)) return const {};
    final home = ref.watch(
      adsConfigProvider.select((config) => config.homeNativeEnabled),
    );
    final book = ref.watch(
      adsConfigProvider.select(
        (config) =>
            config.bookNativeEnabled ? config.bookNativeMaxPerPeriod : 0,
      ),
    );
    final slots = [
      if (home) homeNativeSlot,
      for (var i = 0; i < book; i++) bookNativeSlot(i),
    ];
    // After the build: a provider does not change state while it builds.
    for (final slot in slots) {
      unawaited(Future.microtask(() => _load(slot, epoch)));
    }
    return const {};
  }

  Future<void> _load(NativeAdSlot slot, int epoch) async {
    if (epoch != _epoch) return;
    final result = await ref
        .read(adsServiceProvider)
        .loadNative(slot.placement);
    switch (result) {
      case AdLoaded(:final handle):
        if (epoch != _epoch) {
          handle.dispose();
          return;
        }
        _held.add(handle);
        state = {...state, slot: handle};
      case AdLoadFailed(:final failure):
        if (epoch != _epoch) return;
        unawaited(
          ref
              .read(analyticsServiceProvider)
              .logAdEvent(
                AdEvent.failed,
                placement: slot.placement,
                reason: failure.reason.key,
              ),
        );
    }
  }
}
