import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/budgets/budget_use_cases.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show bookSnapshotProvider;
import 'package:our_money/presentation/budgets/budget_labels.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The "Ngân sách" tab of the reports (S18, Story 10.1), the children of the
/// reports' scroll view under the top tabs: the period of today (its name,
/// "Kỳ 12/2026", and its days), "Sửa Ngân sách" for the owner, and one row
/// per top-level expense category with its limit or "Chưa đặt". A limit that
/// comes from an earlier period says "Sao từ Kỳ trước".
///
/// "Sửa Ngân sách" asks for an expense category, then opens the budget form
/// of that category for this period; the owner can also tap a row. Everyone
/// else sees the limits and nothing to edit. Compared with the real spend is
/// Story 10.2.
class BudgetTab extends ConsumerWidget {
  /// Creates the tab.
  const new({super.key});

  /// The children of the tab, for a column in the reports' scroll view.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final household = ref.watch(currentHouseholdProvider).value;
    if (household == null) return const SizedBox.shrink();
    final snapshot = ref.watch(bookSnapshotProvider);
    final language = ref.watch(appLanguageProvider);
    final today = ref.watch(appTodayProvider);
    final period = periodOf(today, startDay: household.periodStartDay);
    final label = periodLabelOf(period);
    final canEdit = household.can(
      HouseholdPermission.manageAccountsAndCategories,
    );
    final categories = [
      for (final node in categoryTree(snapshot, CategoryKind.expense).active)
        node.parent,
    ];

    String day(DateTime date) =>
        formatDay(date.year, date.month, date.day, language);

    Future<void> edit() async {
      final router = GoRouter.of(context);
      final id = await showCategoryPicker(
        context,
        snapshot: snapshot,
        kind: CategoryKind.expense,
        subcategoriesEnabled: false,
        canManage: canEdit,
        onOpenCategories: () =>
            unawaited(router.push<void>(AppRoutes.categories)),
      );
      if (id == null) return;
      unawaited(router.push<void>(AppRoutes.editBudget(id, label)));
    }

    return Column(
      key: const ValueKey('budget-tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            budgetPeriodText(l10n, label),
            key: const ValueKey('budget-period'),
            style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        Text(
          '${day(period.start)} – ${day(period.end)}',
          key: const ValueKey('budget-period-range'),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
        if (canEdit) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonalIcon(
              key: const ValueKey('budget-edit'),
              onPressed: () => unawaited(edit()),
              icon: const Icon(Symbols.edit_rounded),
              label: Text(l10n.budgetEdit),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.spaceLg),
        Semantics(
          container: true,
          header: true,
          child: Text(
            l10n.budgetListHeading,
            style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        if (categories.isEmpty)
          EmptyState(
            key: const ValueKey('budget-empty'),
            icon: AppDestination.reports.icon,
            title: l10n.budgetListHeading,
            body: l10n.budgetNoCategories,
          )
        else
          for (final category in categories)
            _BudgetRow(
              key: ValueKey('budget-row-${category.id}'),
              name: category.name,
              limit: effectiveBudget(snapshot, category.id, label),
              language: language,
              onTap: canEdit
                  ? () => unawaited(
                      GoRouter.of(context)
                          .push<void>(AppRoutes.editBudget(category.id, label)),
                    )
                  : null,
            ),
      ],
    );
  }
}

/// One category and its limit, or "Chưa đặt".
class _BudgetRow extends StatelessWidget {
  const new({
    super.key,
    required this.name,
    required this.limit,
    required this.language,
    required this.onTap,
  });

  final String name;
  final EffectiveBudget? limit;
  final AppLanguage language;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final limit = this.limit;
    return Semantics(
      container: true,
      button: onTap != null,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: AppTypography.bodyLg.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      if (limit != null && limit.copied)
                        Text(
                          l10n.budgetCopiedLabel,
                          key: const ValueKey('budget-row-copied'),
                          style: AppTypography.bodySm.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                if (limit == null)
                  Text(
                    l10n.budgetNotSet,
                    key: const ValueKey('budget-row-not-set'),
                    style: AppTypography.bodyMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  )
                else
                  MoneyText(limit.amount, language: language),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
