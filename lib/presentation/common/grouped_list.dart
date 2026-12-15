import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// DESIGN `grouped-list`: one content group of a screen. A small bold
/// [title] on the screen background, then one white card ([rows] separated
/// by thin inset hairlines), an optional tonal [action] inside the card at
/// the end, and an optional [footer] note under the card.
///
/// The title is a heading for screen readers. Rows keep their own taps and
/// padding; the card only clips and separates them.
class GroupedListSection extends StatelessWidget {
  /// Creates a group.
  const new({
    super.key,
    required this.rows,
    this.title,
    this.titleTrailing,
    this.footer,
    this.action,
    this.dividerInsetStart = GroupedListTokens.textInset,
  });

  /// The group title, or `null` for a card without a title.
  final String? title;

  /// Something at the end of the title line, such as a group total or a
  /// link.
  final Widget? titleTrailing;

  /// The rows of the card, top to bottom.
  final List<Widget> rows;

  /// A note under the card, in `body-sm` `on-surface-muted`.
  final String? footer;

  /// An action that belongs to the group: a `TonalButton` shown inside the
  /// card after the last row.
  final Widget? action;

  /// Where the hairline between two rows starts: the start of the row text
  /// (16 without a leading icon, `GroupedListTokens.leadingSlot` more with
  /// one).
  final double dividerInsetStart;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.lg));
    final items = <Widget>[
      for (final (index, row) in rows.indexed) ...[
        if (index > 0)
          Divider(
            height: GroupedListTokens.dividerHeight,
            thickness: GroupedListTokens.dividerHeight,
            indent: dividerInsetStart,
            color: colors.outlineVariant,
          ),
        row,
      ],
      if (action case final action?) ...[
        if (rows.isNotEmpty)
          Divider(
            height: GroupedListTokens.dividerHeight,
            thickness: GroupedListTokens.dividerHeight,
            color: colors.outlineVariant,
          ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceSmMd),
          child: action,
        ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title case final title?)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: GroupedListTokens.titleInset,
              end: GroupedListTokens.titleInset,
              bottom: AppSpacing.spaceSm,
            ),
            child: Row(
              children: [
                Expanded(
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
                ?titleTrailing,
              ],
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: radius,
            border: Border.all(color: colors.outlineVariant),
            boxShadow: context.appElevation.level1,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: items,
              ),
            ),
          ),
        ),
        if (footer case final footer?)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: GroupedListTokens.titleInset,
              end: GroupedListTokens.titleInset,
              top: AppSpacing.spaceSm,
            ),
            child: Text(
              footer,
              style: AppTypography.bodySm.copyWith(
                color: colors.onSurfaceMuted,
              ),
            ),
          ),
      ],
    );
  }
}

/// DESIGN `grouped-list`: [sections] one under the other, `space-lg` apart.
class GroupedList extends StatelessWidget {
  /// Creates the list.
  const new({super.key, required this.sections});

  /// The groups, top to bottom: [GroupedListSection]s, or a `DangerZone`.
  final List<Widget> sections;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (index, section) in sections.indexed) ...[
        if (index > 0) const SizedBox(height: GroupedListTokens.groupGap),
        section,
      ],
    ],
  );
}

/// A [GroupedListSection] card for a long list: the same card (fill, border,
/// shadow, corners, hairlines between rows) as a sliver, whose rows are
/// built only as they scroll into view. It has no title, footer or action;
/// put those in their own slivers.
class GroupedListSliver extends StatelessWidget {
  /// Creates the card of [rowCount] rows, row `i` built by [rowBuilder].
  const new({
    super.key,
    required this.rowCount,
    required this.rowBuilder,
    this.dividerInsetStart = GroupedListTokens.textInset,
  });

  /// The number of rows.
  final int rowCount;

  /// Builds row `index`.
  final IndexedWidgetBuilder rowBuilder;

  /// Where the hairline between two rows starts, as in
  /// [GroupedListSection.dividerInsetStart].
  final double dividerInsetStart;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.lg));
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: radius,
        border: Border.all(color: colors.outlineVariant),
        boxShadow: context.appElevation.level1,
      ),
      sliver: SliverList.separated(
        itemCount: rowCount,
        // A row keeps its own ink layer: the card is painted by the sliver.
        itemBuilder: (context, index) {
          Widget row = Material(
            type: MaterialType.transparency,
            child: rowBuilder(context, index),
          );
          // The first and last rows follow the card's rounded corners, so
          // ink does not spill past them.
          if (index == 0 || index == rowCount - 1) {
            row = ClipRRect(
              borderRadius: BorderRadius.vertical(
                top: index == 0 ? radius.topLeft : Radius.zero,
                bottom: index == rowCount - 1 ? radius.bottomLeft : Radius.zero,
              ),
              child: row,
            );
          }
          return row;
        },
        separatorBuilder: (context, _) => Divider(
          height: GroupedListTokens.dividerHeight,
          thickness: GroupedListTokens.dividerHeight,
          indent: dividerInsetStart,
          color: colors.outlineVariant,
        ),
      ),
    );
  }
}

/// The title line of a group, as [GroupedListSection] draws it, for a card
/// made of slivers ([GroupedListSliver]): a heading for screen readers.
class GroupedListHeading extends StatelessWidget {
  /// Creates the heading showing [title].
  const new(this.title, {super.key});

  /// The group title.
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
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
          color: context.appColors.groupTitle,
        ),
      ),
    ),
  );
}
