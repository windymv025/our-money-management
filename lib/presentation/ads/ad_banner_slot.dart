import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/domain/ads/banner_rules.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_selection.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/services/ads_service.dart';

/// DESIGN `ad-banner-slot` `maxHeight`: the tallest the strip grows.
const double adBannerMaxHeight = 64;

/// The screen of [path] that may carry a banner, or `null`: the roots of
/// Reports (`/reports`) and Accounts (`/accounts`, `/accounts/funds`), and
/// the Book (`/book`) while it shows weeks or months ([bookMode]). Never
/// The hub, another view of the Book, or a screen below a root.
AdBannerScreen? adBannerScreenFor(String path, BookViewMode bookMode) {
  if (path == AppDestination.reports.path) return AdBannerScreen.reports;
  if (path == AppDestination.accounts.path ||
      path == AppDestination.funds.path) {
    return AdBannerScreen.accounts;
  }
  if (path == AppDestination.book.path &&
      (bookMode == BookViewMode.week || bookMode == BookViewMode.month)) {
    return AdBannerScreen.bookPeriods;
  }
  return null;
}

/// Lays out the banner with the rest of a frame: [banner] is the strip when
/// one shows now, `null` otherwise (no strip, no reserved space).
typedef AdBannerBuilder = Widget Function(BuildContext context, Widget? banner);

/// DESIGN `ad-banner-slot`: the thin banner of the free plan, a fixed strip
/// the shell places just above the bottom bar (or at the bottom of the
/// content area when expanded). The app draws only the frame
/// (`surface-container-low`, a hairline `outline-variant` on top, at most
/// [adBannerMaxHeight] high); the SDK draws the ad and the app never draws
/// over it.
///
/// It loads a banner when the screen at [location] may carry one and the gate
/// allows ads, releases it when the screen or the gate stops allowing it, and
/// shows nothing (no gap, no spinner) while it loads, after a failure, while
/// the keyboard is open or rows are being selected. A failed load is tried
/// again on the next screen with a banner, or when the network is back.
class AdBannerSlot extends ConsumerStatefulWidget {
  /// Creates the slot for the screen at [location]; [builder] lays out the
  /// banner with the rest of the frame.
  const new({super.key, required this.location, required this.builder});

  /// The path of the screen shown.
  final String location;

  /// Lays out the strip (or nothing) with the rest.
  final AdBannerBuilder builder;

  @override
  ConsumerState<AdBannerSlot> createState() => _AdBannerSlotState();
}

class _AdBannerSlotState extends ConsumerState<AdBannerSlot> {
  AdHandle? _handle;
  AdHandle? _reported;
  AdBannerScreen? _loadedFor;
  bool _loading = false;
  bool _failed = false;
  bool _scheduled = false;
  int _epoch = 0;
  double _width = 0;

  /// The width the ad was (being) loaded for; 0 when none.
  double _loadedWidth = 0;

  /// The screen that wants a banner now (before the keyboard and the
  /// selection), or `null`.
  AdBannerScreen? _wanted;

  @override
  void dispose() {
    _epoch++;
    _handle?.dispose();
    _handle = null;
    super.dispose();
  }

  /// Whether the width changed since the ad was loaded (a rotation or a
  /// window resize): an adaptive banner keeps the size it was loaded for.
  bool get _widthChanged =>
      _loadedWidth > 0 && _width > 0 && (_width - _loadedWidth).abs() > 1;

  bool get _needsSync =>
      _wanted != _loadedFor ||
      _widthChanged ||
      (_wanted != null &&
          _handle == null &&
          !_loading &&
          !_failed &&
          _width > 0);

