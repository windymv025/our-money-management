import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// DESIGN `bottom-action-bar`: the actions of a detail screen at thumb
/// reach (S12 Chi tiết Giao dịch). The [start] action (a
/// `DangerTonalButton` at its label width) sits at the start, the [end]
/// action (a primary `FilledButton`) fills the rest. At a text scale of
/// [BottomActionBarTokens.stackAtScale] both buttons are full width, [end]
/// on top. With only one of them it fills the bar; with none there is no bar.
///
/// The bar is `surface` at 92% with a 24 px backdrop blur and the
/// `bar-bottom` hairline. Put it where the bottom of the screen is, above
/// the bottom navigation.
class BottomActionBar extends StatelessWidget {
  /// Creates the bar.
  const new({super.key, this.start, this.end});

  /// The destructive action, or `null`.
  final Widget? start;

  /// The main action, or `null`.
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    if (start == null && end == null) return const SizedBox.shrink();
    final colors = context.appColors;
    final stack =
        MediaQuery.textScalerOf(context).scale(1) >=
        BottomActionBarTokens.stackAtScale;
    final Widget actions;
    if (start == null || end == null) {
      actions = SizedBox(width: double.infinity, child: start ?? end);
    } else if (stack) {
      actions = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          end!,
          const SizedBox(height: AppSpacing.spaceSmMd),
          start!,
        ],
      );
    } else {
      actions = Row(
        children: [
          start!,
          const SizedBox(width: AppSpacing.spaceSmMd),
          Expanded(child: end!),
        ],
      );
    }
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: BottomActionBarTokens.backdropBlur,
          sigmaY: BottomActionBarTokens.backdropBlur,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface.withValues(
              alpha: BottomActionBarTokens.backgroundOpacity,
            ),
            boxShadow: context.appElevation.barBottom,
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.margin,
                vertical: AppSpacing.spaceSmMd,
              ),
              child: actions,
            ),
          ),
        ),
      ),
    );
  }
}
