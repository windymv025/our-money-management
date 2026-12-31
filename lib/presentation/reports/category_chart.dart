import 'dart:math' as math;

import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_period_rows.dart'
    show periodRowStackedTextScale;
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/reports/donut_chart.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Width and height of the donut of the category chart (DESIGN
/// `chart-frame`), larger with large text.
const double categoryDonutSize = 220;

/// Width and height of the donut when text stacks ([reportsTextStacked]).
const double categoryDonutLargeSize = 280;

/// How thick the ring of the donut is.
const double categoryDonutRing = 32;

/// Rows below this share of the donut are put together in one grey slice,
/// when there are at least two of them.
const int smallSlicePercent = 3;

/// Size of the colour marker of a category (`legendMarkerSize`).
const double categoryMarkerSize = 12;

/// Width of a stripe of the hatch of a colour taken again (`repeatPattern`).
const double chartHatchStripe = 2;

/// Distance from one stripe of the hatch to the next.
const double chartHatchPeriod = 6;

/// The colour of [slot]: `chart-1` to `chart-8`.
Color chartSlotColor(AppColors colors, ChartSlot slot) => switch (slot.index) {
  0 => colors.chart1,
  1 => colors.chart2,
  2 => colors.chart3,
  3 => colors.chart4,
  4 => colors.chart5,
  5 => colors.chart6,
  6 => colors.chart7,
  _ => colors.chart8,
};

/// The tone of the amounts of [kind]: income or expense.
AmountTone categoryAmountTone(CategoryKind kind) =>
    kind == CategoryKind.income ? AmountTone.income : AmountTone.expense;

/// Whether text is scaled past [periodRowStackedTextScale] in [context], so
/// names and amounts stack.
bool reportsTextStacked(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) / 10 > periodRowStackedTextScale;

/// Fills [rect] with [color], then, when [hatched], draws 45° stripes of
/// [hatchColor] over it (DESIGN `repeatPattern`), inside [rect] only.
void paintChartSlot(
  Canvas canvas,
  Rect rect, {
  required Color color,
  required bool hatched,
  required Color hatchColor,
}) {
  canvas.drawRect(rect, Paint()..color = color);
  if (!hatched || rect.isEmpty) return;
  canvas
    ..save()
    ..clipRect(rect);
  final stripe = Paint()
    ..color = hatchColor
    ..strokeWidth = chartHatchStripe;
  final height = rect.height;
  for (
    var x = rect.left - height;
    x < rect.right + height;
    x += chartHatchPeriod
  ) {
    canvas.drawLine(
      Offset(x, rect.bottom),
      Offset(x + height, rect.top),
      stripe,
    );
  }
  canvas.restore();
}

/// The colour marker of a category: a [categoryMarkerSize] square of its
/// [slot], hatched as in the chart. Not read by screen readers.
class ChartSlotMarker extends StatelessWidget {
  /// Creates the marker of [slot].
  const new({super.key, required this.slot});

  /// The colour shown.
  final ChartSlot slot;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.sm)),
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size.square(categoryMarkerSize),
            painter: _MarkerPainter(
              color: chartSlotColor(colors, slot),
              hatched: slot.hatched,
              hatchColor: colors.surfaceContainerLowest,
            ),
          ),
        ),
      ),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  const new({
    required this.color,
    required this.hatched,
    required this.hatchColor,
  });

  final Color color;
  final bool hatched;
  final Color hatchColor;

  @override
  void paint(Canvas canvas, Size size) => paintChartSlot(
    canvas,
    Offset.zero & size,
    color: color,
    hatched: hatched,
    hatchColor: hatchColor,
  );

  @override
  bool shouldRepaint(_MarkerPainter old) =>
      old.color != color ||
      old.hatched != hatched ||
      old.hatchColor != hatchColor;
}

