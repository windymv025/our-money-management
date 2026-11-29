import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/presentation/update/update_required_screen.dart';

/// Shows S7 ([UpdateRequiredScreen]) instead of [child] while this build is
/// below the Remote Config `min_app_version` ([updateRequiredProvider]).
///
/// Placed in the `builder` of the app, around the router: while blocked,
/// nothing else is built (no sign-in, consent, shell, dialog or sheet). The
/// router keeps its location, so when `min_app_version` is lowered again
/// the app returns to the same screen; dialogs and sheets that were open,
/// and input not saved yet, are lost. Values that load or fail never
/// block.
class UpdateRequiredGate extends ConsumerWidget {
  /// Creates the gate around [child].
  const new({super.key, required this.child});

  /// The app: the router and everything it shows.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(updateRequiredProvider) ? const UpdateRequiredScreen() : child;
}
