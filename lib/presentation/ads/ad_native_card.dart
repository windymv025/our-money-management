import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/announcement_location.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/announcements/announcement_route.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/ads/native_ad_providers.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/services/ads_service.dart';

/// Height of the ad's own view inside [AdNativeCard]: the SDK's small native
/// template (icon, headline, body, action button) needs at least 91.
const double adNativeContentHeight = 100;

/// DESIGN `ad-label`: the "QC" (en "Ad") chip that marks a frame the app
/// draws as an ad. `label-sm` `on-surface` on `surface-container-highest`,
/// a 1px `outline` border and `rounded.sm` corners; neutral, never amber.
class AdLabel extends StatelessWidget {
  /// Creates the label.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        border: Border.all(color: colors.outline),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.sm)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceXs),
        child: Text(
          AppLocalizations.of(context).adLabel,
          style: AppTypography.labelSm.copyWith(color: colors.onSurface),
        ),
      ),
    );
  }
}

/// DESIGN `ad-native-card`: the frame of a native ad, as tall as a
/// transaction row at least. The app draws the dashed border, the "QC" label,
/// the ✕ and the "Bỏ quảng cáo" link; the SDK draws [content] (the ad's icon,
/// headline, text and action), and the app never draws over it.
///
/// It has no amount, no category icon and no day total, so it is never read
/// as a transaction; it is not selectable and counts in no total. A screen
/// reader reads "Quảng cáo", then the ad, then "Ẩn quảng cáo" and "Bỏ quảng
/// cáo"; it is not a live region.
class AdNativeCard extends StatelessWidget {
  /// Creates the card around [content]. [onRemoveAds] is `null` while there
  /// is no plan screen: then there is no link.
  const new({
    super.key,
    required this.content,
    required this.onDismiss,
    this.onRemoveAds,
  });

  /// The ad's view, from `AdsService.buildView`.
  final Widget content;

  /// Called when ✕ is tapped.
  final VoidCallback onDismiss;

  /// Called when "Bỏ quảng cáo" is tapped, or `null` for no link.
  final VoidCallback? onRemoveAds;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final removeAds = onRemoveAds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPaint(
          foregroundPainter: _DashedBorderPainter(
            color: colors.outline,
            radius: AppRadius.md,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: dayGroupBackground(context),
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadius.md),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.spaceMd,
                AppSpacing.spaceXs,
                AppSpacing.spaceXs,
                AppSpacing.spaceSmMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Semantics(
                        label: l10n.adNativeSemanticsLabel,
                        excludeSemantics: true,
                        child: const AdLabel(),
                      ),
                      const Spacer(),
                      IconButton(
                        key: const ValueKey('ad-native-dismiss'),
                        tooltip: l10n.adDismissLabel,
                        onPressed: onDismiss,
                        iconSize: 20,
                        color: colors.onSurfaceVariant,
                        constraints: const BoxConstraints.tightFor(
                          width: AppSpacing.minTouchTarget,
                          height: AppSpacing.minTouchTarget,
                        ),
                        icon: const Icon(Symbols.close_rounded),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.spaceSmMd,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: adNativeContentHeight,
                        maxHeight: adNativeContentHeight,
                      ),
                      child: content,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (removeAds != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              key: const ValueKey('ad-native-remove-ads'),
              onPressed: removeAds,
              style: TextButton.styleFrom(
                foregroundColor: colors.primary,
                minimumSize: const Size(
                  AppSpacing.minTouchTarget,
                  AppSpacing.minTouchTarget,
                ),
                textStyle: AppTypography.bodySm,
              ),
              child: Text(l10n.adRemoveAdsLink),
            ),
          ),
      ],
    );
  }
}

/// Where a native card goes: the view of one [NativeAdSlot].
///
/// The card of a slot shows only when its ad was already loaded the moment
/// the screen built it (a late ad waits for the next build, so nothing is
/// inserted into a screen being read), the gate allows ads, and the cards are
/// not hidden. Otherwise it is nothing: no frame, no gap, no message.
class NativeAdSlotView extends ConsumerStatefulWidget {
  /// Creates the view of [slot]; [topGap] is kept above the card only.
  const new({super.key, required this.slot, this.topGap = AppSpacing.spaceSm});

  /// The place.
  final NativeAdSlot slot;

  /// Space above the card.
  final double topGap;

  @override
  ConsumerState<NativeAdSlotView> createState() => _NativeAdSlotViewState();
}

class _NativeAdSlotViewState extends ConsumerState<NativeAdSlotView> {
  AdHandle? _handle;
  AdHandle? _reported;
  bool _wasActive = true;

  @override
  void initState() {
    super.initState();
    _take();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A tab keeps its page alive while another tab shows: coming back to it
    // counts as building it again.
    final active = TickerMode.valuesOf(context).enabled;
    if (active && !_wasActive) _take();
    _wasActive = active;
  }

  /// Takes the ad that is loaded now: an ad that loads later is for the next
  /// time the screen is built or shown again.
  void _take() {
    final handle = ref.read(nativeAdPoolProvider)[widget.slot];
    _handle = handle;
    // One `ad_shown` per ad, however often its screen comes back.
    if (handle != null &&
        !identical(handle, _reported) &&
        ref.read(nativeAdsVisibleProvider)) {
      _reported = handle;
      unawaited(
        ref
            .read(analyticsServiceProvider)
            .logAdEvent(AdEvent.shown, placement: widget.slot.placement),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final handle = _handle;
    if (handle == null ||
        !ref.watch(nativeAdsVisibleProvider) ||
        // The pool released this ad (a switch went off, the gate closed).
        !identical(
          ref.watch(nativeAdPoolProvider.select((pool) => pool[widget.slot])),
          handle,
        )) {
      return const SizedBox.shrink();
    }
    final placement = widget.slot.placement;
    return Padding(
      padding: EdgeInsets.only(top: widget.topGap),
      child: AdNativeCard(
        content: ref.read(adsServiceProvider).buildView(handle),
        onDismiss: () => _dismiss(placement),
        onRemoveAds: ref.watch(removeAdsAvailableProvider)
            ? () => _removeAds(placement)
            : null,
      ),
    );
  }

  void _dismiss(AdPlacement placement) {
    final scope = FocusScope.of(context);
    unawaited(
      ref
          .read(analyticsServiceProvider)
          .logAdEvent(AdEvent.closed, placement: placement),
    );
    unawaited(ref.read(nativeAdDismissalProvider.notifier).dismiss());
    // The card is gone after the next frame: the focus goes on from here.
    WidgetsBinding.instance.addPostFrameCallback((_) => scope.nextFocus());
  }

  void _removeAds(AdPlacement placement) {
    unawaited(
      ref
          .read(analyticsServiceProvider)
          .logAdEvent(AdEvent.removeAdsTapped, placement: placement),
    );
    context.go(allowedAnnouncementLocation(announcementPlanPath));
  }
}

class _DashedBorderPainter extends CustomPainter {
  const new({required this.color, required this.radius});

  final Color color;
  final double radius;

  static const double _dash = 5;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          Radius.circular(radius),
        ),
      );
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += _dash + _gap) {
        canvas.drawPath(metric.extractPath(at, at + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}
