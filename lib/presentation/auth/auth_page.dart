import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/sync/offline_banner.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Widest the content of a sign-in screen gets.
const double authContentMaxWidth = 480;

/// Size of the progress ring inside a button while its action runs.
const double buttonProgressSize = 18;

/// The frame of the sign-in screens: an optional [AppTopBar] with a back
/// button and [title], then [children] in a column at most
/// [authContentMaxWidth] wide, centred, scrolling when large text makes it
/// taller than the screen. While offline the [OfflineBanner] shows under
/// the top bar, or at the top without one (S1).
class AuthPage extends StatelessWidget {
  /// Creates the frame. Without [title] there is no top bar (S1).
  const new({super.key, required this.children, this.title});

  /// The top bar title, or `null` for no top bar.
  final String? title;

  /// The content, stretched to the column width.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Scaffold(
      appBar: title == null
          ? null
          : AppTopBar(title: title, leading: AppTopBarLeading.back),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // With a title, the banner is in the top bar.
            if (title == null) const OfflineBanner(),
            Expanded(child: _content()),
          ],
        ),
      ),
    );
  }

  Widget _content() => LayoutBuilder(
    builder: (context, constraints) {
      const padding = EdgeInsets.all(AppSpacing.margin);
      return SingleChildScrollView(
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - padding.vertical).clamp(
              0.0,
              double.infinity,
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: authContentMaxWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// The child of a button whose action may be running: [label], after a
/// progress ring while [busy].
class ButtonLabel extends StatelessWidget {
  /// Creates the button child.
  const new(this.label, {super.key, this.busy = false});

  /// The button text.
  final String label;

  /// Whether the button's action is running.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, textAlign: TextAlign.center);
    if (!busy) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox.square(
          dimension: buttonProgressSize,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: AppSpacing.spaceSm),
        Flexible(child: text),
      ],
    );
  }
}
