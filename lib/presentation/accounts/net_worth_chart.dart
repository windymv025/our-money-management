import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/reports/net_worth.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/accounts_providers.dart';
import 'package:our_money/presentation/common/hero_card.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/reports/category_chart.dart'
    show reportsTextStacked;
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Height of the painted lines of the net worth chart.
const double netWorthChartHeight = 120;

/// Width of the net worth line, and of the other two.
const double netWorthLineWidth = 2;

/// Diameter of the point drawn for each period.
const double netWorthPointSize = 6;

/// Fewest periods of data the chart needs; with fewer, only the summary row
/// shows (DESIGN `net-worth-chart` `minPeriodsForChart`).
const int netWorthMinPeriodsForChart = 3;

/// Minimum height of the summary row (DESIGN `net-worth-chart`
/// `summaryRowMinHeight`).
const double netWorthSummaryRowMinHeight = 56;

/// The `net-worth-chart` of S24 (UX-DR, Story 7.6, Story 4.18, Story 19.5):
/// a `HeroCard.netWorth` with the figure "Tài sản ròng X"; while [open], under
/// it, in a white `chart-frame` card, a text
/// summary (today's net worth and its change from the end of the previous
/// period), one line per figure over [points] (net worth solid in `primary`,
/// assets solid and debt dashed in `chart-line`, a 6px point per period, no y
/// labels), a legend with today's three values, the scope note and "Xem
/// dạng bảng". The lines are left out of the screen reader tree; the table
/// holds the same figures, a row per period, each one item for screen
/// readers.
///
/// It starts collapsed to the hero; a tap, Enter or Space on it calls
/// [onToggle] and the owner of the state passes the new [open]. With fewer
/// than [netWorthMinPeriodsForChart] points there is only the hero, not
/// tappable, and screen readers hear that three periods are needed.
///
/// [points] are oldest first, at least one.
class NetWorthChart extends StatefulWidget {
  /// Creates the chart of [points], in the main currency [currency].
  const new({
    super.key,
    required this.points,
    required this.currency,
    required this.language,
    required this.open,
    required this.onToggle,
  });

  /// Whether the chart is open under the summary row.
  final bool open;

  /// Called when the summary row is activated.
  final VoidCallback onToggle;

  /// One point per period, oldest first.
  final List<NetWorthPoint> points;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The language of the numbers.
  final AppLanguage language;

  @override
  State<NetWorthChart> createState() => _NetWorthChartState();
}

class _NetWorthChartState extends State<NetWorthChart> {
  bool _table = false;

  String _money(int minor) =>
      formatMoney(Money(minor, widget.currency), widget.language);

