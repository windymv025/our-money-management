import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:material_ui/material_ui.dart';

/// Whether the platform asks for reduced motion
/// (`MediaQuery.disableAnimations`, for example Android "Remove animations").
///
/// Under reduced motion nothing slides or scales: routes and sheets only
/// fade and [PressScale] stays at full size.
bool reduceMotionOf(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// How long a bottom sheet fades in and out under reduced motion.
const Duration reducedMotionFadeDuration = Duration(milliseconds: 200);

/// How long the colours take to fade to another colour theme (the
/// `themeAnimationDuration` of the app); none under reduced motion.
const Duration colorThemeFadeDuration = Duration(milliseconds: 300);

/// Scale of a [PressScale] child while it is pressed.
const double pressedScale = 0.97;

/// How long a [PressScale] takes to scale down or back.
const Duration pressScaleDuration = Duration(milliseconds: 100);

/// A [PageTransitionsBuilder] that uses [platformBuilder] normally and only
/// fades the new page in under reduced motion.
///
/// Under reduced motion [platformBuilder] still wraps the page, but with a
/// finished animation, so it does not move and the widget tree keeps its
/// shape when the setting changes (the page keeps its state).
class ReducedMotionPageTransitionsBuilder extends PageTransitionsBuilder {
  /// Creates a builder that falls back to [platformBuilder].
  const new(this.platformBuilder);

  /// The platform's default transition.
  final PageTransitionsBuilder platformBuilder;

  @override
  Duration get transitionDuration => platformBuilder.transitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      platformBuilder.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition {
    final delegated = platformBuilder.delegatedTransition;
    if (delegated == null) return null;
    return (context, animation, secondaryAnimation, allowSnapshotting, child) {
      final reduce = reduceMotionOf(context);
      return delegated(
        context,
        animation,
        reduce ? kAlwaysDismissedAnimation : secondaryAnimation,
        allowSnapshotting,
        child,
      );
    };
  }

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduce = reduceMotionOf(context);
    return FadeTransition(
      opacity: reduce ? animation : kAlwaysCompleteAnimation,
      child: platformBuilder.buildTransitions<T>(
        route,
        context,
        reduce ? kAlwaysCompleteAnimation : animation,
        reduce ? kAlwaysDismissedAnimation : secondaryAnimation,
        child,
      ),
    );
  }
}

/// The app's page transitions: the platform default of the framework for
/// every platform, wrapped in [ReducedMotionPageTransitionsBuilder].
final PageTransitionsTheme appPageTransitionsTheme = PageTransitionsTheme(
  builders: {
    for (final platform in TargetPlatform.values)
      platform: ReducedMotionPageTransitionsBuilder(
        const PageTransitionsTheme().builders[platform] ??
            const ZoomPageTransitionsBuilder(),
      ),
  },
);

/// Scales [child] down to [pressedScale] while a pointer presses it, and back
/// on release. A pointer that moves more than [kTouchSlop] (a scroll or
/// drag) no longer counts as a press; with several pointers the child stays
/// pressed until the last one lifts. Stays at full size under reduced motion.
///
/// It only changes the look; [child] still handles the gesture.
class PressScale extends StatefulWidget {
  /// Creates a press feedback around [child].
  const new({super.key, required this.child});

  /// The pressable content.
  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  /// Where each pointer pressing the child went down, by pointer id.
  final Map<int, Offset> _downPositions = {};

  void _update(void Function() change) {
    final wasPressed = _downPositions.isNotEmpty;
    change();
    if (_downPositions.isNotEmpty != wasPressed) setState(() {});
  }

  void _handleMove(PointerMoveEvent event) {
    final down = _downPositions[event.pointer];
    // A pointer that travels beyond the touch slop is a scroll or drag, not
    // a press.
    if (down != null && (event.position - down).distance > kTouchSlop) {
      _update(() => _downPositions.remove(event.pointer));
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotionOf(context);
    final pressed = _downPositions.isNotEmpty;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) =>
          _update(() => _downPositions[event.pointer] = event.position),
      onPointerMove: _handleMove,
      onPointerUp: (event) =>
          _update(() => _downPositions.remove(event.pointer)),
      onPointerCancel: (event) =>
          _update(() => _downPositions.remove(event.pointer)),
      child: AnimatedScale(
        scale: pressed && !reduce ? pressedScale : 1,
        duration: reduce ? Duration.zero : pressScaleDuration,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Shows a modal bottom sheet built by [builder], like
/// [showModalBottomSheet].
///
/// Normally the sheet slides up. Under reduced motion it stays in its final
/// position and fades in (and out) over [reducedMotionFadeDuration], with
/// the scrim. That fade keeps its duration even though the platform flag
/// otherwise makes the framework run animations 20 times faster.
Future<T?> showAppModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  bool useRootNavigator = false,
  RouteSettings? routeSettings,
  BoxConstraints? constraints,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final localizations = MaterialLocalizations.of(context);
  final reduce = reduceMotionOf(context);
  return navigator.push(
    _AppModalBottomSheetRoute<T>(
      fadeController: reduce
          ? AnimationController(
              vsync: navigator,
              duration: reducedMotionFadeDuration,
              reverseDuration: reducedMotionFadeDuration,
              animationBehavior: AnimationBehavior.preserve,
              debugLabel: 'showAppModalBottomSheet fade',
            )
          : null,
      builder: builder,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: isScrollControlled,
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint: localizations.scrimOnTapHint(
        localizations.bottomSheetLabel,
      ),
      modalBarrierColor: Theme.of(context).bottomSheetTheme.modalBarrierColor,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      showDragHandle: showDragHandle,
      useSafeArea: useSafeArea,
      settings: routeSettings,
      constraints: constraints,
      sheetAnimationStyle: reduce ? _reducedMotionSheetStyle : null,
    ),
  );
}

/// Under reduced motion the sheet jumps to its final position on the first
/// frame (the curve is 1 for any value above 0) while the route fades it in.
const AnimationStyle _reducedMotionSheetStyle = AnimationStyle(
  curve: Threshold(0),
  reverseCurve: Threshold(0),
);

class _AppModalBottomSheetRoute<T> extends ModalBottomSheetRoute<T> {
  new({
    required this.fadeController,
    required super.builder,
    required super.isScrollControlled,
    super.capturedThemes,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.modalBarrierColor,
    super.isDismissible,
    super.enableDrag,
    super.showDragHandle,
    super.useSafeArea,
    super.settings,
    super.constraints,
    super.sheetAnimationStyle,
  }) : super(transitionAnimationController: fadeController);

  /// Drives the reduced-motion fade, or `null` for the normal slide. The
  /// route owns it: the base class does not dispose a controller it is given.
  final AnimationController? fadeController;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (fadeController == null) return child;
    return FadeTransition(opacity: animation, child: child);
  }

  @override
  void dispose() {
    super.dispose();
    fadeController?.dispose();
  }
}