/// DESIGN `chart-frame` of a breakdown by category, account or creator
/// (UX-DR125, UX-DR155, UX-DR19 to UX-DR22) on `surface-container-lowest`:
/// the title "Chi theo <[tabLabel]>" ("Chi theo Danh mục", "Thu theo Người
/// tạo") with the total of [breakdown] on the right, a line of text that
/// sums it up ("Chi lớn nhất: Ăn uống 7.600.000 ₫, 38%", from its
/// [ChartBreakdown.largest]), then a donut: a slice per row above 0, in its
/// colour ([ChartSlot]), the small ones together ([donutGroups]). Its
/// middle says the total; tapping a slice puts that row's name, amount and
/// share there, tapping it again goes back to the total, and tapping the
/// middle then calls [onRowTap] with the row's ID. The donut is left out of
/// the screen reader tree: "Xem dạng bảng" puts in its place a table of the
/// rows (<[tabLabel]> · Số tiền · Tỷ lệ), each row one item for screen
/// readers, and "Xem dạng biểu đồ" brings the donut back.
///
/// Only for a breakdown with a row above 0. Names come from [nameOf].
class CategoryChart extends StatefulWidget {
  /// Creates the chart of [breakdown].
  const new({
    super.key,
    required this.breakdown,
    required this.tabLabel,
    required this.currency,
    required this.language,
    required this.nameOf,
    this.onRowTap,
  });

  /// The rows shown.
  final ChartBreakdown breakdown;

  /// The name of the breakdown ("Danh mục", "Tài khoản tiền", "Người
  /// tạo"), in the title and the first column of the table.
  final String tabLabel;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The language of the numbers.
  final AppLanguage language;

  /// The name of a row of the breakdown, by its ID.
  final String Function(String id) nameOf;

  /// Called with the ID of the chosen row when the middle is tapped; for the
  /// small ones together, the largest of them.
  final ValueChanged<String>? onRowTap;

  @override
  State<CategoryChart> createState() => _CategoryChartState();
}

class _CategoryChartState extends State<CategoryChart> {
  bool _table = false;

