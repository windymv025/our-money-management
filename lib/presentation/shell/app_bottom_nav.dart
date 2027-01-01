import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/fab_record.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Minimum height of the bottom bar above the system inset (DESIGN
/// `bottom-nav` `minHeight`).
const double bottomNavMinHeight = 64;

/// Minimum width of one bottom-bar item (DESIGN `bottom-nav`
/// `itemMinWidth`).
const double bottomNavItemMinWidth = 64;

/// Size of a bottom-bar icon (DESIGN `bottom-nav` `iconSize`).
const double bottomNavIconSize = 24;

/// Largest text scale of a bottom-bar label (DESIGN `bottom-nav`
/// `labelMaxScale`). The full label is always in the semantics.
const double bottomNavLabelMaxScale = 1.3;

/// Size of the pill behind the selected icon (DESIGN `bottom-nav`
/// `activeIndicatorSize`).
const Size bottomNavIndicatorSize = Size(64, 32);

/// Space above the items inside the bar.
const double _itemsTopPadding = AppSpacing.spaceSm;

/// How far the record button sticks out above the bar's background. The bar
/// reserves that strip so the whole button can be tapped; the strip is
/// transparent and lets taps beside the button through.
const double _fabOverhang = -(_itemsTopPadding + fabRecordOffsetY);

/// DESIGN `bottom-nav`: Sổ · Báo cáo · `[+]` · Tài khoản · Cài đặt on compact
/// and medium windows.
///
/// The selected tab ([currentIndex], an index into
/// [AppDestination.bottomTabs]) has the `primary` pill behind its filled
/// `on-primary` icon and a bold label, not only a colour change. The middle
/// slot is the [FabRecord], raised by [fabRecordOffsetY]. Without
/// [onRecord] (a member who may not record transactions, FR-5) the bar has
/// four equal items and no [FabRecord] at all, not a disabled one, and
/// keeps no strip above itself for it. The background is
/// `surface` at [bottomNavOpacity] with a [barBackdropBlur] blur (solid and
/// unblurred under high contrast) and the `bar-bottom` shadow.
class AppBottomNav extends StatelessWidget {
  /// Creates the bottom bar.
  const new({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    required this.onRecord,
    this.recordFocusNode,
    this.stripColor,
  });

  /// Index of the selected tab in [AppDestination.bottomTabs].
  final int currentIndex;

  /// Called with the index of a tapped tab, also when it is already
  /// selected.
  final ValueChanged<int> onTabSelected;

  /// Called when the record button is pressed; `null` hides the button and
  /// its slot.
  final VoidCallback? onRecord;

  /// The focus of the record button, given back to it when the record form
  /// closes; `null` for its own.
  final FocusNode? recordFocusNode;

  /// Fills the transparent strip above the bar (where the record button
  /// sticks out) when something sits right above the bar, such as the ad
  /// banner, so the page behind does not show in the gap; `null` leaves it
  /// transparent.
  final Color? stripColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final viewPadding = MediaQuery.paddingOf(context);
    const tabs = AppDestination.bottomTabs;
    final onRecord = this.onRecord;
    // The strip above the bar that the raised record button needs.
    final overhang = onRecord == null ? 0.0 : _fabOverhang;

    // The record button's slot counts as a tab place: "tab 5 of 5".
    final slotCount = onRecord == null ? tabs.length : tabs.length + 1;
    Widget item(int index, double sortOrder) {
      final slot = onRecord != null && index >= 2 ? index + 2 : index + 1;
      return Expanded(
        child: _BottomNavItem(
          destination: tabs[index],
          selected: index == currentIndex,
          sortOrder: sortOrder,
          position: slot,
          count: slotCount,
          onTap: () => onTabSelected(index),
        ),
      );
    }

    final background = DecoratedBox(
      decoration: BoxDecoration(boxShadow: context.appElevation.barBottom),
      child: ClipRect(
        child: BackdropFilter(
          enabled: !highContrast,
          filter: ImageFilter.blur(
            sigmaX: barBackdropBlur,
            sigmaY: barBackdropBlur,
          ),
          child: ColoredBox(
            color: highContrast
                ? colors.surface
                : colors.surface.withValues(alpha: bottomNavOpacity),
          ),
        ),
      ),
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.mainNavigation,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            if (stripColor != null && overhang > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: overhang,
                child: ColoredBox(color: stripColor!),
              ),
            Positioned.fill(top: overhang, child: background),
            Padding(
              padding: EdgeInsets.only(top: overhang),
              child: SafeArea(
                top: false,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: bottomNavMinHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.spaceSm,
                      _itemsTopPadding,
                      AppSpacing.spaceSm,
                      AppSpacing.spaceXs,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: onRecord == null
                          ? [item(0, 0), item(1, 1), item(2, 2), item(3, 3)]
                          : [
                              item(0, 0),
                              item(1, 1),
                              // The record button's slot; the button itself
                              // is positioned above so it can rise out of
                              // the bar.
                              const Expanded(child: SizedBox.shrink()),
                              item(2, 3),
                              item(3, 4),
                            ],
                    ),
                  ),
                ),
              ),
            ),
            if (onRecord != null)
              Positioned(
                top: 0,
                left: viewPadding.left,
                right: viewPadding.right,
                child: Center(
                  child: Semantics(
                    sortKey: const OrdinalSortKey(2),
                    child: FabRecord(
                      key: const ValueKey('fab-record'),
                      onPressed: onRecord,
                      focusNode: recordFocusNode,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const new({
    required this.destination,
    required this.selected,
    required this.sortOrder,
    required this.position,
    required this.count,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final double sortOrder;

  /// The place of the tab among the [count] places of the bar, from 1.
  final int position;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    final label = destination.tabLabel(l10n);
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: l10n.navTabPosition(label, position, count),
      sortKey: OrdinalSortKey(sortOrder),
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          focusColor: Colors.transparent,
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: bottomNavItemMinWidth,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: selected ? colors.primary : Colors.transparent,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadius.full),
                      ),
                    ),
                    child: SizedBox.fromSize(
                      size: bottomNavIndicatorSize,
                      child: Icon(
                        destination.icon,
                        fill: selected ? 1 : 0,
                        size: bottomNavIconSize,
                        color: selected
                            ? colors.onPrimary
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceXs),
                  _NavLabel(
                    label,
                    style: AppTypography.labelMd.copyWith(
                      color: selected
                          ? colors.onSurface
                          : colors.onSurfaceVariant,
                      fontWeight: selected ? FontWeight.w700 : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A bottom-bar label: the system text scale capped at
/// [bottomNavLabelMaxScale], up to two lines, and scaled down further when
/// one word is still wider than the item. The fit is measured in bold, the
/// selected weight, so the label keeps its size when selection moves.
class _NavLabel extends StatelessWidget {
  const new(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final capped = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: bottomNavLabelMaxScale);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => Text(
        text,
        style: style,
        textScaler: fitLongestWord(
          text: text,
          style: style.copyWith(fontWeight: FontWeight.w700),
          textScaler: capped,
          maxWidth: constraints.maxWidth,
          textDirection: direction,
        ),
        textAlign: TextAlign.center,
        maxLines: 2,
      ),
    );
  }
}

/// [textScaler], scaled down so the widest word of [text] in [style] fits in
/// [maxWidth]; [textScaler] itself when every word fits.
@visibleForTesting
TextScaler fitLongestWord({
  required String text,
  required TextStyle style,
  required TextScaler textScaler,
  required double maxWidth,
  required TextDirection textDirection,
}) {
  final words = text.split(RegExp(r'\s+')).where((word) => word.isNotEmpty);
  double widestAt(TextScaler scaler) {
    var widest = 0.0;
    for (final word in words) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textScaler: scaler,
        textDirection: textDirection,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest;
  }

  if (!maxWidth.isFinite || maxWidth <= 0) return textScaler;
  var scaler = textScaler;
  final fontSize = style.fontSize ?? 14;
  // Letter spacing does not scale with the text, so the width is not quite
  // proportional to the scale: shrink until it fits, a few steps at most.
  for (var step = 0; step < 4; step++) {
    final widest = widestAt(scaler);
    if (widest <= maxWidth) return scaler;
    final factor = scaler.scale(fontSize) / fontSize;
    scaler = TextScaler.linear(factor * maxWidth / widest * 0.99);
  }
  return scaler;
}
