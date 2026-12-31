import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/budgets/budget_progress.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show bookSnapshotProvider;
import 'package:our_money/presentation/budgets/budget_bar.dart';
import 'package:our_money/presentation/budgets/budget_labels.dart';
import 'package:our_money/presentation/budgets/budget_providers.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/scope_note.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/reports/reports_event_scope.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The "Ngân sách" tab of the reports (S18, Stories 10.1 and 10.2), a
/// sliver of the reports' scroll view under the top tabs. From the top:
///
/// - the period selector `‹ Kỳ 12/2026 ›` with its days ([BudgetPeriodChoice]);
/// - for the owner, the text button "Sửa" at the end of that row (read "Sửa
///   Ngân sách"; the empty state has a button too);
/// - the total row, then the `scope-note` "Không gồm Tài khoản riêng người
///   khác" (and "Đã loại Giao dịch điều chỉnh" while the reports leave them
///   out);
/// - a line of text about what is over budget;
/// - a `budget-bar` per category with a budget (limit, spend, "Còn X" or
///   "Vượt X"; "Sao từ Kỳ trước" for a copied limit);
/// - the categories without a budget, "Chưa đặt", with no bar;
/// - "Xem dạng bảng": the same as a table, and "Xem dạng thanh" back.
///
/// The spend of a category is the one of the reports for the same days
/// ([budgetProgress]). The owner taps a row, or "Sửa Ngân sách", to set a
/// limit for the period shown; everyone else only reads. No alerts (P2).
class BudgetTab extends ConsumerStatefulWidget {
  /// Creates the tab.
  const new({super.key});

  @override
  ConsumerState<BudgetTab> createState() => _BudgetTabState();
}

class _BudgetTabState extends ConsumerState<BudgetTab> {
  bool _table = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final household = ref.watch(currentHouseholdProvider).value;
    final view = ref.watch(budgetViewProvider);
    if (household == null || view == null) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final names = ref.watch(budgetCategoryNamesProvider);
    final language = ref.watch(appLanguageProvider);
    final progress = view.progress;
    final label = view.label;
    final canEdit = household.can(
      HouseholdPermission.manageAccountsAndCategories,
    );
    final nameOf = names.nameOf;
    String day(DateTime date) =>
        formatDay(date.year, date.month, date.day, language);

    Future<void> edit() async {
      final router = GoRouter.of(context);
      final id = await showCategoryPicker(
        context,
        snapshot: ref.read(bookSnapshotProvider),
        kind: CategoryKind.expense,
        subcategoriesEnabled: false,
        canManage: canEdit,
        onOpenCategories: () =>
            unawaited(router.push<void>(AppRoutes.categories)),
      );
      if (id == null) return;
      unawaited(router.push<void>(AppRoutes.editBudget(id, label)));
    }

    VoidCallback? onTapOf(String id) => canEdit
        ? () => unawaited(
            GoRouter.of(context).push<void>(AppRoutes.editBudget(id, label)),
          )
        : null;

