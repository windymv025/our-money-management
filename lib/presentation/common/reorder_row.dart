import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// A heading in a reorder mode (S24, S30): a section that cannot move.
class ReorderHeading extends StatelessWidget {
  /// Creates the heading showing [text].
  const new(this.text, {super.key});

  /// The heading text.
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.spaceXs,
      vertical: AppSpacing.spaceSm,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppTypography.labelLg.copyWith(
          color: context.appColors.onSurfaceVariant,
        ),
      ),
    ),
  );
}

/// One row of a reorder mode (S24, S30), inside a `ReorderableListView`
/// with `buildDefaultDragHandles: false`: a drag handle, the [title], and
/// "Lên" / "Xuống" buttons that call [onMove], each with a label that
/// names [title] for screen readers. [extra] (for example "Chuyển tới
/// nhóm…") comes last.
class ReorderRow extends StatelessWidget {
  /// Creates the row at [index] of [count] items.
  const new({
    super.key,
    required this.index,
    required this.count,
    required this.title,
    required this.onMove,
    this.heading = false,
    this.extra,
  });

  /// The place of the row in its list.
  final int index;

  /// The number of rows in its list.
  final int count;

  /// The name of the item.
  final String title;

  /// Whether the item heads a section (a group, a parent category): its
  /// name is a heading, in `on-surface-variant`.
  final bool heading;

  /// Moves the item from one place to another.
  final void Function(int from, int to) onMove;

  /// A widget after "Xuống", or `null`.
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final extra = this.extra;
    final name = Text(
      title,
      style: AppTypography.labelLg.copyWith(
        color: heading ? colors.onSurfaceVariant : colors.onSurface,
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.spaceXs,
        children: [
          ReorderableDragStartListener(
            index: index,
            child: Semantics(
              label: l10n.reorderDragHandle(title),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceSmMd),
                child: Icon(
                  Symbols.drag_handle_rounded,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          if (heading) Semantics(header: true, child: name) else name,
          TextButton(
            onPressed: index > 0 ? () => onMove(index, index - 1) : null,
            child: Text(
              l10n.reorderMoveUp,
              semanticsLabel: l10n.reorderMoveUpLabel(title),
            ),
          ),
          TextButton(
            onPressed: index < count - 1
                ? () => onMove(index, index + 1)
                : null,
            child: Text(
              l10n.reorderMoveDown,
              semanticsLabel: l10n.reorderMoveDownLabel(title),
            ),
          ),
          ?extra,
        ],
      ),
    );
  }
}
