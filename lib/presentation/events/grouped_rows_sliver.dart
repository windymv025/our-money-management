import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// A Calm Layers group (the look of `GroupedListSection`) whose rows are
/// built lazily: a title and [count] rows on one rounded `surface` card,
/// with a hairline between rows. A group of events is a data-driven list, so
/// it is a sliver (`SliverList.builder`) rather than a column of every row.
///
/// [idOf] gives the stable ID of a row, used as its key.
class GroupedRowsSliver extends StatelessWidget {
  /// Creates the group.
  const new({
    super.key,
    required this.count,
    required this.idOf,
    required this.rowBuilder,
    this.title,
    this.dividerInsetStart = GroupedListTokens.textInset,
  });

  /// The title above the card, or `null`.
  final String? title;

  /// How many rows.
  final int count;

  /// The ID of the row at an index.
  final String Function(int index) idOf;

  /// Builds the row at an index.
  final Widget Function(BuildContext context, int index) rowBuilder;

  /// Where the hairline between two rows starts.
  final double dividerInsetStart;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final title = this.title;
    return SliverMainAxisGroup(
      slivers: [
        if (title != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: GroupedListTokens.titleInset,
                end: GroupedListTokens.titleInset,
                bottom: AppSpacing.spaceSm,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: AppTypography.groupTitle.copyWith(
                    color: colors.groupTitle,
                  ),
                ),
              ),
            ),
          ),
        SliverList.builder(
          itemCount: count,
          findChildIndexCallback: (key) {
            if (key is! ValueKey<String>) return null;
            for (var i = 0; i < count; i++) {
              if (idOf(i) == key.value) return i;
            }
            return null;
          },
          itemBuilder: (context, index) => KeyedSubtree(
            key: ValueKey(idOf(index)),
            child: _RowFrame(
              first: index == 0,
              last: index == count - 1,
              dividerInsetStart: dividerInsetStart,
              child: rowBuilder(context, index),
            ),
          ),
        ),
      ],
    );
  }
}

class _RowFrame extends StatelessWidget {
  const new({
    required this.first,
    required this.last,
    required this.dividerInsetStart,
    required this.child,
  });

  final bool first;
  final bool last;
  final double dividerInsetStart;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = Radius.circular(AppRadius.lg);
    return ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: first ? radius : Radius.zero,
        bottom: last ? radius : Radius.zero,
      ),
      child: ColoredBox(
        color: colors.surfaceContainerLowest,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!first)
                Divider(
                  height: GroupedListTokens.dividerHeight,
                  thickness: GroupedListTokens.dividerHeight,
                  indent: dividerInsetStart,
                  color: colors.outlineVariant,
                ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
