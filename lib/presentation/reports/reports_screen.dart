import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/transactions/balance_adjustment.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show bookSnapshotProvider, fundOwnerNamesProvider, memberNamesProvider;
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/budgets/budget_tab.dart';
import 'package:our_money/presentation/categories/category_form_screen.dart'
    show categoryKindLabel;
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/import_export/export_sheet.dart';
import 'package:our_money/presentation/reports/category_breakdown_list.dart';
import 'package:our_money/presentation/reports/category_chart.dart';
import 'package:our_money/presentation/reports/fund_flow_list.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:our_money/presentation/reports/share_list.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The content of the reports tab, for `DestinationPage(body:)`.
Widget reportsBody(BuildContext context, EdgeInsets padding) =>
    ReportsBody(padding: padding);

/// The "Xuất" button of the reports (`reports-export`): opens the export
/// sheet (S19, Story 5.1) with the reports' range as "Kỳ đang xem".
/// Nothing while no household is shown. Every role has it, viewers too.
class ReportsExportButton extends ConsumerWidget {
  /// Creates the button.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(reportsViewProvider.select((view) => view?.range));
    if (range == null) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('reports-export'),
      tooltip: AppLocalizations.of(context).exportTitle,
      icon: const Icon(Symbols.file_download_rounded),
      onPressed: () => unawaited(showExportSheet(context, viewedRange: range)),
    );
  }
}

/// Height of the indicator under the selected top tab (DESIGN
/// `primary-tabs`).
const double primaryTabIndicatorHeight = 3;

/// Minimum height of the row of the switch "Loại Giao dịch điều chỉnh khỏi
/// Thu/Chi".
const double reportsSwitchMinHeight = 64;

/// The name of the breakdown [tab].
String reportsTabLabel(AppLocalizations l10n, ReportsTab tab) => switch (tab) {
  ReportsTab.category => l10n.reportsBreakdownCategory,
  ReportsTab.account => l10n.reportsBreakdownAccount,
  ReportsTab.fund => l10n.reportsBreakdownFund,
  ReportsTab.creator => l10n.reportsBreakdownCreator,
};

/// The reports of the current household (S16, FR-24, UX-DR125, UX-DR155),
/// for the range and the choices of this session ([reportsViewProvider],
/// by default the expense by category of the current period). In one
/// scroll view, from the top:
///
/// - the `primary-tabs` Báo cáo · Xu hướng · Ngân sách, "Báo cáo" selected;
///   the other two dimmed, not tappable (Epic 10);
/// - its own [ReportRangeSelector] (apart from the book's range);
/// - "Tóm tắt" and the [PeriodCard] of the range: Thu, Chi, Còn lại ("Còn
///   lại trong Kỳ" for a period) and its two scope lines, and a third one,
///   "Đã loại Giao dịch điều chỉnh", while balance adjustments are left
///   out;
/// - the switch "Loại Giao dịch điều chỉnh khỏi Thu/Chi" (`reports-
///   adjustments`, off by default, kept for the session): on, the card and
///   every breakdown leave balance adjustments out (Story 4.7);
/// - the `segmented-tabs` Danh mục · Tài khoản tiền · Quỹ · Người tạo and,
///   but on Quỹ, Chi · Thu (one choice for the three tabs);
/// - Danh mục, Tài khoản tiền, Người tạo: "Biểu đồ" and the
///   [CategoryChart] (none without a row above 0), then "Chi tiết theo"
///   the tab and the rows: the [CategoryBreakdownList] (two levels) or the
///   [ShareList]; tapping a part of the chart shows its row there. While
///   the members' names load, Người tạo shows a [BookSkeleton] instead;
/// - Quỹ: no chart, "Chi tiết theo Quỹ" and the [FundFlowList].
///
/// - While the household or the ledger has its first load: the
///   [BookSkeleton].
/// - A range where no income or expense counts and no fund has a row (only
///   transfers between other accounts, say): the card at 0 and "Không có
///   Giao dịch trong khoảng này", without the tabs, the chart or the list;
///   the range can still change and the switch stays.
/// - No household, or one that cannot be read: the reports' own empty
///   state.
///
/// On an expanded window the content is at most [mediumMaxContentWidth]
/// wide, centred. Every role sees the same. Everything comes from the
/// household's single ledger, never a query of its own.
class ReportsBody extends ConsumerStatefulWidget {
  /// Creates the reports, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  ConsumerState<ReportsBody> createState() => _ReportsBodyState();
}

class _ReportsBodyState extends ConsumerState<ReportsBody> {
  final GlobalKey<CategoryBreakdownListState> _list = GlobalKey();
  final GlobalKey<ShareListState> _shares = GlobalKey();

