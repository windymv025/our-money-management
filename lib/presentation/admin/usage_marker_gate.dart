import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:our_money/app/providers.dart';

/// Writes the usage marker when the app starts, comes back to the foreground,
/// or a user signs in while the flag is on (Story 18.4, AD-34, UX-DR476). It
/// has no screen: the write is once a day, never blocks and never tells the
/// user. The decision, and the write, are in `UsageMarkerRecorder`.
///
/// Placed in the `builder` of the app, around [child].
class UsageMarkerGate extends ConsumerStatefulWidget {
  /// Creates the gate around [child].
  const new({super.key, required this.child});

  /// The app.
  final Widget child;

  @override
  ConsumerState<UsageMarkerGate> createState() => _UsageMarkerGateState();
}

class _UsageMarkerGateState extends ConsumerState<UsageMarkerGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _record());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _record();
  }

  void _record() {
    if (!mounted) return;
    unawaited(ref.read(usageMarkerRecorderProvider).onForeground());
  }

  @override
  Widget build(BuildContext context) {
    // A sign-in, or the flag turning on, counts like a start.
    ref
      ..listen(
        authStateProvider.select((auth) => auth.value?.uid),
        (_, _) => _record(),
      )
      ..listen(usageMarkersEnabledProvider, (_, _) => _record());
    return widget.child;
  }
}
