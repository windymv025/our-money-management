import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/nutrition/week_table.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/reports/category_chart.dart'
    show reportsTextStacked;
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Height of the painted bars of the deficit chart.
const double deficitChartHeight = 140;

/// Key of the Thâm hụt card.
const ValueKey<String> mealsDeficitCardKey = ValueKey('meals-deficit-card');

/// Key of the deficit chart (the bars, the legend and the toggle).
const ValueKey<String> mealsDeficitChartKey = ValueKey('meals-deficit-chart');

/// Key of the painted bars.
const ValueKey<String> mealsDeficitBarsKey = ValueKey('meals-deficit-bars');

/// Key of the "Xem dạng bảng" / "Xem dạng biểu đồ" button.
const ValueKey<String> mealsDeficitToggleKey = ValueKey('meals-deficit-toggle');

/// Key of the deficit table.
const ValueKey<String> mealsDeficitTableKey = ValueKey('meals-deficit-table');

/// The Thâm hụt card of the Cá nhân tab (FR-77): the deficit reached against
/// the deficit needed up to today, the weight it should have taken off, and
/// the weeks as bars, with "Xem dạng bảng".
class NutritionDeficitCard extends ConsumerWidget {
  /// Creates the card for the profile [profileId].
  const new({super.key, required this.profileId});

  /// The profile shown.
  final String profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final summary = ref.watch(deficitOfProvider(profileId));
    return GroupedListSection(
      key: mealsDeficitCardKey,
      title: l10n.mealsDeficitCardTitle,
      rows: [
        if (summary == null)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Text(
              l10n.mealsDeficitEmpty,
              style: AppTypography.bodyMd.copyWith(
                color: context.appColors.onSurfaceVariant,
              ),
            ),
          )
        else
          _DeficitBody(summary: summary),
      ],
    );
  }
}

class _DeficitBody extends StatefulWidget {
  const new({required this.summary});

  final DeficitToDate summary;

  @override
  State<_DeficitBody> createState() => _DeficitBodyState();
}

class _DeficitBodyState extends State<_DeficitBody> {
  bool _table = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    final summary = widget.summary;
    final done = formatWhole(summary.done, locale);
    final needed = formatWhole(summary.needed, locale);
    final stacked = reportsTextStacked(context);
    final headingStyle = AppTypography.labelMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    final cellStyle = AppTypography.bodyMd.copyWith(
      color: colors.onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget tableRow(List<String> cells, TextStyle style, {Key? key}) => Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final cell in cells) Text(cell, style: style)],
            )
          : Row(
              children: [
                for (final (index, cell) in cells.indexed)
                  Expanded(
                    flex: index == 0 ? 2 : 3,
                    child: Text(
                      cell,
                      style: style,
                      textAlign: index == 0 ? TextAlign.start : TextAlign.end,
                    ),
                  ),
              ],
            ),
    );

    return Padding(
      key: mealsDeficitChartKey,
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.mealsDeficitSummary(done, needed),
            style: AppTypography.labelLg.copyWith(color: colors.onSurface),
          ),
          Text(
            l10n.mealsDeficitLoss(
              formatOneDecimal(summary.estimatedLossKg, locale),
            ),
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          if (_table)
            Column(
              key: mealsDeficitTableKey,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeSemantics(
                  child: tableRow([
                    l10n.mealsDeficitTableWeek,
                    l10n.mealsDeficitLegendDone,
                    l10n.mealsDeficitLegendNeeded,
                  ], headingStyle),
                ),
                Divider(
                  height: AppSpacing.spaceXs,
                  color: colors.outlineVariant,
                ),
                for (final week in summary.weeks)
                  tableRow(
                    key: ValueKey('meals-deficit-table-${week.number}'),
                    [
                      '${week.number}',
                      formatWhole(week.deficitDone, locale),
                      formatWhole(week.deficitNeeded, locale),
                    ],
                    cellStyle,
                  ),
              ],
            )
          else ...[
            Semantics(
              container: true,
              label: l10n.mealsDeficitChartLabel(done, needed),
              excludeSemantics: true,
              child: RepaintBoundary(
                child: SizedBox(
                  key: mealsDeficitBarsKey,
                  height: deficitChartHeight,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _DeficitPainter(
                      weeks: summary.weeks,
                      doneColor: colors.primary,
                      neededColor: colors.onSurfaceVariant,
                      gridColor: colors.outlineVariant,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            _LegendRow(
              label: l10n.mealsDeficitLegendDone,
              color: colors.primary,
              filled: true,
            ),
            _LegendRow(
              label: l10n.mealsDeficitLegendNeeded,
              color: colors.onSurfaceVariant,
              filled: false,
            ),
          ],
          const SizedBox(height: AppSpacing.spaceXs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: mealsDeficitToggleKey,
              onPressed: () => setState(() => _table = !_table),
              icon: Icon(
                _table
                    ? Symbols.bar_chart_rounded
                    : Symbols.table_chart_rounded,
              ),
              label: Text(
                _table ? l10n.reportsShowChart : l10n.reportsShowTable,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const new({required this.label, required this.color, required this.filled});

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 16,
              height: 10,
              decoration: BoxDecoration(
                color: filled ? color : null,
                border: Border.all(color: color, width: 1.5),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMd.copyWith(
                color: context.appColors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws one pair of bars a week: the deficit reached filled, the deficit
/// needed as an outline. Everything it needs is in [weeks].
class _DeficitPainter extends CustomPainter {
  const new({
    required this.weeks,
    required this.doneColor,
    required this.neededColor,
    required this.gridColor,
  });

  final List<WeekRow> weeks;
  final Color doneColor;
  final Color neededColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (weeks.isEmpty) return;
    var top = 0.0;
    for (final week in weeks) {
      if (week.deficitDone > top) top = week.deficitDone;
      if (week.deficitNeeded > top) top = week.deficitNeeded;
    }
    final bottom = size.height - 2;
    canvas.drawLine(
      Offset(0, bottom),
      Offset(size.width, bottom),
      Paint()
        ..color = gridColor
        ..strokeWidth = 1,
    );
    if (top <= 0) return;
    final slot = size.width / weeks.length;
    final bar = (slot / 3).clamp(2.0, 20.0);
    double heightOf(double kcal) => kcal <= 0 ? 0 : kcal / top * (bottom - 4);
    final fill = Paint()..color = doneColor;
    final line = Paint()
      ..color = neededColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final (index, week) in weeks.indexed) {
      final center = slot * index + slot / 2;
      final done = heightOf(week.deficitDone);
      final needed = heightOf(week.deficitNeeded);
      canvas
        ..drawRect(
          Rect.fromLTWH(center - bar - 1, bottom - done, bar, done),
          fill,
        )
        ..drawRect(
          Rect.fromLTWH(center + 1, bottom - needed, bar, needed),
          line,
        );
    }
  }

  @override
  bool shouldRepaint(_DeficitPainter old) =>
      old.weeks != weeks ||
      old.doneColor != doneColor ||
      old.neededColor != neededColor ||
      old.gridColor != gridColor;
}
