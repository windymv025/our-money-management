import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// DESIGN `segmented-control`: the one mode switcher of the app. A grey
/// track (`surface-container-high`, dark `surface-container-low`) with a
/// raised thumb (`surface-container-lowest`, dark `surface-container-highest`)
/// under the [selected] segment; the selected label is bold `on-surface`
/// (or [selectedColorOf]), the others semibold `on-surface-variant`.
///
/// The segments share the width; when they do not fit the strip scrolls
/// sideways and keeps the selected segment in view. The thumb slides in
/// 200 ms (at once under reduced motion). The left and right arrow keys
/// select the previous and next segment (reversed in a right-to-left
/// layout). Each segment is at least 48 tall to touch, keyed
/// `keyPrefix-key of the value` and read "name, selected, i of n".
class SegmentedControl<T> extends StatefulWidget {
  /// Creates the control.
  const new({
    super.key,
    required this.label,
    required this.keyPrefix,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.keyOf,
    this.selectedColorOf,
    this.notifyReselect = false,
  });

  /// The name of the group, read by screen readers.
  final String label;

  /// The start of each segment's key.
  final String keyPrefix;

  /// The segments, in order.
  final List<T> values;

  /// The selected segment.
  final T selected;

  /// The text of a segment.
  final String Function(T value) labelOf;

  /// Called with a segment that is not selected when it is chosen; `null`
  /// disables the control (shown at 40%, as a disabled button).
  final ValueChanged<T>? onSelected;

  /// The end of a segment's key, or `null` to use `Enum.name` (the value's
  /// `toString` for other types).
  final String Function(T value)? keyOf;

  /// The colour of the selected label for `value`, or `null` for
  /// `on-surface` (S11 uses `expense-text` and `income-text`).
  final Color? Function(T value)? selectedColorOf;

  /// Whether [onSelected] is also called when the selected segment is
  /// tapped again (the book's "Ngày" takes the list back to its top).
  final bool notifyReselect;

  @override
  State<SegmentedControl<T>> createState() => _SegmentedControlState<T>();
}

class _SegmentedControlState<T> extends State<SegmentedControl<T>> {
  final ScrollController _scroll = ScrollController();
  final List<FocusNode> _nodes = [];
  final List<GlobalKey> _keys = [];

  @override
  void initState() {
    super.initState();
    _syncNodes();
    _scrollToSelected(animate: false);
  }

  @override
  void didUpdateWidget(SegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncNodes();
    if (oldWidget.selected != widget.selected ||
        !listEquals(oldWidget.values, widget.values)) {
      _scrollToSelected();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _syncNodes() {
    while (_nodes.length < widget.values.length) {
      _nodes.add(FocusNode(debugLabel: 'segment ${_nodes.length}'));
      _keys.add(GlobalKey());
    }
    while (_nodes.length > widget.values.length) {
      _nodes.removeLast().dispose();
      _keys.removeLast();
    }
  }

  String _keyOf(T value) =>
      widget.keyOf?.call(value) ?? (value is Enum ? value.name : '$value');

  void _scrollToSelected({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final index = widget.values.indexOf(widget.selected);
      if (index < 0 || index >= _keys.length) return;
      final context = _keys[index].currentContext;
      if (context == null || !_scroll.hasClients) return;
      // Only this strip scrolls: Scrollable.ensureVisible would also move the
      // page that holds it.
      final box = context.findRenderObject();
      if (box == null) return;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport == null) return;
      final position = _scroll.position;
      final target = viewport
          .getOffsetToReveal(box, 0.5)
          .offset
          .clamp(position.minScrollExtent, position.maxScrollExtent);
      if (animate && !reduceMotionOf(this.context)) {
        unawaited(
          position.animateTo(
            target,
            duration: SegmentedControlTokens.slideDuration,
            curve: Curves.easeInOut,
          ),
        );
      } else {
        position.jumpTo(target);
      }
    });
  }

  void _select(int index) {
    final value = widget.values[index];
    if (value != widget.selected || widget.notifyReselect) {
      widget.onSelected?.call(value);
    }
  }

  void _step(int delta) {
    if (widget.onSelected == null) return;
    final index = widget.values.indexOf(widget.selected);
    final next = index + delta;
    if (index < 0 || next < 0 || next >= widget.values.length) return;
    _select(next);
    _nodes[next].requestFocus();
  }