  void _selectPrimary(ReportsPrimaryTab tab) =>
      ref.read(reportsPrimaryProvider.notifier).select(tab);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final padding = widget.padding;
    final household = ref.watch(currentHouseholdProvider);
    final scrollPadding = padding.copyWith(
      top: padding.top + AppSpacing.spaceSmMd,
      bottom: padding.bottom + AppSpacing.spaceXl,
    );
    Widget scroll(List<Widget> children) => SingleChildScrollView(
      key: const ValueKey('reports-body'),
      padding: scrollPadding,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
    if (household.isLoading) return scroll(const [BookSkeleton()]);
    final view = ref.watch(reportsViewProvider);
    final shown = shownHouseholdOf(household);
    if (shown == null || view == null) {
      return EmptyState(
        icon: AppDestination.reports.icon,
        title: AppDestination.reports.emptyTitle(l10n),
        body: AppDestination.reports.emptyBody(l10n),
        padding: padding,
      );
    }
    if (!view.loaded) return scroll(const [BookSkeleton()]);
    final primary = ref.watch(reportsPrimaryProvider);
    if (primary == ReportsPrimaryTab.budget) {
      return scroll([
        _PrimaryTabs(selected: primary, onSelect: _selectPrimary),
        const SizedBox(height: AppSpacing.spaceLg),
        BudgetTab(
          adjustments: _AdjustmentsSwitch(
            value: view.excludeAdjustments,
            onChanged: ref
                .read(reportsSelectionProvider.notifier)
                .setExcludeAdjustments,
          ),
        ),
      ]);
    }
    final language = ref.watch(appLanguageProvider);
    final selection = ref.read(reportsSelectionProvider.notifier);
    final snapshot = ref.watch(bookSnapshotProvider);
    final tab = view.tab;
    final tabLabel = reportsTabLabel(l10n, tab);
    final heading = l10n.reportsDetailHeading(tabLabel);
    final breakdown = view.shownBreakdown;
    final expense = breakdown.kind == CategoryKind.expense;
    final emptyText = expense
        ? l10n.bookSummaryNoExpense
        : l10n.reportsNoIncome;
    String accountName(String id) =>
        snapshot.account(id)?.name ?? l10n.bookMissingAccount;

    /// The chart of [breakdown] under "Biểu đồ", when a row is above 0.
    List<Widget> chart(String Function(String id) nameOf, GlobalKey list) => [
      if (breakdown.largest != null) ...[
        const SizedBox(height: AppSpacing.spaceLg),
        _Heading(l10n.reportsChartHeading),
        const SizedBox(height: AppSpacing.spaceSm),
        CategoryChart(
          breakdown: breakdown,
          tabLabel: tabLabel,
          currency: view.currency,
          language: language,
          nameOf: nameOf,
          onRowTap: (id) {
            switch (list.currentState) {
              case final CategoryBreakdownListState state:
                state.reveal(id);
              case final ShareListState state:
                state.reveal(id);
            }
          },
        ),
      ],
      const SizedBox(height: AppSpacing.spaceLg),
    ];

    ShareList shares(String Function(String id) nameOf, String keyPrefix) =>
        ShareList(
          key: _shares,
          breakdown: breakdown,
          keyPrefix: keyPrefix,
          currency: view.currency,
          language: language,
          nameOf: nameOf,
          heading: heading,
          emptyText: emptyText,
        );

    final List<Widget> details;
    switch (tab) {
      case ReportsTab.category:
        // An editor's balance adjustment of their own private fund has no
        // category document (Story 6.2): its fixed category is "Điều chỉnh
        // số dư".
        final adjustmentIds = {
          for (final kind in CategoryKind.values)
            adjustmentCategoryId(shown.id, kind),
        };
        // A row of a transfer counted as an expense (Story 7.7) is named
        // after the account it goes into.
        String nameOf(String id) =>
            categoryOwnName(
              snapshot,
              id,
              deletedSuffix: l10n.categoryDeletedSuffix,
            ) ??
            (adjustmentIds.contains(id)
                ? l10n.balanceAdjustmentCategoryName
                : snapshot.account(id)?.name ?? l10n.bookMissingCategory);
        details = [
          ...chart(nameOf, _list),
          CategoryBreakdownList(
            key: _list,
            breakdown: expense ? view.expenseBreakdown : view.incomeBreakdown,
            currency: view.currency,
            language: language,
            nameOf: nameOf,
            iconKeyOf: (id) => snapshot.category(id)?.icon,
            heading: heading,
            emptyText: emptyText,
            resetKey: (view.range, view.categoryKind),
          ),
        ];
      case ReportsTab.account:
        details = [
          ...chart(accountName, _shares),
          shares(accountName, 'reports-account'),
        ];
      case ReportsTab.creator:
        final labels = BookLabels(
          l10n: l10n,
          language: language,
          snapshot: snapshot,
          memberNames: ref.watch(memberNamesProvider).value,
          fundOwnerNames: ref.watch(fundOwnerNamesProvider).value,
        );
        details = labels.memberNames == null
            ? const [
                SizedBox(height: AppSpacing.spaceLg),
                BookSkeleton.rows(
                  key: ValueKey('reports-creator-loading'),
                  rowCount: 3,
                ),
              ]
            : [
                ...chart((uid) => labels.memberName(uid)!, _shares),
                shares((uid) => labels.memberName(uid)!, 'reports-creator'),
              ];
      case ReportsTab.fund:
        details = [
          const SizedBox(height: AppSpacing.spaceLg),
          FundFlowList(
            funds: view.funds,
            currency: view.currency,
            language: language,
            nameOf: accountName,
            heading: heading,
          ),
        ];
    }
    return scroll([
      _PrimaryTabs(selected: primary, onSelect: _selectPrimary),
      const SizedBox(height: AppSpacing.spaceMd),
      ReportRangeSelector(
        range: view.range,
        kind: view.kind,
        caption: reportRangeCaption(
          l10n,
          view.kind,
          view.range,
          view.periodStartDay,
        ),
        today: view.today,
        keyPrefix: 'reports',
        onStep: (step) => selection.step(step, shown: view),
        onKind: (kind) => selection.selectKind(kind, shown: view),
        onCustom: selection.selectCustom,
      ),
      const SizedBox(height: AppSpacing.spaceLg),
      _Heading(l10n.reportsSummaryHeading),
      const SizedBox(height: AppSpacing.spaceSm),
      PeriodCard(
        key: const ValueKey('reports-summary'),
        period: view.period,
        currency: view.currency,
        language: language,
        income: view.income,
        expense: view.expense,
        showDayOfPeriod: view.showsDayOfPeriod,
        remainingInPeriod: view.kind == ReportRangeKind.period,
        note: view.excludeAdjustments ? l10n.reportsAdjustmentsExcluded : null,
      ),
      const SizedBox(height: AppSpacing.spaceSm),
      _AdjustmentsSwitch(
        value: view.excludeAdjustments,
        onChanged: selection.setExcludeAdjustments,
      ),
      if (!view.hasData)
        EmptyState(
          key: const ValueKey('reports-empty'),
          icon: AppDestination.reports.icon,
          title: l10n.reportsEmptyTitle,
          body: l10n.reportsEmptyBody,
        )
      else ...[
        const SizedBox(height: AppSpacing.spaceLg),
        _Segments<ReportsTab>(
          key: const ValueKey('reports-breakdown'),
          label: l10n.reportsBreakdownLabel,
          keyPrefix: 'reports-breakdown',
          values: ReportsTab.values,
          selected: tab,
          labelOf: (tab) => reportsTabLabel(l10n, tab),
          onSelected: selection.selectTab,
        ),
        if (tab != ReportsTab.fund) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          _Segments<CategoryKind>(
            key: const ValueKey('reports-kind'),
            label: l10n.reportsKindLabel,
            keyPrefix: 'reports-kind',
            values: const [CategoryKind.expense, CategoryKind.income],
            selected: view.categoryKind,
            labelOf: (kind) => categoryKindLabel(l10n, kind),
            onSelected: selection.selectCategoryKind,
          ),
        ],
        ...details,
      ],
    ]);
  }
}

