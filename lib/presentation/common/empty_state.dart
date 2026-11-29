import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the empty-state icon (DESIGN `empty-state` `iconSize`).
const double emptyStateIconSize = 48;

/// Inner padding of the empty state (DESIGN `empty-state` `padding`:
/// `space-xl` vertical, `space-md` horizontal).
const EdgeInsets emptyStatePadding = EdgeInsets.symmetric(
  vertical: AppSpacing.spaceXl,
  horizontal: AppSpacing.spaceMd,
);

/// DESIGN `empty-state`: an icon, a one-sentence title, a one-sentence
/// explanation and at most one [action] button, centred in the available
/// space.
///
/// It scrolls when large text makes it taller than that space. [padding]
/// lies inside the scroll view, so the content can scroll under translucent
/// bars while staying clear of them at rest.
class EmptyState extends StatelessWidget {
  /// Creates an empty state.
  const new({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.padding = EdgeInsets.zero,
    this.action,
  });

  /// The icon, drawn in `on-surface-variant`.
  final IconData icon;

  /// The title (`headline-sm`, `on-surface`).
  final String title;

  /// The explanation (`body-md`, `on-surface-variant`).
  final String body;

  /// Space around the empty state inside the scroll view.
  final EdgeInsets padding;

  /// The one button under the explanation, or `null` for none.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final minHeight = constraints.hasBoundedHeight
            ? (constraints.maxHeight - padding.vertical).clamp(
                0.0,
                double.infinity,
              )
            : 0.0;
        return SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(
              child: Padding(
                padding: emptyStatePadding,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: emptyStateIconSize,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(height: AppSpacing.spaceMd),
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: AppTypography.headlineSm.copyWith(
                          color: colors.onSurface,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    Text(
                      body,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (action case final button?) ...[
                      const SizedBox(height: AppSpacing.spaceMd),
                      button,
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