  double _naturalWidth(BuildContext context, String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: AppTypography.labelMd.copyWith(
          fontWeight: SegmentedControlTokens.selectedWeight,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return math.max(
      SegmentedControlTokens.minTouchTarget,
      width.ceilToDouble() + 2 * AppSpacing.spaceSmMd,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reduce = reduceMotionOf(context);
    final count = widget.values.length;
    if (count == 0) return const SizedBox.shrink();
    final names = [for (final value in widget.values) widget.labelOf(value)];
    final l10n = AppLocalizations.of(context);
    const trackRadius = BorderRadius.all(Radius.circular(AppRadius.md));
    const thumbRadius = BorderRadius.all(Radius.circular(AppRadius.base));
    const pad = SegmentedControlTokens.trackPadding;
    const gap = SegmentedControlTokens.gap;
    const touch = SegmentedControlTokens.minTouchTarget;
    final selectedIndex = widget.values.indexOf(widget.selected);
    final enabled = widget.onSelected != null;
    const trackHeight = SegmentedControlTokens.itemMinHeight + 2 * pad;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _step(isRtl ? 1 : -1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _step(isRtl ? -1 : 1),
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final natural = [
              for (final name in names) _naturalWidth(context, name),
            ];
            final inner = 2 * pad + gap * (count - 1);
            final fixed = natural.fold<double>(0, (a, b) => a + b) + inner;
            final scrolls =
                constraints.hasBoundedWidth && fixed > constraints.maxWidth;
            final extra = constraints.hasBoundedWidth && !scrolls
                ? (constraints.maxWidth - fixed) / math.max(count, 1)
                : 0.0;
            final widths = [for (final width in natural) width + extra];
            final lefts = <double>[];
            var cursor = pad;
            for (final width in widths) {
              lefts.add(cursor);
              cursor += width + gap;
            }
            final total = cursor - gap + pad;

            final strip = SizedBox(
              width: total,
              height: touch,
              child: Stack(
                children: [
                  PositionedDirectional(
                    start: 0,
                    end: 0,
                    top: (touch - trackHeight) / 2,
                    height: trackHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: dark
                            ? colors.surfaceContainerLow
                            : colors.surfaceContainerHigh,
                        borderRadius: trackRadius,
                      ),
                    ),
                  ),
                  if (selectedIndex >= 0)
                    AnimatedPositionedDirectional(
                      key: ValueKey('${widget.keyPrefix}-thumb'),
                      duration: reduce
                          ? Duration.zero
                          : SegmentedControlTokens.slideDuration,
                      curve: Curves.easeOut,
                      start: lefts[selectedIndex],
                      top: (touch - SegmentedControlTokens.itemMinHeight) / 2,
                      width: widths[selectedIndex],
                      height: SegmentedControlTokens.itemMinHeight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: dark
                              ? colors.surfaceContainerHighest
                              : colors.surfaceContainerLowest,
                          borderRadius: thumbRadius,
                          boxShadow: context.appElevation.level1Row,
                        ),
                      ),
                    ),
                  for (var i = 0; i < count; i++)
                    PositionedDirectional(
                      start: lefts[i],
                      top: 0,
                      width: widths[i],
                      height: touch,
                      child: _segment(
                        context,
                        index: i,
                        name: names[i],
                        spoken: i == selectedIndex
                            ? l10n.segmentedControlSelectedSpoken(
                                names[i],
                                i + 1,
                                count,
                              )
                            : l10n.segmentedControlItemSpoken(
                                names[i],
                                i + 1,
                                count,
                              ),
                        selected: i == selectedIndex,
                        thumbRadius: thumbRadius,
                      ),
                    ),
                ],
              ),
            );
            final result = scrolls
                ? SingleChildScrollView(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    child: strip,
                  )
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: strip,
                  );
            return enabled
                ? result
                : Opacity(
                    opacity: ButtonTonalTokens.disabledOpacity,
                    child: result,
                  );
          },
        ),
      ),
    );
  }

  Widget _segment(
    BuildContext context, {
    required int index,
    required String name,
    required String spoken,
    required bool selected,
    required BorderRadius thumbRadius,
  }) {
    final colors = context.appColors;
    final value = widget.values[index];
    final selectedColor =
        widget.selectedColorOf?.call(value) ?? colors.onSurface;
    return KeyedSubtree(
      key: _keys[index],
      child: Semantics(
        button: true,
        selected: selected,
        enabled: widget.onSelected != null,
        inMutuallyExclusiveGroup: true,
        label: spoken,
        excludeSemantics: true,
        onTap: () => _select(index),
        child: GestureDetector(
          key: ValueKey('${widget.keyPrefix}-${_keyOf(value)}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _select(index),
          child: Center(
            child: SizedBox(
              height: SegmentedControlTokens.itemMinHeight,
              child: FocusRing(
                borderRadius: thumbRadius,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    focusNode: _nodes[index],
                    onTap: () => _select(index),
                    borderRadius: thumbRadius,
                    focusColor: Colors.transparent,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.spaceSm,
                        ),
                        child: Text(
                          name,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelMd.copyWith(
                            color: selected
                                ? selectedColor
                                : colors.onSurfaceVariant,
                            fontWeight: selected
                                ? SegmentedControlTokens.selectedWeight
                                : SegmentedControlTokens.unselectedWeight,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
