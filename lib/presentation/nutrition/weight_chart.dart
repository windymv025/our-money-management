import 'dart:math' as math;

import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/nutrition/weight_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/reports/category_chart.dart'
    show reportsTextStacked;
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Height of the painted lines of the weight chart.
const double weightChartHeight = 160;

/// Width of the lines of the weight chart.
const double weightChartLineWidth = 2;

/// Diameter of the point drawn for each weigh-in.
const double weightChartPointSize = 6;

/// Key of the `weight-chart` (the chart, its legend and the toggle).
const ValueKey<String> mealsWeightChartKey = ValueKey('meals-weight-chart');

/// Key of the painted lines.
const ValueKey<String> mealsWeightLinesKey = ValueKey('meals-weight-lines');

/// Key of the "Xem dạng bảng" / "Xem dạng biểu đồ" button.
const ValueKey<String> mealsWeightToggleKey = ValueKey('meals-weight-toggle');

/// Key of the weight table.
const ValueKey<String> mealsWeightTableKey = ValueKey('meals-weight-table');

/// The date of a weigh-in as the log shows it, in [language].
String weightDayText(CalendarDay day, AppLanguage language) =>
    formatDay(day.year, day.month, day.day, language);

/// The `weight-chart` of the Cân nặng card: the lines of [data] (weigh-ins as
/// points joined by a thin line, the plan line solid, the goal dashed), a text
/// legend and "Xem dạng bảng", which swaps the lines for a table of [rows].
/// The lines are painted inside a [RepaintBoundary] and left out of the screen
/// reader tree; the table and the legend carry the same figures.
class WeightChart extends StatefulWidget {
  /// Creates the chart.
  const new({
    super.key,
    required this.data,
    required this.rows,
    required this.language,
  });

  /// What the lines draw.
  final WeightChartData data;

  /// The weigh-ins for the table, newest first.
  final List<WeightLogRow> rows;

  /// The language of dates and numbers.
  final AppLanguage language;

  @override
  State<WeightChart> createState() => _WeightChartState();
}

