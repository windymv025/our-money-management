import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Maximum width of a [ConfirmDialog] (DESIGN `confirm-dialog` `maxWidth`).
const double confirmDialogMaxWidth = 560;

/// DESIGN `confirm-dialog`: a `surface-container-lowest` card with
/// `rounded.xl` corners, `space-lg` padding and the `level-3` shadow, at
/// most [confirmDialogMaxWidth] wide (on a phone, the window less its
/// margin on each side), over the `scrim` at 0.32 (the theme's
/// `dialogTheme`).
///
/// The [title] (`headline-sm`, `on-surface`), the [body] (`body-md`,
/// `on-surface-variant`) and an optional [status] line scroll when the text
/// is large; the [actions], `TextButton`s with "Huỷ" first, stay at the
/// bottom, aligned to the end, and stack when they do not fit on one line.
///
/// Show it with `showDialog`.
class ConfirmDialog extends StatelessWidget {
  /// Creates the dialog.
  const new({
    super.key,
    required this.title,
    required this.body,
    required this.actions,
    this.status,
  });

  /// The question, for example "Đăng xuất khỏi máy này?".
  final String title;

  /// What happens if the user confirms.
  final String body;

  /// A line under the [body], such as progress or an error, or `null`.
  final Widget? status;

  /// The buttons, "Huỷ" first.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final margin = windowClassOf(context).margin;
    const radius = BorderRadius.all(Radius.circular(AppRadius.xl));
    final status = this.status;
    return Dialog(
      elevation: 0,
      backgroundColor: Colors.transparent,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: margin,
        vertical: AppSpacing.spaceLg,
      ),
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: title,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: confirmDialogMaxWidth),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: radius,
              boxShadow: context.appElevation.level3,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceLg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: AppTypography.headlineSm.copyWith(
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.spaceMd),
                          Text(
                            body,
                            style: AppTypography.bodyMd.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          if (status != null) ...[
                            const SizedBox(height: AppSpacing.spaceMd),
                            status,
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceLg),
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: AppSpacing.spaceSm,
                    children: actions,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