    final hasCategories =
        progress.lines.isNotEmpty || progress.unset.isNotEmpty;
    Widget barRow(int index) {
      final line = progress.lines[index];
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceMd),
        child: _TapRow(
          key: ValueKey('budget-row-${line.categoryId}'),
          onTap: onTapOf(line.categoryId),
          child: BudgetBar(
            key: ValueKey('budget-bar-${line.categoryId}'),
            keyPrefix: 'budget-bar-${line.categoryId}',
            name: nameOf(line.categoryId),
            limit: line.limit,
            spent: line.spent,
            currency: view.currency,
            language: language,
            copiedLabel: line.copied ? l10n.budgetCopiedLabel : null,
          ),
        ),
      );
    }

    Widget unsetRow(String id) => _TapRow(
      key: ValueKey('budget-row-$id'),
      onTap: onTapOf(id),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceMd,
            vertical: AppSpacing.spaceSm,
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.spaceSm,
            children: [
              Text(
                nameOf(id),
                style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
              ),
              Text(
                l10n.budgetNotSet,
                key: ValueKey('budget-row-not-set-$id'),
                style: AppTypography.bodyMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // The tab is a sliver of the reports' scroll view: the top part in a
    // column, the long lists (bars, categories without a budget) lazy.
    final top = Column(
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
                  key: const ValueKey('budget-period-previous'),
                  tooltip: l10n.budgetPeriodPrevious,
                  color: colors.onSurfaceVariant,
                  icon: const Icon(Symbols.chevron_left_rounded),
                  onPressed: () =>
                      ref.read(budgetPeriodChoiceProvider.notifier).step(-1),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Semantics(
                        container: true,
                        header: true,
                        child: Text(
                          budgetPeriodText(l10n, label),
                          key: const ValueKey('budget-period'),
                          textAlign: TextAlign.center,
                          style: AppTypography.headlineSm.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        '${day(view.period.start)} – ${day(view.period.end)}',
                        key: const ValueKey('budget-period-range'),
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMd.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const ValueKey('budget-period-next'),
                  tooltip: l10n.budgetPeriodNext,
                  color: colors.onSurfaceVariant,
                  icon: const Icon(Symbols.chevron_right_rounded),
                  onPressed: () =>
                      ref.read(budgetPeriodChoiceProvider.notifier).step(1),
                ),
                if (canEdit)
                  Semantics(
                    container: true,
                    button: true,
                    label: l10n.budgetEdit,
                    excludeSemantics: true,
                    onTap: () => unawaited(edit()),
                    child: TextButton(
                      key: const ValueKey('budget-edit'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(
                          AppSpacing.minTouchTarget,
                          AppSpacing.minTouchTarget,
                        ),
                      ),
                      onPressed: () => unawaited(edit()),
                      child: Text(l10n.budgetEditShort),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        if (progress.lines.isNotEmpty) ...[
          GroupedListSection(
            rows: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceMd,
                ),
                child: BudgetTotalBar(
                  key: const ValueKey('budget-total'),
                  keyPrefix: 'budget-total',
                  progress: progress,
                  currency: view.currency,
                  language: language,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.spaceSm),
        ],
        ScopeNote(
          privateFundsOnly: true,
          adjustmentsExcluded: view.excludeAdjustments,
        ),
        const EventScopeNote(showCount: false),
        const SizedBox(height: AppSpacing.spaceSm),
        Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            budgetSummaryText(
              l10n,
              progress,
              nameOf: nameOf,
              money: (minor) =>
                  formatMoney(Money(minor, view.currency), language),
            ),
            key: const ValueKey('budget-summary'),
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        if (!hasCategories)
          EmptyState(
            key: const ValueKey('budget-empty'),
            icon: AppDestination.reports.icon,
            title: l10n.budgetListHeading,
            body: l10n.budgetNoCategories,
            action: canEdit
                ? FilledButton.tonal(
                    key: const ValueKey('budget-empty-edit'),
                    onPressed: () => unawaited(edit()),
                    child: Text(l10n.budgetEmptyAction),
                  )
                : null,
          ),
      ],
    );
    return SliverMainAxisGroup(
      key: const ValueKey('budget-tab'),
      slivers: [
        SliverToBoxAdapter(child: top),
        if (hasCategories) ...[
          if (progress.lines.isNotEmpty)
            if (_table)
              SliverToBoxAdapter(
                child: _BudgetTable(
                  key: const ValueKey('budget-table'),
                  progress: progress,
                  nameOf: nameOf,
                  currency: view.currency,
                  language: language,
                ),
              )
            else
              GroupedListSliver(
                rowCount: progress.lines.length,
                rowBuilder: (context, index) => barRow(index),
              ),
          if (progress.unset.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: GroupedListTokens.groupGap),
                child: GroupedListHeading(l10n.budgetListHeading),
              ),
            ),
            GroupedListSliver(
              rowCount: progress.unset.length,
              rowBuilder: (context, index) => unsetRow(progress.unset[index]),
            ),
          ],
          if (progress.lines.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: const ValueKey('budget-view-toggle'),
                    onPressed: () => setState(() => _table = !_table),
                    child: Text(
                      _table ? l10n.budgetViewBars : l10n.budgetViewTable,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// The line of text above the budgets: which categories are over and by
/// how much, that none is, or that no budget is set. [money] formats minor
/// units of the household's main currency.
String budgetSummaryText(
  AppLocalizations l10n,
  BudgetProgress progress, {
  required String Function(String categoryId) nameOf,
  required String Function(int minor) money,
}) {
  if (progress.isEmpty) return l10n.budgetSummaryNone;
  final over = progress.overLines;
  if (over.isEmpty) return l10n.budgetSummaryAllWithin;
  if (over.length == 1) {
    return l10n.budgetSummaryOverOne(
      nameOf(over.single.categoryId),
      money(progress.overTotal),
    );
  }
  return l10n.budgetSummaryOverMany(
    over.length,
    over.map((line) => nameOf(line.categoryId)).join(', '),
    money(progress.overTotal),
  );
}

/// A row that the owner can tap to set its limit.
class _TapRow extends StatelessWidget {
  const new({super.key, required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: onTap != null,
    button: onTap != null,
    onTap: onTap,
    child: InkWell(onTap: onTap, child: child),
  );
}

/// The budgets as a table: Danh mục · Hạn mức · Đã chi · Còn/Vượt, with the
/// total at the end. Scrolls sideways when the text is large.
class _BudgetTable extends StatelessWidget {
  const new({
    super.key,
    required this.progress,
    required this.nameOf,
    required this.currency,
    required this.language,
  });

  final BudgetProgress progress;
  final String Function(String id) nameOf;
  final String currency;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    String money(int minor) => formatMoney(Money(minor, currency), language);

    Widget cell(
      String text, {
      TextStyle? style,
      Color? color,
      bool end = true,
      Key? key,
      double? maxWidth,
    }) => Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceSm,
        vertical: AppSpacing.spaceSm,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
        child: Text(
          text,
          key: key,
          textAlign: end ? TextAlign.end : TextAlign.start,
          style: (style ?? AppTypography.bodyMd).copyWith(
            color: color ?? colors.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );

    TableRow row({
      required String name,
      required int limit,
      required int spent,
      required String idKey,
      bool bold = false,
    }) {
      final over = spent > limit;
      final style = bold ? AppTypography.labelLg : AppTypography.bodyMd;
      return TableRow(
        children: [
          cell(
            name,
            style: style,
            end: false,
            maxWidth: 160,
            key: ValueKey('budget-table-$idKey-name'),
          ),
          cell(money(limit), style: style),
          cell(money(spent), style: style),
          cell(
            budgetStatusText(
              l10n,
              language,
              limit: limit,
              spent: spent,
              currency: currency,
            ),
            style: style,
            color: over ? colors.expenseText : null,
            key: ValueKey('budget-table-$idKey-status'),
          ),
        ],
      );
    }

    final header = TableRow(
      children: [
        cell(
          l10n.budgetTableCategory,
          style: AppTypography.labelMd,
          color: colors.onSurfaceVariant,
          end: false,
        ),
        cell(
          l10n.budgetTableLimit,
          style: AppTypography.labelMd,
          color: colors.onSurfaceVariant,
        ),
        cell(
          l10n.budgetTableSpent,
          style: AppTypography.labelMd,
          color: colors.onSurfaceVariant,
        ),
        cell(
          l10n.budgetTableRemaining,
          style: AppTypography.labelMd,
          color: colors.onSurfaceVariant,
        ),
      ],
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          header,
          for (final line in progress.lines)
            row(
              name: nameOf(line.categoryId),
              limit: line.limit,
              spent: line.spent,
              idKey: line.categoryId,
            ),
          row(
            name: l10n.budgetTotalLabel,
            limit: progress.totalLimit,
            spent: progress.totalSpent,
            idKey: 'total',
            bold: true,
          ),
        ],
      ),
    );
  }
}