class _WeightChartState extends State<WeightChart> {
  bool _table = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final data = widget.data;
    final locale = Localizations.localeOf(context).toString();
    final latest = data.actual.last;
    final hasPlan = data.plan.isNotEmpty;
    String goalText(double kg) =>
        l10n.mealsWeightValue(formatOneDecimal(kg, locale));
    return Padding(
      key: mealsWeightChartKey,
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_table)
            _WeightTable(rows: widget.rows, language: widget.language)
          else
            Semantics(
              container: true,
              label: l10n.mealsWeightChartLabel(
                formatOneDecimal(latest.kg, locale),
              ),
              excludeSemantics: true,
              child: RepaintBoundary(
                child: SizedBox(
                  key: mealsWeightLinesKey,
                  height: weightChartHeight,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _WeightPainter(
                      data: data,
                      actualColor: colors.primary,
                      planColor: colors.chartLine,
                      goalColor: colors.onSurfaceVariant,
                      gridColor: colors.outlineVariant,
                    ),
                  ),
                ),
              ),
            ),
          if (!_table) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            _LegendRow(
              label: l10n.mealsWeightLegendActual,
              color: colors.primary,
              dashed: false,
              dot: true,
            ),
            if (hasPlan)
              _LegendRow(
                label: l10n.mealsWeightLegendPlan,
                color: colors.chartLine,
                dashed: false,
              ),
            if (data.goalKg != null)
              _LegendRow(
                label:
                    '${l10n.mealsWeightLegendGoal} ${goalText(data.goalKg!)}',
                color: colors.onSurfaceVariant,
                dashed: true,
              ),
          ],
          const SizedBox(height: AppSpacing.spaceXs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: mealsWeightToggleKey,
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
  const new({
    required this.label,
    required this.color,
    required this.dashed,
    this.dot = false,
  });

  final String label;
  final Color color;
  final bool dashed;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: Row(
        children: [
          ExcludeSemantics(
            child: CustomPaint(
              size: const Size(24, 8),
              painter: _SamplePainter(color: color, dashed: dashed, dot: dot),
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}

class _SamplePainter extends CustomPainter {
  const new({required this.color, required this.dashed, required this.dot});

  final Color color;
  final bool dashed;
  final bool dot;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height / 2)
      ..lineTo(size.width, size.height / 2);
    _strokePath(canvas, path, color, dashed: dashed);
    if (dot) {
      canvas.drawCircle(
        Offset(size.width / 2, size.height / 2),
        weightChartPointSize / 2,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_SamplePainter old) =>
      old.color != color || old.dashed != dashed || old.dot != dot;
}

void _strokePath(
  Canvas canvas,
  Path path,
  Color color, {
  required bool dashed,
  double width = weightChartLineWidth,
}) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  if (!dashed) {
    canvas.drawPath(path, paint);
    return;
  }
  const dash = 4.0;
  const gap = 3.0;
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += dash + gap) {
      canvas.drawPath(
        metric.extractPath(at, math.min(at + dash, metric.length)),
        paint,
      );
    }
  }
}

/// Draws the plan line, the dashed goal line and the weigh-ins of [data]; no
/// axis labels. Everything it needs is in [data]: nothing is derived here.
class _WeightPainter extends CustomPainter {
  const new({
    required this.data,
    required this.actualColor,
    required this.planColor,
    required this.goalColor,
    required this.gridColor,
  });

  final WeightChartData data;
  final Color actualColor;
  final Color planColor;
  final Color goalColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = weightChartPointSize;
    final spanDays = data.lastDay.utcMidnight
        .difference(data.firstDay.utcMidnight)
        .inDays;
    final spanKg = data.maxKg - data.minKg;
    const top = inset;
    final bottom = size.height - inset;
    double xOf(CalendarDay day) {
      if (spanDays <= 0) return size.width / 2;
      final days = day.utcMidnight.difference(data.firstDay.utcMidnight).inDays;
      return inset + days / spanDays * (size.width - 2 * inset);
    }

    double yOf(double kg) =>
        bottom - (kg - data.minKg) / spanKg * (bottom - top);

    canvas.drawLine(
      Offset(0, bottom + inset / 2),
      Offset(size.width, bottom + inset / 2),
      Paint()
        ..color = gridColor
        ..strokeWidth = 1,
    );

    final goal = data.goalKg;
    if (goal != null) {
      final path = Path()
        ..moveTo(0, yOf(goal))
        ..lineTo(size.width, yOf(goal));
      _strokePath(canvas, path, goalColor, dashed: true, width: 1.5);
    }

    if (data.plan.length > 1) {
      final path = Path();
      for (final (index, point) in data.plan.indexed) {
        final offset = Offset(xOf(point.day), yOf(point.kg));
        if (index == 0) {
          path.moveTo(offset.dx, offset.dy);
        } else {
          path.lineTo(offset.dx, offset.dy);
        }
      }
      _strokePath(canvas, path, planColor, dashed: false);
    }

    if (data.actual.length > 1) {
      final path = Path();
      for (final (index, point) in data.actual.indexed) {
        final offset = Offset(xOf(point.day), yOf(point.kg));
        if (index == 0) {
          path.moveTo(offset.dx, offset.dy);
        } else {
          path.lineTo(offset.dx, offset.dy);
        }
      }
      _strokePath(
        canvas,
        path,
        actualColor.withValues(alpha: 0.5),
        dashed: false,
        width: 1,
      );
    }
    final dot = Paint()..color = actualColor;
    for (final point in data.actual) {
      canvas.drawCircle(
        Offset(xOf(point.day), yOf(point.kg)),
        weightChartPointSize / 2,
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(_WeightPainter old) =>
      old.data != data ||
      old.actualColor != actualColor ||
      old.planColor != planColor ||
      old.goalColor != goalColor ||
      old.gridColor != gridColor;
}

/// The table: Ngày · Thực tế · Kế hoạch · Chênh, newest first. With large
/// text each row stacks its four figures.
class _WeightTable extends StatelessWidget {
  const new({required this.rows, required this.language});

  final List<WeightLogRow> rows;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    final stacked = reportsTextStacked(context);
    final headingStyle = AppTypography.labelMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    final cellStyle = AppTypography.bodyMd.copyWith(color: colors.onSurface);
    final numberStyle = cellStyle.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget cell(String text, TextStyle style, {bool end = true}) => Text(
      text,
      textAlign: end && !stacked ? TextAlign.end : TextAlign.start,
      style: style,
    );

    Widget row(List<Widget> cells, {Key? key}) => Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: cells,
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, cell) in cells.indexed) ...[
                  if (index > 0) const SizedBox(width: AppSpacing.spaceXs),
                  Expanded(flex: index == 0 ? 4 : 3, child: cell),
                ],
              ],
            ),
    );

    String kg(double value) => formatOneDecimal(value, locale);
    String diff(WeightVsPlan? vs) {
      if (vs == null) return '–';
      final value = (vs.behindKg * 10).round() / 10;
      final sign = value > 0 ? '+' : (value < 0 ? '−' : '');
      return l10n.mealsWeightDiffValue(sign, kg(value.abs()));
    }

    return Column(
      key: mealsWeightTableKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: row([
            cell(l10n.mealsWeightTableDay, headingStyle, end: false),
            cell(l10n.mealsWeightLegendActual, headingStyle),
            cell(l10n.mealsWeightLegendPlan, headingStyle),
            cell(l10n.mealsWeightTableDiff, headingStyle),
          ]),
        ),
        Divider(height: AppSpacing.spaceXs, color: colors.outlineVariant),
        for (final item in rows)
          row(key: ValueKey('meals-weight-table-${item.entry.id}'), [
            cell(
              weightDayText(item.entry.occurredOn, language),
              cellStyle,
              end: false,
            ),
            cell(kg(item.entry.weightKg), numberStyle),
            cell(
              item.vsPlan == null ? '–' : kg(item.vsPlan!.planKg),
              numberStyle,
            ),
            cell(diff(item.vsPlan), numberStyle),
          ]),
      ],
    );
  }
}
