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
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Height of the stacked bar of the category chart (DESIGN `chart-frame`).
const double categoryBarHeight = 16;

/// Space between two parts of the stacked bar (`segmentGap`).
const double categoryBarGap = 2;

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

/// The parts of the stacked bar: where each of [amounts] (all above 0) lies
/// across [width], in order, [categoryBarGap] apart, its width in
/// proportion to its amount.
List<({double left, double right})> categoryBarParts(
  double width,
  List<int> amounts,
) {
  final total = amounts.fold(0, (sum, amount) => sum + amount);
  if (total <= 0) return const [];
  final room = (width - categoryBarGap * (amounts.length - 1)).clamp(
    0.0,
    double.infinity,
  );
  final parts = <({double left, double right})>[];
  var left = 0.0;
  for (final amount in amounts) {
    final right = left + room * amount / total;
    parts.add((left: left, right: right));
    left = right + categoryBarGap;
  }
  return parts;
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

/// The stacked bar: its [parts], in order.
class _BarPainter extends CustomPainter {
  const new({required this.parts, required this.hatchColor});

  final List<({Color color, bool hatched, double left, double right})> parts;
  final Color hatchColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(size.height / 2),
        ),
      );
    for (final part in parts) {
      paintChartSlot(
        canvas,
        Rect.fromLTRB(part.left, 0, part.right, size.height),
        color: part.color,
        hatched: part.hatched,
        hatchColor: hatchColor,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.hatchColor != hatchColor || !_sameParts(old.parts, parts);

  static bool _sameParts(
    List<({Color color, bool hatched, double left, double right})> a,
    List<({Color color, bool hatched, double left, double right})> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// DESIGN `chart-frame` of a breakdown by category, account or creator
/// (UX-DR125, UX-DR155, UX-DR19 to UX-DR22) on `surface-container-lowest`:
/// the title "Chi theo <[tabLabel]>" ("Chi theo Danh mục", "Thu theo Người
/// tạo") with the total of [breakdown] on the right, a line of text that
/// sums it up ("Chi lớn nhất: Ăn uống 7.600.000 ₫, 38%", from its
/// [ChartBreakdown.largest]), then one 100% horizontal stacked bar, a part
/// per row above 0, in its colour ([ChartSlot]), [categoryBarGap] apart:
/// tapping a part calls [onRowTap] with its row's ID. The bar is left out
/// of the screen reader tree: "Xem dạng bảng" puts in its place a table of
/// the rows (<[tabLabel]> · Số tiền · Tỷ lệ), each row one item for screen
/// readers, and "Xem dạng biểu đồ" brings the bar back.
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

  /// Called with the ID of the row of the part tapped.
  final ValueChanged<String>? onRowTap;

  @override
  State<CategoryChart> createState() => _CategoryChartState();
}

class _CategoryChartState extends State<CategoryChart> {
  bool _table = false;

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
        amount: Text(
          formatSignedMoney(total, tone, language),
          textAlign: TextAlign.end,
          style: AppTypography.labelLg.copyWith(
            color: moneyColor(colors, total, tone, neutral: colors.onSurface),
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
              _bar(colors),
            const SizedBox(height: AppSpacing.spaceSm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('reports-chart-toggle'),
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
    );
  }

  /// The stacked bar, out of the screen reader tree; tapping a part shows
  /// its row in the list.
  Widget _bar(AppColors colors) {
    final rows = [
      for (final row in widget.breakdown.rows)
        if (row.amount > 0) row,
    ];
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final places = categoryBarParts(width, [
            for (final row in rows) row.amount,
          ]);
          final parts = [
            for (final (index, row) in rows.indexed)
              (
                color: chartSlotColor(colors, row.slot),
                hatched: row.slot.hatched,
                left: places[index].left,
                right: places[index].right,
              ),
          ];
          final onTap = widget.onRowTap;
          return GestureDetector(
            key: const ValueKey('reports-chart-bar'),
            behavior: HitTestBehavior.opaque,
            onTapUp: onTap == null
                ? null
                : (details) {
                    final x = details.localPosition.dx;
                    for (final (index, part) in parts.indexed) {
                      if (x >= part.left - categoryBarGap / 2 &&
                          x <= part.right + categoryBarGap / 2) {
                        onTap(rows[index].id);
                        return;
                      }
                    }
                  },
            // A taller target than the bar itself.
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size(width, categoryBarHeight),
                  painter: _BarPainter(
                    parts: parts,
                    hatchColor: colors.surfaceContainerLowest,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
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
  final Widget amount;

  @override
  Widget build(BuildContext context) => stacked
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [name, amount],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: name),
            const SizedBox(width: AppSpacing.spaceMd),
            amount,
          ],
        );
}