  String _spoken(AppLocalizations l10n, int minor) =>
      spokenMoney(l10n, widget.language, Money(minor, widget.currency));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final points = widget.points;
    final today = points.last;
    final change = points.length > 1
        ? today.net - points[points.length - 2].net
        : null;
    final trend = switch (change) {
      null => 'none',
      > 0 => 'up',
      < 0 => 'down',
      _ => 'same',
    };
    final summary = l10n.netWorthSummary(
      trend,
      _money(today.net),
      _money((change ?? 0).abs()),
    );
    final spokenSummary = l10n.netWorthSummary(
      trend,
      _spoken(l10n, today.net),
      _spoken(l10n, (change ?? 0).abs()),
    );
    final spokenRow = l10n.netWorthRowSummary(
      trend,
      _spoken(l10n, today.net),
      _spoken(l10n, (change ?? 0).abs()),
    );
    final needsPeriods = l10n.netWorthNeedsPeriods(netWorthMinPeriodsForChart);
    final canOpen = points.length >= netWorthMinPeriodsForChart;
    final showChart = canOpen && widget.open;
    final state = !canOpen
        ? needsPeriods
        : showChart
        ? l10n.netWorthChartOpened
        : l10n.netWorthChartCollapsed;
    final hero = HeroCard.netWorth(
      key: const ValueKey('net-worth-row'),
      eyebrow: l10n.netWorthTitle,
      figure: HeroFigure(
        heroFigureText(Money(today.net, widget.currency), widget.language),
        key: const ValueKey('net-worth-row-summary'),
      ),
      // A tap, Enter or Space opens the chart; with fewer than three periods
      // the card is not a button and says why.
      onTap: canOpen ? widget.onToggle : null,
      semanticLabel: '$spokenRow, $state',
    );
    final frame = DecoratedBox(
      key: const ValueKey('net-worth-frame'),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: context.appElevation.level1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showChart)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    container: true,
                    label: spokenSummary,
                    excludeSemantics: true,
                    child: Text(
                      summary,
                      key: const ValueKey('net-worth-summary'),
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceSmMd),
                  if (_table)
                    _Table(
                      points: points,
                      money: _money,
                      spoken: (minor) => _spoken(l10n, minor),
                      stacked: reportsTextStacked(context),
                    )
                  else ...[
                    ExcludeSemantics(
                      child: SizedBox(
                        key: const ValueKey('net-worth-lines'),
                        height: netWorthChartHeight,
                        width: double.infinity,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _LinesPainter(
                              points: points,
                              netColor: colors.primary,
                              lineColor: colors.chartLine,
                              baselineColor: colors.outlineVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    _Legend(
                      entries: [
                        (
                          key: 'net',
                          label: l10n.netWorthLegendNet,
                          value: _money(today.net),
                          spoken: _spoken(l10n, today.net),
                          color: colors.primary,
                          dashed: false,
                        ),
                        (
                          key: 'assets',
                          label: l10n.netWorthLegendAssets,
                          value: _money(today.assets),
                          spoken: _spoken(l10n, today.assets),
                          color: colors.chartLine,
                          dashed: false,
                        ),
                        (
                          key: 'debt',
                          label: l10n.netWorthLegendDebt,
                          value: _money(today.debt),
                          spoken: _spoken(l10n, today.debt),
                          color: colors.chartLine,
                          dashed: true,
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.spaceSm),
                  Text(
                    l10n.netWorthScopeNote,
                    key: const ValueKey('net-worth-scope'),
                    style: AppTypography.bodySm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceXs),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      key: const ValueKey('net-worth-toggle'),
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
        ],
      ),
    );
    return Column(
      key: const ValueKey('net-worth-chart'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hero,
        if (showChart) ...[const SizedBox(height: AppSpacing.spaceSm), frame],
      ],
    );
  }
}

typedef _LegendEntry = ({
  String key,
  String label,
  String value,
  String spoken,
  Color color,
  bool dashed,
});

/// The legend: a line sample, the name and today's value of each line.
class _Legend extends StatelessWidget {
  const new({required this.entries});

  final List<_LegendEntry> entries;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in entries)
          Semantics(
            container: true,
            label: AppLocalizations.of(context)
                .reportsRowSpoken(entry.label, entry.spoken),
            excludeSemantics: true,
            child: Padding(
              key: ValueKey('net-worth-legend-${entry.key}'),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
              child: Row(
                children: [
                  CustomPaint(
                    size: const Size(24, 8),
                    painter: _SamplePainter(
                      color: entry.color,
                      dashed: entry.dashed,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  Expanded(
                    child: Text(
                      entry.label,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  Flexible(
                    child: Text(
                      entry.value,
                      textAlign: TextAlign.end,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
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

/// A short line in the style of one of the chart lines.
class _SamplePainter extends CustomPainter {
  const new({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height / 2)
      ..lineTo(size.width, size.height / 2);
    _strokePath(canvas, path, color, dashed: dashed);
  }

  @override
  bool shouldRepaint(_SamplePainter old) =>
      old.color != color || old.dashed != dashed;
}

/// Strokes [path] [netWorthLineWidth] wide, in dashes when [dashed].
void _strokePath(
  Canvas canvas,
  Path path,
  Color color, {
  required bool dashed,
}) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = netWorthLineWidth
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

/// The three lines over the periods, with no y labels: a faint baseline at 0
/// when the range holds it.
class _LinesPainter extends CustomPainter {
  const new({
    required this.points,
    required this.netColor,
    required this.lineColor,
    required this.baselineColor,
  });

  final List<NetWorthPoint> points;
  final Color netColor;
  final Color lineColor;
  final Color baselineColor;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = netWorthPointSize;
    final values = [
      for (final point in points) ...[point.net, point.assets, point.debt],
    ];
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final span = (high - low) == 0 ? 1 : (high - low);
    const top = inset;
    final bottom = size.height - inset;
    double yOf(int value) => bottom - (value - low) / span * (bottom - top);
    double xOf(int index) => points.length == 1
        ? size.width / 2
        : inset + index * (size.width - 2 * inset) / (points.length - 1);

    if (low < 0 && high > 0) {
      canvas.drawLine(
        Offset(0, yOf(0)),
        Offset(size.width, yOf(0)),
        Paint()
          ..color = baselineColor
          ..strokeWidth = 1,
      );
    }

    void line(
      int Function(NetWorthPoint) of,
      Color color, {
      bool dashed = false,
    }) {
      final path = Path();
      for (final (index, point) in points.indexed) {
        final offset = Offset(xOf(index), yOf(of(point)));
        if (index == 0) {
          path.moveTo(offset.dx, offset.dy);
        } else {
          path.lineTo(offset.dx, offset.dy);
        }
      }
      if (points.length > 1) _strokePath(canvas, path, color, dashed: dashed);
      final dot = Paint()..color = color;
      for (final (index, point) in points.indexed) {
        canvas.drawCircle(
          Offset(xOf(index), yOf(of(point))),
          netWorthPointSize / 2,
          dot,
        );
      }
    }

    line((point) => point.debt, lineColor, dashed: true);
    line((point) => point.assets, lineColor);
    line((point) => point.net, netColor);
  }

  @override
  bool shouldRepaint(_LinesPainter old) =>
      old.netColor != netColor ||
      old.lineColor != lineColor ||
      old.baselineColor != baselineColor ||
      old.points.length != points.length ||
      !_same(old.points, points);

  static bool _same(List<NetWorthPoint> a, List<NetWorthPoint> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The figures as a table: Kỳ · Tài sản ròng · Tài sản · Nợ, a row per
/// period, newest first. [stacked]: the three amounts under the period.
class _Table extends StatelessWidget {
  const new({
    required this.points,
    required this.money,
    required this.spoken,
    required this.stacked,
  });

  final List<NetWorthPoint> points;
  final String Function(int minor) money;
  final String Function(int minor) spoken;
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

    Widget row(
      Widget period,
      Widget net,
      Widget assets,
      Widget debt, {
      Key? key,
    }) => Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [period, net, assets, debt],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: period),
                const SizedBox(width: AppSpacing.spaceXs),
                Expanded(flex: 3, child: net),
                const SizedBox(width: AppSpacing.spaceXs),
                Expanded(flex: 3, child: assets),
                const SizedBox(width: AppSpacing.spaceXs),
                Expanded(flex: 3, child: debt),
              ],
            ),
    );

    String day(DateTime date) =>
        l10n.bookCalendarDate('${date.day}', '${date.month}');
    String periodLabel(NetWorthPoint point) => l10n.netWorthPeriodRange(
      day(point.period.start),
      day(point.period.end),
    );

    return Column(
      key: const ValueKey('net-worth-table'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: row(
            cell(l10n.netWorthTablePeriod, headingStyle, end: false),
            cell(l10n.netWorthLegendNet, headingStyle),
            cell(l10n.netWorthLegendAssets, headingStyle),
            cell(l10n.netWorthLegendDebt, headingStyle),
          ),
        ),
        Divider(height: AppSpacing.spaceXs, color: colors.outlineVariant),
        for (final (index, point) in points.indexed.toList().reversed)
          Semantics(
            container: true,
            label: l10n.netWorthRowSpoken(
              periodLabel(point),
              spoken(point.net),
              spoken(point.assets),
              spoken(point.debt),
            ),
            excludeSemantics: true,
            child: row(
              key: ValueKey('net-worth-row-$index'),
              cell(periodLabel(point), cellStyle, end: false),
              cell(money(point.net), numberStyle),
              cell(money(point.assets), numberStyle),
              cell(money(point.debt), numberStyle),
            ),
          ),
      ],
    );
  }
}

/// The [NetWorthChart] of S24 over the trend of the open household
/// ([netWorthSeriesProvider]): the only part of the screen that rebuilds when
/// the trend changes. Nothing while there is no trend.
class NetWorthTrendChart extends ConsumerWidget {
  /// Creates the chart in the main currency [currency].
  const new({super.key, required this.currency, required this.language});

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The language of the numbers.
  final AppLanguage language;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final series = ref.watch(netWorthSeriesProvider);
    if (series == null || series.points.isEmpty) {
      return const SizedBox.shrink();
    }
    return NetWorthChart(
      points: series.points,
      currency: currency,
      language: language,
      open: ref.watch(netWorthChartOpenProvider),
      onToggle: ref.read(netWorthChartOpenProvider.notifier).toggle,
    );
  }
}