/// The switch "Loại Giao dịch điều chỉnh khỏi Thu/Chi" (`reports-
/// adjustments`): a row on `surface-container-lowest` with `rounded.md`
/// corners, at least [reportsSwitchMinHeight] tall, its label wrapping at
/// large text; screen readers hear it on or off. No confirmation.
class _AdjustmentsSwitch extends StatelessWidget {
  const new({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return Material(
      color: colors.surfaceContainerLowest,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        key: const ValueKey('reports-adjustments'),
        value: value,
        onChanged: onChanged,
        minTileHeight: reportsSwitchMinHeight,
        shape: const RoundedRectangleBorder(borderRadius: radius),
        title: Text(
          l10n.reportsExcludeAdjustments,
          style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
        ),
      ),
    );
  }
}

/// A heading of the reports, read as a header.
class _Heading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    child: Text(
      text,
      style: AppTypography.headlineSm.copyWith(
        color: context.appColors.onSurface,
      ),
    ),
  );
}

/// DESIGN `primary-tabs` of the reports: Báo cáo · Xu hướng · Ngân sách in
/// a row at least 48 tall, a thin `outline-variant` line under it. The
/// [selected] tab is bold, with a [primaryTabIndicatorHeight] `primary` bar
/// under its name, read "Báo cáo, tab 1 trên 3, đã chọn". "Báo cáo" and
/// "Ngân sách" can be tapped to switch ([onSelect]); "Xu hướng" is dimmed and
/// not tappable until Story 10.3, read "Xu hướng, tab 2 trên 3, chưa dùng
/// được".
class _PrimaryTabs extends StatelessWidget {
  const new({required this.selected, required this.onSelect});