  /// The ID of the first row of the chosen slice.
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final breakdown = widget.breakdown;
    final language = widget.language;
    final tone = categoryAmountTone(breakdown.kind);
    final kind = breakdown.kind.name;
    final stacked = reportsTextStacked(context);
    final total = Money(breakdown.total, widget.currency);
    final title = Semantics(
      container: true,
      label: l10n.reportsRowSpoken(
        l10n.reportsChartTitle(kind, widget.tabLabel),
        amountSpokenLabel(l10n, language, total, tone),
      ),
      excludeSemantics: true,
      child: _NameAndAmount(
        stacked: stacked,
        name: Text(
          l10n.reportsChartTitle(kind, widget.tabLabel),
          style: AppTypography.labelLg.copyWith(color: colors.onSurface),
        ),
        // The donut says the total in its middle.
        amount: !_table
            ? null
            : Text(
                formatSignedMoney(total, tone, language),
                textAlign: TextAlign.end,
                style: AppTypography.labelLg.copyWith(
                  color: moneyColor(
                    colors,
                    total,
                    tone,
                    neutral: colors.onSurface,
                  ),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
      ),
    );
    final largest = breakdown.largest;
    final summary = largest == null
        ? null
        : Semantics(
            container: true,
            label: l10n.reportsChartLargest(
              kind,
              widget.nameOf(largest.id),
              spokenMoney(
                l10n,
                language,
                Money(largest.amount, widget.currency),
              ),
              largest.percent ?? 0,
            ),
            excludeSemantics: true,
            child: Text(
              l10n.reportsChartLargest(
                kind,
                widget.nameOf(largest.id),
                formatMoney(Money(largest.amount, widget.currency), language),
                largest.percent ?? 0,
              ),
              key: const ValueKey('reports-chart-summary'),
              style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
            ),
          );
    return DecoratedBox(
      key: const ValueKey('reports-chart'),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: context.appElevation.level1,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title,
            if (summary != null) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              summary,
            ],
            const SizedBox(height: AppSpacing.spaceSmMd),
            if (_table)
              _ChartTable(
                breakdown: breakdown,
                tabLabel: widget.tabLabel,
                currency: widget.currency,
                language: language,
                nameOf: widget.nameOf,
                stacked: stacked,
              )
            else
              _donut(l10n, colors, stacked),
            const SizedBox(height: AppSpacing.spaceSm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('reports-chart-toggle'),
                onPressed: () => setState(() => _table = !_table),
                icon: Icon(
                  _table
                      ? Symbols.donut_large_rounded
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
    );
  }

  /// The donut with its middle, out of the screen reader tree.
  Widget _donut(AppLocalizations l10n, AppColors colors, bool stacked) {
    final breakdown = widget.breakdown;
    final groups = donutGroups(breakdown.rows);
    final found = groups.indexWhere((rows) => rows.first.id == _selected);
    final selected = found < 0 ? null : found;
    final amounts = [
      for (final rows in groups) rows.fold(0, (sum, row) => sum + row.amount),
    ];
    final tone = categoryAmountTone(breakdown.kind);
    final String name;
    final int amount;
    final int? percent;
    if (selected == null) {
      name = breakdown.kind == CategoryKind.income
          ? l10n.categoryKindIncome
          : l10n.categoryKindExpense;
      amount = breakdown.total;
      percent = null;
    } else {
      final rows = groups[selected];
      name = rows.length == 1
          ? widget.nameOf(rows.single.id)
          : l10n.reportsSmallSlices(rows.length);
      amount = amounts[selected];
      percent = rows.fold(0, (sum, row) => sum! + (row.percent ?? 0));
    }
    final onRowTap = widget.onRowTap;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = math.min(
            constraints.maxWidth,
            stacked ? categoryDonutLargeSize : categoryDonutSize,
          );
          final size = Size.square(side);
          // The widest box with room for its corners in the hole.
          final hole = side - 2 * (categoryDonutRing + donutSelectedGrow);
          return Center(
            child: GestureDetector(
              key: const ValueKey('reports-chart-donut'),
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final index = donutSliceAt(
                  details.localPosition,
                  size,
                  categoryDonutRing,
                  amounts,
                );
                if (index != null) {
                  final id = groups[index].first.id;
                  setState(() => _selected = _selected == id ? null : id);
                  return;
                }
                final fromCentre =
                    details.localPosition - size.center(Offset.zero);
                if (selected != null && fromCentre.distance < hole / 2) {
                  onRowTap?.call(groups[selected].first.id);
                }
              },
              child: SizedBox.fromSize(
                size: size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: DonutPainter(
                            slices: [
                              for (final (index, rows) in groups.indexed)
                                (
                                  amount: amounts[index],
                                  color: rows.length == 1
                                      ? chartSlotColor(colors, rows.single.slot)
                                      : colors.outline,
                                  hatched:
                                      rows.length == 1 &&
                                      rows.single.slot.hatched,
                                ),
                            ],
                            ring: categoryDonutRing,
                            hatchColor: colors.surfaceContainerLowest,
                            selected: selected,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      key: const ValueKey('reports-chart-middle'),
                      width: hole * 0.86,
                      height: hole * 0.7,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: hole * 1.1),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                name,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodyMd.copyWith(
                                  color: colors.onSurface,
                                ),
                              ),
                              Text(
                                formatSignedMoney(
                                  Money(amount, widget.currency),
                                  tone,
                                  widget.language,
                                ),
                                softWrap: false,
                                style: AppTypography.labelLg.copyWith(
                                  color: moneyColor(
                                    colors,
                                    Money(amount, widget.currency),
                                    tone,
                                    neutral: colors.onSurface,
                                  ),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (percent != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      l10n.reportsPercent(percent),
                                      style: AppTypography.bodyMd.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                    if (onRowTap != null)
                                      Icon(
                                        Symbols.expand_more_rounded,
                                        size: 20,
                                        color: colors.onSurfaceVariant,
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The slices of the donut of [rows] (largest first): each row above 0 on
/// its own, but the rows under [smallSlicePercent] of them together, last,
/// when there are at least two.
List<List<ChartShare>> donutGroups(List<ChartShare> rows) {
  final shown = [
    for (final row in rows)
      if (row.amount > 0) row,
  ];
  final total = shown.fold(0, (sum, row) => sum + row.amount);
  bool isSmall(ChartShare row) => row.amount * 100 < total * smallSlicePercent;
  final small = shown.where(isSmall).toList();
  if (small.length < 2) {
    return [
      for (final row in shown) [row],
    ];
  }
  return [
    for (final row in shown)
      if (!isSmall(row)) [row],
    small,
  ];
}

/// The figures of the chart as a table: <[tabLabel]> · Số tiền · Tỷ lệ, a
/// row per row of the breakdown, each one item for screen readers ("Ăn
/// uống, Chi 7.600.000 đồng, 38%"). [stacked]: the amount and the share
/// under the name.
class _ChartTable extends StatelessWidget {
  const new({
    required this.breakdown,
    required this.tabLabel,
    required this.currency,
    required this.language,
    required this.nameOf,
    required this.stacked,
  });

  final ChartBreakdown breakdown;
  final String tabLabel;
  final String currency;
  final AppLanguage language;
  final String Function(String id) nameOf;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final tone = categoryAmountTone(breakdown.kind);
    final headingStyle = AppTypography.labelMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    final cellStyle = AppTypography.bodyMd.copyWith(color: colors.onSurface);
    Widget line({
      required Widget name,
      required Widget amount,
      required Widget share,
      Key? key,
    }) => Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                name,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: amount),
                    const SizedBox(width: AppSpacing.spaceSm),
                    share,
                  ],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: name),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(flex: 3, child: amount),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(flex: 2, child: share),
              ],
            ),
    );
    return Column(
      key: const ValueKey('reports-chart-table'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: line(
            name: Text(tabLabel, style: headingStyle),
            amount: Text(
              l10n.reportsTableAmount,
              textAlign: stacked ? TextAlign.start : TextAlign.end,
              style: headingStyle,
            ),
            share: Text(
              l10n.reportsTableShare,
              textAlign: TextAlign.end,
              style: headingStyle,
            ),
          ),
        ),
        Divider(height: AppSpacing.spaceXs, color: colors.outlineVariant),
        for (final row in breakdown.rows)
          Semantics(
            container: true,
            label: _spoken(l10n, row, tone),
            excludeSemantics: true,
            child: line(
              key: ValueKey('reports-chart-row-${row.id}'),
              name: Text(nameOf(row.id), style: cellStyle),
              amount: Text(
                formatSignedMoney(Money(row.amount, currency), tone, language),
                textAlign: stacked ? TextAlign.start : TextAlign.end,
                style: cellStyle.copyWith(
                  color: moneyColor(
                    colors,
                    Money(row.amount, currency),
                    tone,
                    neutral: colors.onSurface,
                  ),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              share: Text(
                switch (row.percent) {
                  final percent? => l10n.reportsPercent(percent),
                  null => '',
                },
                textAlign: TextAlign.end,
                style: cellStyle.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _spoken(AppLocalizations l10n, ChartShare row, AmountTone tone) {
    final base = l10n.reportsRowSpoken(
      nameOf(row.id),
      amountSpokenLabel(l10n, language, Money(row.amount, currency), tone),
    );
    final percent = row.percent;
    return percent == null
        ? base
        : l10n.reportsSpokenMore(base, l10n.reportsPercent(percent));
  }
}

/// [name] and [amount] side by side, or [stacked] one under the other.
class _NameAndAmount extends StatelessWidget {
  const new({required this.stacked, required this.name, required this.amount});

  final bool stacked;
  final Widget name;
  final Widget? amount;

  @override
  Widget build(BuildContext context) => stacked
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [name, ?amount],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: name),
            const SizedBox(width: AppSpacing.spaceMd),
            ?amount,
          ],
        );
}
