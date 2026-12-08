import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/reports/period_trend.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show bookSnapshotProvider;
import 'package:our_money/presentation/budgets/budget_labels.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/reports/category_chart.dart'
    show reportsTextStacked;
import 'package:our_money/presentation/reports/trend_providers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Height of the painted bars and line of the trend chart.
const double trendChartHeight = 160;

/// Width of the remaining line.
const double _lineWidth = 2;

/// Diameter of the point of the remaining line.
const double _pointSize = 6;

/// The "Xu hướng" tab of the reports (S17, Story 10.3), the children of the
/// reports' scroll view under the top tabs. From the top:
///
/// - the period selector `‹ Kỳ 12/2026 ›`: the last of the [trendPeriodCount]
///   periods shown, and the days the window holds ([TrendPeriodChoice]);
/// - the reports' switch [adjustments] ("Loại Giao dịch điều chỉnh"), with
///   "Đã loại Giao dịch điều chỉnh" while it is on;
/// - when filtered to a category ([ReportsTrendCategory]), a chip with its
///   name and a cross that removes the filter;
/// - the `chart-frame`: its title, a text summary line, a bar of Thu and one
///   of Chi per period with the Còn lại line over them (a category: only the
///   bar of its kind), the legend with the values of the period chosen, and
///   "Xem dạng bảng" / "Xem dạng biểu đồ".
///
/// The chart is left out of the screen reader tree; the table holds the same
/// figures. The figures are the reports' ([periodTrend]).
class TrendTab extends ConsumerStatefulWidget {
  /// Creates the tab, with the reports' switch [adjustments] shown in it.
  const new({super.key, required this.adjustments});

  /// The reports' switch "Loại Giao dịch điều chỉnh khỏi Thu/Chi".
  final Widget adjustments;

  @override
  ConsumerState<TrendTab> createState() => _TrendTabState();
}

class _TrendTabState extends ConsumerState<TrendTab> {
  bool _table = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final view = ref.watch(trendViewProvider);
    if (view == null) return const SizedBox.shrink();
    final snapshot = ref.watch(bookSnapshotProvider);
    final language = ref.watch(appLanguageProvider);
    final points = view.points;
    final selected = view.selected;
    final categoryId = view.categoryId;
    final kind = view.categoryKind;
    final showIncome = kind != CategoryKind.expense;
    final showExpense = kind != CategoryKind.income;
    final showRemaining = kind == null;
    String money(int minor) =>
        formatMoney(Money(minor, view.currency), language);
    String spoken(int minor) =>
        spokenMoney(l10n, language, Money(minor, view.currency));
    String day(DateTime date) => formatDayMonth(date.month, date.day, language);
    String fullDay(DateTime date) =>
        formatDay(date.year, date.month, date.day, language);
    String range(TrendPoint point) =>
        l10n.trendWindowRange(day(point.period.start), day(point.period.end));
    final categoryName = categoryId == null
        ? null
        : categoryOwnName(
                snapshot,
                categoryId,
                deletedSuffix: l10n.categoryDeletedSuffix,
              ) ??
              l10n.bookMissingCategory;

    final best = highestTrendPoint(points, income: !showExpense);
    final summary = best == null
        ? (showExpense ? l10n.trendSummaryNoExpense : l10n.trendSummaryNoIncome)
        : (showExpense
              ? l10n.trendSummaryHighestExpense
              : l10n.trendSummaryHighestIncome)(
            day(best.period.start),
            day(best.period.end),
            money(showExpense ? best.expense : best.income),
          );

    final legend = [
      if (showIncome)
        (
          key: 'income',
          label: l10n.trendLegendIncome,
          value: money(selected.income),
          spoken: spoken(selected.income),
          color: colors.income,
          line: false,
        ),
      if (showExpense)
        (
          key: 'expense',
          label: l10n.trendLegendExpense,
          value: money(selected.expense),
          spoken: spoken(selected.expense),
          color: colors.expense,
          line: false,
        ),
      if (showRemaining)
        (
          key: 'remaining',
          label: l10n.trendLegendRemaining,
          value: money(selected.remaining),
          spoken: spoken(selected.remaining),
          color: colors.primary,
          line: true,
        ),
    ];

