import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

/// Width of each of the two rings of a [FocusRing].
const double focusRingWidth = 2;

/// How far the outer edge of a [FocusRing] lies outside its child: an inner
/// ring plus an outer ring.
const double focusRingOutset = 2 * focusRingWidth;

/// Draws the DESIGN `focus-ring` around [child] while it has keyboard focus:
/// an inner 2px ring in `surface` and an outer 2px ring in `on-surface`,
/// both outside [child], with corners of [borderRadius] + 4.
///
/// The ring shows only when [FocusManager.highlightMode] is
/// [FocusHighlightMode.traditional] (keyboard, D-pad), never after a touch.
/// It is painted on the nearest [Overlay], so a clipping ancestor (such as a
/// button's [Material]) does not cut it; without an [Overlay] it is painted
/// in place. While the ring shows, the overlay placement needs the child's
/// paint transform during layout, which a [CompositedTransformFollower]
/// between the child and the [Overlay] does not provide (a debug assertion):
/// position popups that hold buttons with
/// [OverlayPortal.overlayChildLayoutBuilder] instead.
class FocusRing extends StatefulWidget {
  /// Creates a focus ring around [child].
  ///
  /// By default the ring follows the focus of [child] and its descendants.
  /// Pass [focused] when the focus is known elsewhere, for example from a
  /// button's [WidgetState.focused].
  const new({
    super.key,
    required this.borderRadius,
    required this.child,
    this.focused,
  });

  /// The corner radius of [child]; the ring adds [focusRingOutset].
  final BorderRadius borderRadius;

  /// Whether [child] has focus, or `null` to follow the focus of [child].
  final bool? focused;

  /// The widget the ring surrounds.
  final Widget child;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  final OverlayPortalController _portal = OverlayPortalController();
  bool _childHasFocus = false;
  bool _traditional = _isTraditional(FocusManager.instance.highlightMode);

  static bool _isTraditional(FocusHighlightMode mode) =>
      mode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
    // Always shown: the overlay child is an empty box while the ring is
    // hidden, so showing the ring never has to toggle the portal during a
    // build.
    _portal.show();
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    super.dispose();
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    final traditional = _isTraditional(mode);
    if (traditional != _traditional) {
      setState(() => _traditional = traditional);
    }
  }

  void _handleFocusChange(bool hasFocus) {
    if (hasFocus != _childHasFocus) {
      setState(() => _childHasFocus = hasFocus);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = (widget.focused ?? _childHasFocus) && _traditional;
    final colors = context.appColors;
    final painter = visible
        ? FocusRingPainter(
            borderRadius: widget.borderRadius,
            innerColor: colors.surface,
            outerColor: colors.onSurface,
          )
        : null;
    final child = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: _handleFocusChange,
      child: widget.child,
    );
    if (Overlay.maybeOf(context) == null) {
      return CustomPaint(foregroundPainter: painter, child: child);
    }
    if (painter == null) {
      // Same widget type as below, so [child] keeps its state. No layout
      // builder at rest: the paint transform is only computed while shown.
      return OverlayPortal(
        controller: _portal,
        overlayChildBuilder: _emptyOverlayChild,
        child: child,
      );
    }
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: (context, info) {
        return IgnorePointer(
          child: Transform(
            transform: info.childPaintTransform,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox.fromSize(
                size: info.childSize,
                child: CustomPaint(painter: painter),
              ),
            ),
          ),
        );
      },
      child: child,
    );
  }
}

Widget _emptyOverlayChild(BuildContext context) => const SizedBox.shrink();

/// Paints the two rings of a [FocusRing] outside a box of the painted size.
class FocusRingPainter extends CustomPainter {
  /// Creates the painter.
  const new({
    required this.borderRadius,
    required this.innerColor,
    required this.outerColor,
  });

  /// The corner radius of the surrounded box.
  final BorderRadius borderRadius;

  /// Colour of the inner ring (`surface`).
  final Color innerColor;

  /// Colour of the outer ring (`on-surface`).
  final Color outerColor;

  /// The stroke centre lines of the inner and outer ring for a box of
  /// [size]: 1px and 3px outside it, so the outer edge is 4px out.
  ///
  /// Radii larger than the box allows (such as `rounded.full`) are first
  /// scaled down, as the box itself is drawn.
  (RRect inner, RRect outer) ringsFor(Size size) {
    final box = borderRadius.toRRect(Offset.zero & size).scaleRadii();
    return (box.inflate(focusRingWidth / 2), box.inflate(focusRingWidth * 1.5));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final (inner, outer) = ringsFor(size);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = focusRingWidth;
    canvas
      ..drawRRect(inner, paint..color = innerColor)
      ..drawRRect(outer, paint..color = outerColor);
  }

  @override
  bool shouldRepaint(FocusRingPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.innerColor != innerColor ||
      oldDelegate.outerColor != outerColor;
}
