import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';

/// The frame of a full-screen edit screen, such as the record form: the
/// [AppTopBar] with a close (✕) button and [title] over [child].
///
/// Its route sits at the root, outside the navigation shell, so it has no
/// bottom bar or sidebar; ✕ returns to the screen underneath, which keeps
/// its state, or runs [onClose] when given (for example to ask before
/// dropping unsaved changes).
class FullScreenPage extends StatelessWidget {
  /// Creates a full-screen page.
  const new({
    super.key,
    required this.title,
    required this.child,
    this.onClose,
  });

  /// The title in the top bar.
  final String title;

  /// What ✕ does; `null` pops the route.
  final VoidCallback? onClose;

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(
        title: title,
        leading: AppTopBarLeading.close,
        onLeadingPressed: onClose,
      ),
      body: child,
    );
  }
}