    return Column(
      key: const ValueKey('trend-tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceXs),
            child: Row(
              children: [
                IconButton(
                  key: const ValueKey('trend-period-previous'),
                  tooltip: l10n.budgetPeriodPrevious,
                  color: colors.onSurfaceVariant,
                  icon: const Icon(Symbols.chevron_left_rounded),
                  onPressed: () =>
                      ref.read(trendPeriodChoiceProvider.notifier).step(-1),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Semantics(
                        container: true,
                        header: true,
                        child: Text(
                          budgetPeriodText(l10n, selected.label),
                          key: const ValueKey('trend-period'),
                          textAlign: TextAlign.center,
                          style: AppTypography.headlineSm.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        l10n.trendWindowRange(
                          fullDay(points.first.period.start),
                          fullDay(selected.period.end),
                        ),
                        key: const ValueKey('trend-period-range'),
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMd.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const ValueKey('trend-period-next'),
                  tooltip: l10n.budgetPeriodNext,
                  color: colors.onSurfaceVariant,
                  icon: const Icon(Symbols.chevron_right_rounded),
                  onPressed: () =>
                      ref.read(trendPeriodChoiceProvider.notifier).step(1),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        widget.adjustments,
        if (view.excludeAdjustments) ...[
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            l10n.reportsAdjustmentsExcluded,
            key: const ValueKey('trend-adjustments-note'),
            style: AppTypography.bodySm.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
        if (categoryName != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _CategoryChip(
              name: categoryName,
              onRemove: ref.read(reportsTrendCategoryProvider.notifier).clear,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.spaceMd),
        DecoratedBox(
          key: const ValueKey('trend-chart'),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
            boxShadow: context.appElevation.level1,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    categoryName == null
                        ? l10n.trendTitle
                        : l10n.trendTitleCategory(categoryName),
                    key: const ValueKey('trend-title'),
                    style: AppTypography.labelLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceXs),
                Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(
                    summary,
                    key: const ValueKey('trend-summary'),
                    style: AppTypography.bodyMd.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceSmMd),
                if (_table)
                  _TrendTable(
                    key: const ValueKey('trend-table'),
                    points: points,
                    showIncome: showIncome,
                    showExpense: showExpense,
                    showRemaining: showRemaining,
                    money: money,
                    spoken: spoken,
                    period: range,
                    stacked: reportsTextStacked(context),
                  )
                else ...[
                  ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          key: const ValueKey('trend-bars'),
                          height: trendChartHeight,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _TrendPainter(
                              points: points,
                              showIncome: showIncome,
                              showExpense: showExpense,
                              showRemaining: showRemaining,
                              incomeColor: colors.income,
                              expenseColor: colors.expense,
                              lineColor: colors.primary,
                              baselineColor: colors.outlineVariant,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spaceXs),
                        Row(
                          children: [
                            for (final point in points)
                              Expanded(
                                child: Text(
                                  point.label.substring(5),
                                  key: ValueKey('trend-month-${point.label}'),
                                  textAlign: TextAlign.center,
                                  style: AppTypography.bodySm.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceSm),
                  Text(
                    budgetPeriodText(l10n, selected.label),
                    style: AppTypography.labelMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  for (final entry in legend)
                    Semantics(
                      container: true,
                      label: l10n.reportsRowSpoken(entry.label, entry.spoken),
                      excludeSemantics: true,
                      child: Padding(
                        key: ValueKey('trend-legend-${entry.key}'),
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.spaceXs,
                        ),
                        child: _LegendRow(
                          label: entry.label,
                          value: entry.value,
                          color: entry.color,
                          line: entry.line,
                          stacked: reportsTextStacked(context),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: AppSpacing.spaceXs),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const ValueKey('trend-toggle'),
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
          ),
        ),
      ],
    );
  }
}

/// The chip of the category the trend is filtered to: its name and a cross
/// (at least 48 square) that calls [onRemove].
class _CategoryChip extends StatelessWidget {
  const new({required this.name, required this.onRemove});

  final String name;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return DecoratedBox(
      key: const ValueKey('trend-category-chip'),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.spaceMd,
              ),
              child: Text(
                name,
                style: AppTypography.labelLg.copyWith(color: colors.onSurface),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('trend-category-clear'),
            tooltip: l10n.trendRemoveFilter(name),
            color: colors.onSurfaceVariant,
            icon: const Icon(Symbols.close_rounded),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

/// An entry of the legend: its sample, its name and the value of the period
/// chosen; [stacked] (large text): the value under the name.
class _LegendRow extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.color,
    required this.line,
    required this.stacked,
  });

  final String label;
  final String value;
  final Color color;
  final bool line;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sample = CustomPaint(
      size: const Size(24, 8),
      painter: _SamplePainter(color: color, line: line),
    );
    final name = Text(
      label,
      style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
    );
    final amount = Text(
      value,
      textAlign: stacked ? TextAlign.start : TextAlign.end,
      style: AppTypography.bodyMd.copyWith(
        color: colors.onSurface,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    if (stacked) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sample,
          const SizedBox(width: AppSpacing.spaceSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [name, amount],
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        sample,
        const SizedBox(width: AppSpacing.spaceSm),
        Expanded(child: name),
        const SizedBox(width: AppSpacing.spaceSm),
        amount,
      ],
    );
  }
}

/// A sample of a legend entry: a small bar, or a short line with a point.
class _SamplePainter extends CustomPainter {
  const new({required this.color, required this.line});

  final Color color;
  final bool line;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (line) {
      canvas
        ..drawLine(
          Offset(0, size.height / 2),
          Offset(size.width, size.height / 2),
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = _lineWidth,
        )
        ..drawCircle(
          Offset(size.width / 2, size.height / 2),
          _pointSize / 2,
          Paint()..color = color,
        );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width / 2 - 6, 0, 12, size.height),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SamplePainter old) =>
      old.color != color || old.line != line;
}

/// The grouped bars (Thu, Chi) of every period with the Còn lại line over
/// them, with no y labels and a faint baseline at 0.
class _TrendPainter extends CustomPainter {
  const new({
    required this.points,
    required this.showIncome,
    required this.showExpense,
    required this.showRemaining,
    required this.incomeColor,
    required this.expenseColor,
    required this.lineColor,
    required this.baselineColor,
  });

  final List<TrendPoint> points;
  final bool showIncome;
  final bool showExpense;
  final bool showRemaining;
  final Color incomeColor;
  final Color expenseColor;
  final Color lineColor;
  final Color baselineColor;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = _pointSize;
    final values = <int>[
      0,
      for (final point in points) ...[
        if (showIncome) point.income,
        if (showExpense) point.expense,
        if (showRemaining) point.remaining,
      ],
    ];
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final span = (high - low) == 0 ? 1 : (high - low);
    const top = inset;
    final bottom = size.height - inset;
    double yOf(int value) => bottom - (value - low) / span * (bottom - top);
    final zero = yOf(0);
    final slot = size.width / points.length;
    double centerOf(int index) => slot * (index + 0.5);

    canvas.drawLine(
      Offset(0, zero),
      Offset(size.width, zero),
      Paint()
        ..color = baselineColor
        ..strokeWidth = 1,
    );

    final bars = [
      if (showIncome) (incomeColor, (TrendPoint point) => point.income),
      if (showExpense) (expenseColor, (TrendPoint point) => point.expense),
    ];
    final groupWidth = slot * 0.7;
    final barWidth = groupWidth / (bars.isEmpty ? 1 : bars.length);
    for (final (index, point) in points.indexed) {
      final left = centerOf(index) - groupWidth / 2;
      for (final (barIndex, (color, valueOf)) in bars.indexed) {
        final y = yOf(valueOf(point));
        final from = math.min(y, zero);
        final to = math.max(math.max(y, zero), from + 1);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(
              left + barIndex * barWidth + 1,
              from,
              left + (barIndex + 1) * barWidth - 1,
              to,
            ),
            topLeft: const Radius.circular(2),
            topRight: const Radius.circular(2),
          ),
          Paint()..color = color,
        );
      }
    }

    if (showRemaining) {
      final path = Path();
      for (final (index, point) in points.indexed) {
        final offset = Offset(centerOf(index), yOf(point.remaining));
        if (index == 0) {
          path.moveTo(offset.dx, offset.dy);
        } else {
          path.lineTo(offset.dx, offset.dy);
        }
      }
      if (points.length > 1) {
        canvas.drawPath(
          path,
          Paint()
            ..color = lineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = _lineWidth
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
      final dot = Paint()..color = lineColor;
      for (final (index, point) in points.indexed) {
        canvas.drawCircle(
          Offset(centerOf(index), yOf(point.remaining)),
          _pointSize / 2,
          dot,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.showIncome != showIncome ||
      old.showExpense != showExpense ||
      old.showRemaining != showRemaining ||
      old.incomeColor != incomeColor ||
      old.expenseColor != expenseColor ||
      old.lineColor != lineColor ||
      old.baselineColor != baselineColor ||
      old.points.length != points.length ||
      !_same(old.points, points);

  static bool _same(List<TrendPoint> a, List<TrendPoint> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The figures as a table: Kỳ · Thu · Chi · Còn lại, a row per period,
/// newest first (a category: only the column of its kind). [stacked]: the
/// amounts under the period.
class _TrendTable extends StatelessWidget {
  const new({
    super.key,
    required this.points,
    required this.showIncome,
    required this.showExpense,
    required this.showRemaining,
    required this.money,
    required this.spoken,
    required this.period,
    required this.stacked,
  });

  final List<TrendPoint> points;
  final bool showIncome;
  final bool showExpense;
  final bool showRemaining;
  final String Function(int minor) money;
  final String Function(int minor) spoken;
  final String Function(TrendPoint point) period;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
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

    return Column(
      key: const ValueKey('trend-table-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: row([
            cell(l10n.trendTablePeriod, headingStyle, end: false),
            if (showIncome) cell(l10n.trendLegendIncome, headingStyle),
            if (showExpense) cell(l10n.trendLegendExpense, headingStyle),
            if (showRemaining) cell(l10n.trendLegendRemaining, headingStyle),
          ]),
        ),
        Divider(height: AppSpacing.spaceXs, color: colors.outlineVariant),
        for (final point in points.reversed)
          Semantics(
            container: true,
            label: showIncome && showExpense
                ? l10n.trendRowSpoken(
                    period(point),
                    spoken(point.income),
                    spoken(point.expense),
                    spoken(point.remaining),
                  )
                : l10n.reportsRowSpoken(
                    period(point),
                    spoken(showExpense ? point.expense : point.income),
                  ),
            excludeSemantics: true,
            child: row(key: ValueKey('trend-row-${point.label}'), [
              cell(period(point), cellStyle, end: false),
              if (showIncome) cell(money(point.income), numberStyle),
              if (showExpense) cell(money(point.expense), numberStyle),
              if (showRemaining) cell(money(point.remaining), numberStyle),
            ]),
          ),
      ],
    );
  }
}
