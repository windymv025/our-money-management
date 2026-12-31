import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// DESIGN `day-group`: the block of one day, on `surface-container-lowest`
/// (`surface-container` in dark mode, where the lowest surface is darker than
/// the page and the block would melt into it) with `rounded.md` corners and
/// the `level-1-row` shadow (none in dark mode). It holds the [header] of the
/// day (the `day-group-header`, with no line under it) and the [rows], each
/// separated from the next by a 1px `outline-variant` hairline that starts
/// [DayGroupTokens.dividerInsetStart] from the start edge, under the text and
/// not under the icon.
///
/// The block and its hairlines are decoration: screen readers and the focus
/// pass through them to the header and the rows. Without a [header] (Home ›
/// "Giao dịch gần đây") the block is only its rows. Blocks of two days are
/// [dayGroupGap] apart; the list that builds them puts that gap.
///
/// A [flat] block (the day lists of the book and of an account) has no
/// corners, border or shadow: it runs from edge to edge, the band of its
/// [header] parting it from the day above.
class DayGroup extends StatelessWidget {
  /// Creates the block of [rows] under [header].
  const new({super.key, required this.rows, this.header, this.flat = false});

  /// Whether the block runs from edge to edge, without the look of a card.
  final bool flat;

  /// The `day-group-header`, or `null` for a block without a day heading.
  final Widget? header;

  /// The rows (and, for a day with a note, the note card before them), each
  /// one a full-width widget.
  final List<Widget> rows;

  /// The distance between two blocks (DESIGN `day-group` `gap`).
  static const double dayGroupGap = AppSpacing.spaceSm;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(AppRadius.lg));
    final header = this.header;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ?header,
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) DayGroupDivider(inset: !flat),
          row,
        ],
      ],
    );
    if (flat) {
      return ColoredBox(color: dayGroupBackground(context), child: content);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dayGroupBackground(context),
        borderRadius: radius,
        border: Border.all(color: context.appColors.outlineVariant),
        boxShadow: context.appElevation.level1,
      ),
      child: ClipRRect(borderRadius: radius, child: content),
    );
  }
}

/// The background of a [DayGroup]: `surface-container-lowest`, the card
/// layer, in both modes (DESIGN `day-group` `background` and
/// `backgroundDark`; Calm Layers).
Color dayGroupBackground(BuildContext context) =>
    context.appColors.surfaceContainerLowest;

/// The background of a selected row of a [DayGroup]: `surface-container` in
/// both modes (DESIGN `transaction-row` `selectedBackground`).
Color dayGroupSelectedBackground(BuildContext context) =>
    context.appColors.surfaceContainer;

/// The background of the band of a day (DESIGN `day-group-header`): a tint of
/// the colour theme over the card, so it stands apart from the rows.
Color dayBandBackground(BuildContext context) {
  final colors = context.appColors;
  return Color.alphaBlend(
    Theme.of(context).brightness == Brightness.dark
        ? colors.primary.withValues(
            alpha: DayGroupHeaderTokens.backgroundOpacityDark,
          )
        : colors.primaryFixed.withValues(
            alpha: DayGroupHeaderTokens.backgroundOpacity,
          ),
    colors.surfaceContainerLowest,
  );
}

/// The hairlines above and under the band of a day.
Color dayBandHairline(BuildContext context) {
  final colors = context.appColors;
  final dark = Theme.of(context).brightness == Brightness.dark;
  return Color.alphaBlend(
    colors.primary.withValues(
      alpha: dark
          ? DayGroupHeaderTokens.hairlineOpacityDark
          : DayGroupHeaderTokens.hairlineOpacity,
    ),
    dark ? colors.surfaceContainerLowest : colors.primaryFixed,
  );
}

/// The hover and pressed layer of the band of a day.
Color dayGroupHeaderStateBackground(BuildContext context) => context
    .appColors
    .primary
    .withValues(alpha: DayGroupHeaderTokens.stateLayerOpacity);

/// The hairline between two rows of a [DayGroup]: decoration, never read.
class DayGroupDivider extends StatelessWidget {
  /// Creates the hairline.
  const new({super.key, this.inset = true});

  /// Whether it starts under the text of the rows, not at the edge.
  final bool inset;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: EdgeInsetsDirectional.only(
        start: inset ? DayGroupTokens.dividerInsetStart : 0,
      ),
      child: SizedBox(
        height: DayGroupTokens.dividerHeight,
        child: ColoredBox(
          key: const ValueKey('day-group-divider'),
          color: context.appColors.outlineVariant,
        ),
      ),
    ),
  );
}