  void _scheduleSync() {
    if (!_needsSync || _scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  /// Makes the loaded ad match [_wanted].
  void _sync() {
    _scheduled = false;
    if (!mounted) return;
    final wanted = _wanted;
    if (wanted != _loadedFor || _widthChanged) {
      _epoch++;
      _handle?.dispose();
      _handle = null;
      _loading = false;
      // Another screen with a banner is a new try.
      _failed = false;
      _loadedWidth = 0;
      _loadedFor = wanted;
      setState(() {});
    }
    if (wanted == null || _handle != null || _loading || _failed) return;
    if (_width <= 0) return;
    unawaited(_load(wanted));
  }

  Future<void> _load(AdBannerScreen screen) async {
    final epoch = _epoch;
    final placement = bannerPlacementOf(screen);
    _loading = true;
    _loadedWidth = _width;
    final result = await ref
        .read(adsServiceProvider)
        .loadBanner(placement, _width);
    if (epoch != _epoch || !mounted) {
      if (result case AdLoaded(:final handle)) handle.dispose();
      return;
    }
    _loading = false;
    switch (result) {
      case AdLoaded(:final handle):
        setState(() => _handle = handle);
        handle.unfilled?.addListener(() => _onUnfilled(handle));
      case AdLoadFailed(:final failure):
        _failed = true;
        _logFailed(placement, failure);
    }
  }

  /// The network had no ad for the strip that shows [handle]: takes the strip
  /// away, as after a failed load.
  void _onUnfilled(AdHandle handle) {
    if (!mounted || !identical(handle, _handle)) return;
    if (handle.unfilled?.value != true) return;
    setState(() {
      _handle = null;
      _failed = true;
    });
    _logFailed(handle.placement, const AdFailure.noFill());
    handle.dispose();
  }

  void _logFailed(AdPlacement placement, AdFailure failure) => unawaited(
    ref
        .read(analyticsServiceProvider)
        .logAdEvent(
          AdEvent.failed,
          placement: placement,
          reason: failure.reason.key,
        ),
  );

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(bookSelectionProvider.select((c) => c.mode));
    final screen = adBannerScreenFor(widget.location, mode);
    final bannerEnabled = ref.watch(
      adsConfigProvider.select((c) => c.bannerEnabled),
    );
    final bannerScreens = ref.watch(
      adsConfigProvider.select((c) => c.bannerScreens),
    );
    final adsAllowed = ref.watch(
      adsEligibilityProvider.select((d) => d.isAllowed),
    );
    final selecting =
        screen == AdBannerScreen.bookPeriods &&
        ref.watch(rowSelectionProvider.select((s) => s.active));
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    // A network that is back is a new try after a failed load.
    ref.listen(isOnlineProvider, (previous, next) {
      if (next.value == true && previous?.value == false && _failed) {
        _failed = false;
        _scheduleSync();
      }
    });

    bool visible({required bool hidden}) => bannerVisible(
      screen: screen,
      bannerScreens: bannerScreens,
      bannerEnabled: bannerEnabled,
      adsAllowed: adsAllowed,
      keyboardOpen: hidden && keyboardOpen,
      selecting: hidden && selecting,
    );
    _wanted = visible(hidden: false) ? screen : null;

    final handle = _handle;
    final show =
        handle != null && _loadedFor == _wanted && visible(hidden: true);
    if (show && !identical(handle, _reported)) {
      // One `ad_shown` per ad, however often the strip hides and shows.
      _reported = handle;
      unawaited(
        ref
            .read(analyticsServiceProvider)
            .logAdEvent(AdEvent.shown, placement: handle.placement),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth.isFinite ? constraints.maxWidth : 0;
        _scheduleSync();
        return widget.builder(
          context,
          show
              ? _BannerFrame(
                  view: ref.read(adsServiceProvider).buildView(handle),
                )
              : null,
        );
      },
    );
  }
}

class _BannerFrame extends StatelessWidget {
  const new({required this.view});

  final Widget view;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      container: true,
      label: AppLocalizations.of(context).adBannerSemanticsLabel,
      child: DecoratedBox(
        key: const ValueKey('ad-banner-slot'),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: adBannerMaxHeight),
          child: Center(heightFactor: 1, child: view),
        ),
      ),
    );
  }
}