  final ReportsPrimaryTab selected;
  final ValueChanged<ReportsPrimaryTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final tabs = [
      ('report', l10n.reportsTabReport, ReportsPrimaryTab.report),
      ('trend', l10n.reportsTabTrend, ReportsPrimaryTab.trend),
      ('budget', l10n.reportsTabBudget, ReportsPrimaryTab.budget),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, (id, name, tab)) in tabs.indexed)
              Expanded(
                child: _PrimaryTab(
                  key: ValueKey('reports-tab-$id'),
                  name: name,
                  selected: tab == selected,
                  available: tab != ReportsPrimaryTab.trend,
                  onTap: tab == ReportsPrimaryTab.trend || tab == selected
                      ? null
                      : () => onSelect(tab),
                  spoken: tab == selected
                      ? l10n.reportsTabSelectedSpoken(
                          name,
                          index + 1,
                          tabs.length,
                        )
                      : tab == ReportsPrimaryTab.trend
                      ? l10n.reportsTabUnavailableSpoken(
                          name,
                          index + 1,
                          tabs.length,
                        )
                      : l10n.reportsTabAvailableSpoken(
                          name,
                          index + 1,
                          tabs.length,
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PrimaryTab extends StatelessWidget {
  const new({
    super.key,
    required this.name,
    required this.selected,
    required this.available,
    required this.onTap,
    required this.spoken,
  });

  final String name;
  final bool selected;

  /// Whether the tab can be used at all; one that cannot is dimmed.
  final bool available;

  /// Switches to the tab; `null` for the selected tab and one that cannot be
  /// used.
  final VoidCallback? onTap;
  final String spoken;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = Text(
      name,
      textAlign: TextAlign.center,
      style: AppTypography.labelLg.copyWith(
        color: selected ? colors.onSurface : colors.onSurfaceVariant,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
    return Semantics(
      container: true,
      selected: selected,
      label: spoken,
      onTap: onTap,
      excludeSemantics: true,
      child: Opacity(
        opacity: available ? 1 : 0.5,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceXs,
                    vertical: AppSpacing.spaceSmMd,
                  ),
                  child: selected
                      ? IntrinsicWidth(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              text,
                              const SizedBox(height: AppSpacing.spaceXs),
                              DecoratedBox(
                                key: const ValueKey('reports-tab-indicator'),
                                decoration: BoxDecoration(
                                  color: colors.primary,
                                  borderRadius: const BorderRadius.all(
                                    Radius.circular(AppRadius.full),
                                  ),
                                ),
                                child: const SizedBox(
                                  height: primaryTabIndicatorHeight,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.only(
                            bottom:
                                AppSpacing.spaceXs + primaryTabIndicatorHeight,
                          ),
                          child: text,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// DESIGN `segmented-tabs` (and the Chi · Thu switch, `view-switcher`
/// style): a strip on `surface-container` that scrolls sideways when it does
/// not fit, a segment per value; the [selected] one on `primary`, in bold
/// `on-primary`. Each segment is a button at least
/// [AppSpacing.minTouchTarget] tall and wide, keyed
/// `<keyPrefix>-<value name>`, in a group read [label].
class _Segments<T extends Enum> extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.keyPrefix,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final String label;
  final String keyPrefix;
  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    const itemRadius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: radius,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(AppSpacing.spaceXs),
            child: Row(
              children: [
                for (final (index, value) in values.indexed) ...[
                  if (index > 0) const SizedBox(width: AppSpacing.spaceXs),
                  _segment(value, colors, itemRadius),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _segment(T value, AppColors colors, BorderRadius radius) {
    final isSelected = value == selected;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        key: ValueKey('$keyPrefix-${value.name}'),
        color: isSelected ? colors.primary : Colors.transparent,
        borderRadius: radius,
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(
            onTap: () {
              if (!isSelected) onSelected(value);
            },
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
                minWidth: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceSmMd,
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    labelOf(value),
                    style: AppTypography.labelMd.copyWith(
                      color: isSelected
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                      fontWeight: isSelected
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
