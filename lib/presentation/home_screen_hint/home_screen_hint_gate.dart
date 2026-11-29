import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/presentation/home_screen_hint/home_screen_hint_sheet.dart';
import 'package:our_money/services/home_screen_hint_service.dart';

/// Wraps the navigation shell and opens S5 after its first frame when
/// [shouldShowHomeScreenHint] says so: in a Safari tab on an iPhone, never
/// before on this device.
///
/// The shell only opens after sign-in and consent, so S5 never covers S1 or
/// S2. S5 is marked as shown before it opens, so it shows at most once,
/// however it is closed.
class HomeScreenHintGate extends ConsumerStatefulWidget {
  /// Creates the gate around [child].
  const new({super.key, required this.child});

  /// The navigation shell.
  final Widget child;

  @override
  ConsumerState<HomeScreenHintGate> createState() => _HomeScreenHintGateState();
}

class _HomeScreenHintGateState extends ConsumerState<HomeScreenHintGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showIfNeeded());
  }

  void _showIfNeeded() {
    if (!mounted) return;
    final service = ref.read(homeScreenHintServiceProvider);
    if (!shouldShowHomeScreenHint(service)) return;
    service.markShown();
    unawaited(showHomeScreenHintSheet(context));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
