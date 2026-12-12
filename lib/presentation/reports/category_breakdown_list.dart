import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/reports/category_chart.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Minimum height of a top-level row of the breakdown.
const double categoryRowMinHeight = 64;

/// How far a subcategory line is indented: past the marker and the round
/// icon of its parent.
const double subcategoryIndent =
    categoryMarkerSize +
    AppSpacing.spaceSmMd +
    categoryIconSize +
    AppSpacing.spaceSmMd;

/// Size of the chevron of a row with subcategories (Material icon size).
const double _chevronSize = 24;

/// The key of the row of category [id]: `reports-category-<id>`.
ValueKey<String> reportsCategoryKey(String id) =>
    ValueKey('reports-category-$id');

/// The key of the line [line] under the row of [parentId]:
/// `reports-subcategory-<parentId>-<id>`, or
/// `reports-subcategory-<parentId>-own` for "Chỉ …", what the parent has of
/// its own.
ValueKey<String> reportsSubcategoryKey(
  String parentId,
  SubcategoryShare line,
) => ValueKey(
  'reports-subcategory-$parentId-${line.parentOwn ? 'own' : line.categoryId}',
);

/// "Chi tiết theo Danh mục" of the reports (UX-DR125): under its [heading],
/// a row per top-level row of [breakdown], largest first: its colour marker
/// ([ChartSlotMarker]), its name, "N Danh mục con" when it has lines, its
/// amount signed and coloured as an income or an expense, its share ("38%",
/// only above 0) and a chevron when it has lines. Each row is at least
/// [categoryRowMinHeight] tall and one item for screen readers ("Ăn uống, 2
/// Danh mục con, Chi 7.600.000 đồng, 38%, đã gập"). A row with lines is a
/// button that shows or hides them, indented under it, each one item ("Đi
/// chợ: Chi 392.000 đồng"); a row without lines is not a button.
///
/// Every row is collapsed at first, and again when [resetKey] changes (a
/// new range, Chi · Thu). [CategoryBreakdownListState.reveal] opens a row
/// and scrolls to it (a part of the chart tapped). Above
/// `periodRowStackedTextScale` the name and the amount stack; text wraps,
/// nothing shrinks or is cut. A breakdown without rows says [emptyText].
class CategoryBreakdownList extends StatefulWidget {
  /// Creates the list of [breakdown].
  const new({
    super.key,
    required this.breakdown,
    required this.currency,
    required this.language,
    required this.nameOf,
    required this.heading,
    required this.emptyText,
    this.iconKeyOf,
    this.resetKey,
    this.onTrend,
  });

  /// The rows shown.
  final CategoryBreakdown breakdown;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The language of the numbers.
  final AppLanguage language;

  /// The name of a category of the breakdown.
  final String Function(String categoryId) nameOf;

  /// The icon key of a category of the breakdown, or `null` (the first
  /// letter shows).
  final String? Function(String categoryId)? iconKeyOf;

  /// The heading above the rows ("Chi tiết theo Danh mục").
  final String heading;

  /// What a breakdown without rows says.
  final String emptyText;

  /// Every row collapses when it changes.
  final Object? resetKey;

  /// Opens the trend of a top-level category (Story 10.3): "Xem xu hướng"
  /// under its row (under its lines while it is open, and always for a row
  /// without lines), none under a row of an account. `null`: no button.
  final void Function(String categoryId)? onTrend;

  @override
  State<CategoryBreakdownList> createState() => CategoryBreakdownListState();
}

/// The state of a [CategoryBreakdownList]: which rows are open.
class CategoryBreakdownListState extends State<CategoryBreakdownList> {
  final Set<String> _open = {};
  final Map<String, GlobalKey> _rowKeys = {};

