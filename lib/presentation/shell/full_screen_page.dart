import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';

/// The frame of a full-screen edit screen, such as the record form: the
/// [AppTopBar] with a close (✕) button and [title] over [child].
///
/// Its route sits at the root, outside the navigation shell, so it has no
/// bottom bar or sidebar; ✕ returns to the screen underneath, which keeps
/// its state.
class FullScreenPage extends StatelessWidget {
  /// Creates a full-screen page.
  const new({super.key, required this.title, required this.child});

  /// The title in the top bar.
  final String title;

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(title: title, leading: AppTopBarLeading.close),
      body: child,
    );
  }
}
