import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// DESIGN `day-group`: the block of one day, on `surface-container-lowest`
/// with `rounded.md` corners and the `level-1-row` shadow (none in dark
/// mode). It holds the [header] of the day (the `day-group-header`, with no
/// line under it) and the [rows], each separated from the next by a 1px
/// `outline-variant` hairline that starts [DayGroupTokens.dividerInsetStart]
/// from the start edge, under the text and not under the icon.
///
/// The block and its hairlines are decoration: screen readers and the focus
/// pass through them to the header and the rows. Without a [header] (Home ›
/// "Giao dịch gần đây") the block is only its rows. Blocks of two days are
/// [dayGroupGap] apart; the list that builds them puts that gap.
class DayGroup extends StatelessWidget {
  /// Creates the block of [rows] under [header].
  const new({super.key, required this.rows, this.header});

  /// The `day-group-header`, or `null` for a block without a day heading.
  final Widget? header;

  /// The rows (and, for a day with a note, the note card before them), each
  /// one a full-width widget.
  final List<Widget> rows;

  /// The distance between two blocks (DESIGN `day-group` `gap`).
  static const double dayGroupGap = AppSpacing.spaceSm;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    final header = this.header;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: radius,
        boxShadow: context.appElevation.level1Row,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            ?header,
            for (final (index, row) in rows.indexed) ...[
              if (index > 0) const DayGroupDivider(),
              row,
            ],
          ],
        ),
      ),
    );
  }
}

/// The hairline between two rows of a [DayGroup]: decoration, never read.
class DayGroupDivider extends StatelessWidget {
  /// Creates the hairline.
  const new({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsetsDirectional.only(
        start: DayGroupTokens.dividerInsetStart,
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
