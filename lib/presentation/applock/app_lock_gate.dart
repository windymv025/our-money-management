import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/presentation/applock/lock_screen.dart';

/// Covers the app with S6 ([LockScreen]) while the app lock is locked
/// (FR-2, Story 12.1), and tells [AppLockController] when the app goes out
/// of sight and comes back, so it can lock again after the user's timeout.
///
/// [child] stays built under the cover, hidden from painting, touch, focus
/// and screen readers, so the form that was open is still there after the
/// unlock. Placed in the `builder` of the app, around the router.
class AppLockGate extends ConsumerStatefulWidget {
  /// Creates the gate around [child].
  const new({super.key, required this.child});

  /// The app: the router and everything it shows.
  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// While S6 covers the app, the system Back key does nothing: it must not
  /// pop the screens and forms kept below. The gate is built above the
  /// router, so it is asked first.
  @override
  Future<bool> didPopRoute() async =>
      ref.read(appLockControllerProvider).locked;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = ref.read(appLockControllerProvider.notifier);
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        controller.appLeft();
      case AppLifecycleState.resumed:
        controller.appReturned();
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        // The system prompt of a biometric check or a permission makes the
        // app inactive without the user leaving it.
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(
      appLockControllerProvider.select((state) => state.locked),
    );
    if (locked) {
      // Takes the focus from a field of the screens below.
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => FocusManager.instance.primaryFocus?.unfocus(),
      );
    }
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeFocus(
            excluding: locked,
            child: Visibility(
              visible: !locked,
              maintainState: true,
              child: widget.child,
            ),
          ),
        ),
        if (locked) const Positioned.fill(child: LockScreen()),
      ],
    );
  }
}