  @override
  void didUpdateWidget(CategoryBreakdownList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetKey != widget.resetKey) _open.clear();
  }

  /// Opens the row of [categoryId] when it has lines, then scrolls to it.
  void reveal(String categoryId) {
    final row = widget.breakdown.rows
        .where((row) => row.categoryId == categoryId)
        .firstOrNull;
    if (row == null) return;
    if (row.children.isNotEmpty && !_open.contains(categoryId)) {
      setState(() => _open.add(categoryId));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _rowKeys[categoryId]?.currentContext;
      if (!mounted || target == null || !target.mounted) return;
      final reduce = reduceMotionOf(context);
      Scrollable.ensureVisible(
        target,
        alignment: 0.2,
        duration: reduce ? Duration.zero : const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    });
    // Without a row to open there is no setState: make sure a frame comes.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _toggle(String categoryId) {
    setState(() {
      if (!_open.remove(categoryId)) _open.add(categoryId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final breakdown = widget.breakdown;
    final stacked = reportsTextStacked(context);
    final ids = {for (final row in breakdown.rows) row.categoryId};
    _rowKeys.removeWhere((id, _) => !ids.contains(id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            widget.heading,
            style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        if (breakdown.rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
            child: Text(
              widget.emptyText,
              key: const ValueKey('reports-kind-empty'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadius.md),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceSm,
                vertical: AppSpacing.spaceXs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, row) in breakdown.rows.indexed) ...[
                    if (index > 0)
                      Divider(height: 1, color: colors.outlineVariant),
                    KeyedSubtree(
                      key: _rowKeys.putIfAbsent(row.categoryId, GlobalKey.new),
                      child: _CategoryRow(
                        key: reportsCategoryKey(row.categoryId),
                        row: row,
                        kind: breakdown.kind,
                        currency: widget.currency,
                        language: widget.language,
                        name: widget.nameOf(row.categoryId),
                        iconKey: widget.iconKeyOf?.call(row.categoryId),
                        open: _open.contains(row.categoryId),
                        stacked: stacked,
                        onToggle: row.children.isEmpty
                            ? null
                            : () => _toggle(row.categoryId),
                      ),
                    ),
                    if (_open.contains(row.categoryId))
                      for (final line in row.children)
                        _SubcategoryLine(
                          key: reportsSubcategoryKey(row.categoryId, line),
                          name: line.parentOwn
                              ? AppLocalizations.of(context).reportsParentOnly(
                                  widget.nameOf(line.categoryId),
                                )
                              : widget.nameOf(line.categoryId),
                          money: Money(line.amount, widget.currency),
                          tone: categoryAmountTone(breakdown.kind),
                          language: widget.language,
                          stacked: stacked,
                        ),
                    if (widget.onTrend case final onTrend?
                        when !row.isAccount &&
                            (row.children.isEmpty ||
                                _open.contains(row.categoryId)))
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: AppSpacing.spaceSm + subcategoryIndent,
                          ),
                          child: Semantics(
                            container: true,
                            button: true,
                            label: AppLocalizations.of(context)
                                .trendViewCategorySpoken(
                                  widget.nameOf(row.categoryId),
                                ),
                            excludeSemantics: true,
                            onTap: () => onTrend(row.categoryId),
                            child: TextButton.icon(
                              key: ValueKey('reports-trend-${row.categoryId}'),
                              onPressed: () => onTrend(row.categoryId),
                              icon: const Icon(Symbols.trending_up_rounded),
                              label: Text(
                                AppLocalizations.of(context).trendViewCategory,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The largest share of a row the amount (and percent) may take; a larger one
/// shrinks instead of pushing the name out.
const double _figuresMaxRowShare = 0.75;

/// A top-level row of the breakdown; a button that shows or hides its
/// lines when [onToggle] is given.
class _CategoryRow extends StatelessWidget {
  const new({
    super.key,
    required this.row,
    required this.kind,
    required this.currency,
    required this.language,
    required this.name,
    required this.iconKey,
    required this.open,
    required this.stacked,
    required this.onToggle,
  });

  final CategoryShare row;
  final CategoryKind kind;
  final String currency;
  final AppLanguage language;
  final String name;
  final String? iconKey;
  final bool open;
  final bool stacked;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final tone = categoryAmountTone(kind);
    final money = Money(row.amount, currency);
    final count = row.subcategoryCount;
    final percent = row.percent;
    final nameBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: AppTypography.labelLg.copyWith(color: colors.onSurface),
        ),
        if (count > 0)
          Text(
            l10n.reportsSubcategoryCount(count),
            style: AppTypography.bodySm.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
      ],
    );
    final figures = Column(
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Text(
          formatSignedMoney(money, tone, language),
          textAlign: stacked ? TextAlign.start : TextAlign.end,
          style: AppTypography.labelLg.copyWith(
            color: moneyColor(colors, money, tone, neutral: colors.onSurface),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (percent != null)
          Text(
            l10n.reportsPercent(percent),
            style: AppTypography.bodySm.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
      ],
    );
    final chevron = onToggle == null
        ? null
        : Icon(
            open ? Symbols.expand_less_rounded : Symbols.expand_more_rounded,
            color: colors.onSurfaceVariant,
          );
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: categoryRowMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceSm,
          vertical: AppSpacing.spaceSm,
        ),
        child: Row(
          children: [
            ChartSlotMarker(slot: row.slot),
            const SizedBox(width: AppSpacing.spaceSmMd),
            CategoryIcon(
              name,
              kind: transactionKindOfCategory(kind),
              iconKey: iconKey,
            ),
            const SizedBox(width: AppSpacing.spaceSmMd),
            Expanded(
              child: stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [nameBlock, figures],
                    )
                  : LayoutBuilder(
                      // A very large amount shrinks to its share of the row
                      // instead of pushing the name out (Inter is wider than
                      // the former font).
                      builder: (context, constraints) => Row(
                        children: [
                          Expanded(child: nameBlock),
                          const SizedBox(width: AppSpacing.spaceSm),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth:
                                  constraints.maxWidth * _figuresMaxRowShare,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerEnd,
                              child: figures,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            if (chevron != null) ...[
              const SizedBox(width: AppSpacing.spaceXs),
              chevron,
            ],
          ],
        ),
      ),
    );
    // "Ăn uống, 2 Danh mục con, Chi 7.600.000 đồng, 38%, đã gập".
    var spoken = l10n.reportsRowSpoken(
      count > 0
          ? l10n.reportsSpokenMore(name, l10n.reportsSubcategoryCount(count))
          : name,
      amountSpokenLabel(l10n, language, money, tone),
    );
    if (percent != null) {
      spoken = l10n.reportsSpokenMore(spoken, l10n.reportsPercent(percent));
    }
    final toggle = onToggle;
    if (toggle == null) {
      return Semantics(
        container: true,
        label: spoken,
        excludeSemantics: true,
        child: content,
      );
    }
    spoken = l10n.reportsSpokenMore(
      spoken,
      open ? l10n.reportsExpanded : l10n.reportsCollapsed,
    );
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Semantics(
      container: true,
      button: true,
      label: spoken,
      excludeSemantics: true,
      onTap: toggle,
      child: Material(
        type: MaterialType.transparency,
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(borderRadius: radius, onTap: toggle, child: content),
        ),
      ),
    );
  }
}

/// A line under an open row: [name] and [money], indented; one item for
/// screen readers ("Đi chợ: Chi 392.000 đồng").
class _SubcategoryLine extends StatelessWidget {
  const new({
    super.key,
    required this.name,
    required this.money,
    required this.tone,
    required this.language,
    required this.stacked,
  });

  final String name;
  final Money money;
  final AmountTone tone;
  final AppLanguage language;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final nameText = Text(
      name,
      style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
    );
    final amountText = Text(
      formatSignedMoney(money, tone, language),
      textAlign: stacked ? TextAlign.start : TextAlign.end,
      style: AppTypography.bodyMd.copyWith(
        color: moneyColor(colors, money, tone, neutral: colors.onSurface),
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Semantics(
      container: true,
      label: l10n.reportsSubcategorySpoken(
        name,
        amountSpokenLabel(l10n, language, money, tone),
      ),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: AppSpacing.spaceSm + subcategoryIndent,
          end: AppSpacing.spaceSm + AppSpacing.spaceXs + _chevronSize,
          top: AppSpacing.spaceSm,
          bottom: AppSpacing.spaceSm,
        ),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [nameText, amountText],
              )
            : LayoutBuilder(
                builder: (context, constraints) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: nameText),
                    const SizedBox(width: AppSpacing.spaceMd),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * _figuresMaxRowShare,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: amountText,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
