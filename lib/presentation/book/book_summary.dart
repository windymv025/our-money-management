import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_period_rows.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/budgets/budget_bar.dart';
import 'package:our_money/presentation/budgets/budget_providers.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The key of the line of [account] in the "Chi theo Tài khoản tiền" block:
/// `book-summary-account-<accountId>`, or
/// `book-summary-account-pf-<membershipId>` for another member's private
/// fund.
ValueKey<String> bookSummaryAccountKey(AccountRef account) =>
    ValueKey(switch (account) {
      Owned(:final accountId) => 'book-summary-account-$accountId',
      PrivateFundOf(:final membershipId) =>
        'book-summary-account-pf-$membershipId',
    });

/// The book's "Tổng kết" view (FR-25, UX-DR189, UX-DR359): under
/// [headerSlivers]
/// (the switcher, the period selector and the Period card with Thu, Chi,
/// Còn lại of the range and its two scope lines), the block "Chi theo Tài
/// khoản tiền" of the range of [view] ([bookAccountExpensesProvider]):
///
/// - a line per account with an expense that counts in the range, by
///   group, then by order within the group, a hidden account at its place
///   in its group; its name on the left and its expense on the right,
///   signed and coloured as an expense;
/// - under a divider, "Tổng Chi", the expense of the range
///   ([BookView.expense]): the lines add up to it, transfer fees included;
/// - a range with transactions but no expense: "Không có khoản Chi trong
///   khoảng này" instead of the lines and the total.
///
/// Each line is one item for screen readers ("Tiền mặt: Chi 392.000
/// đồng"), not a button. Above [periodRowStackedTextScale] the name and
/// the amount stack; long names wrap, nothing shrinks.
class BookSummary extends ConsumerWidget {
  /// Creates the summary of [view] under [headerSlivers], keeping [padding]
  /// clear
  /// of the bars.
  const new({
    super.key,
    required this.view,
    required this.headerSlivers,
    this.padding = EdgeInsets.zero,
  });

  /// The book shown, on [BookViewMode.summary], with transactions.
  final BookView view;

  /// What the block scrolls under.
  final List<Widget> headerSlivers;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final rows = ref.watch(bookAccountExpensesProvider);
    final budgets = ref.watch(bookBudgetProgressProvider);
    final snapshot = ref.watch(bookSnapshotProvider);
    final labels = BookLabels(
      l10n: l10n,
      language: language,
      snapshot: snapshot,
      memberNames: null,
      fundOwnerNames: ref.watch(fundOwnerNamesProvider).value,
    );
    final stacked =
        MediaQuery.textScalerOf(context).scale(10) / 10 >
        periodRowStackedTextScale;
    _SummaryLine line(
      Key key, {
      required String name,
      required int expense,
      required String spoken,
    }) => _SummaryLine(
      key: key,
      name: name,
      money: Money(expense, view.currency),
      language: language,
      spoken: spoken,
      stacked: stacked,
    );
    String spokenAmount(int minor) =>
        spokenMoney(l10n, language, Money(minor, view.currency));

    // A new range: a new scroll view, at its top.
    return KeyedSubtree(
      key: ValueKey(view.range),
      child: CustomScrollView(
        key: const ValueKey('book-summary'),
        slivers: [
          ...headerSlivers,
          SliverPadding(
            padding: padding,
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.spaceMd),
                  DecoratedBox(
                    key: const ValueKey('book-summary-accounts'),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLowest,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadius.md),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.spaceMd,
                        vertical: AppSpacing.spaceSmMd,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            container: true,
                            header: true,
                            child: Text(
                              l10n.bookSummaryAccountsHeading,
                              style: AppTypography.headlineSm.copyWith(
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.spaceSm),
                          if (rows.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.spaceSm,
                              ),
                              child: Text(
                                l10n.bookSummaryNoExpense,
                                key: const ValueKey('book-summary-no-expense'),
                                style: AppTypography.bodyMd.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            )
                          else ...[
                            for (final (row, name) in [
                              for (final row in rows)
                                (row, labels.accountName(row.account)),
                            ])
                              line(
                                bookSummaryAccountKey(row.account),
                                name: name,
                                expense: row.expense,
                                spoken: l10n.bookSummaryAccountSpoken(
                                  name,
                                  spokenAmount(row.expense),
                                ),
                              ),
                            const Divider(height: AppSpacing.spaceSm),
                            line(
                              const ValueKey('book-summary-expense-total'),
                              name: l10n.bookSummaryExpenseTotal,
                              expense: view.expense,
                              spoken: l10n.bookSummaryTotalSpoken(
                                spokenAmount(view.expense),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (budgets != null) ...[
                    const SizedBox(height: AppSpacing.spaceMd),
                    DecoratedBox(
                      key: const ValueKey('book-summary-budget'),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLowest,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(AppRadius.md),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.spaceMd,
                          vertical: AppSpacing.spaceSmMd,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              container: true,
                              header: true,
                              child: Text(
                                l10n.budgetSummaryHeading,
                                style: AppTypography.headlineSm.copyWith(
                                  color: colors.onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.spaceSm),
                            BudgetTotalBar(
                              key: const ValueKey(
                                'book-summary-budget-total-bar',
                              ),
                              keyPrefix: 'book-summary-budget-total',
                              progress: budgets,
                              currency: view.currency,
                              language: language,
                            ),
                            for (final line in budgets.lines)
                              BudgetBar(
                                key: ValueKey(
                                  'book-summary-budget-row-${line.categoryId}',
                                ),
                                keyPrefix:
                                    'book-summary-budget-${line.categoryId}',
                                name:
                                    snapshot.category(line.categoryId)?.name ??
                                    '',
                                limit: line.limit,
                                spent: line.spent,
                                currency: view.currency,
                                language: language,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A line of the "Chi theo Tài khoản tiền" block: [name] on the left,
/// [money] as an expense on the right; [stacked], one under the other. One
/// item for screen readers, [spoken].
class _SummaryLine extends StatelessWidget {
  const new({
    super.key,
    required this.name,
    required this.money,
    required this.language,
    required this.spoken,
    required this.stacked,
  });

  final String name;
  final Money money;
  final AppLanguage language;
  final String spoken;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final nameText = Text(
      name,
      style: AppTypography.labelLg.copyWith(color: colors.onSurface),
    );
    final amountText = Text(
      formatSignedMoney(money, AmountTone.expense, language),
      textAlign: TextAlign.end,
      style: AppTypography.labelLg.copyWith(
        color: moneyColor(
          colors,
          money,
          AmountTone.expense,
          neutral: colors.onSurface,
        ),
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [nameText, amountText],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: nameText),
                  const SizedBox(width: AppSpacing.spaceMd),
                  amountText,
                ],
              ),
      ),
    );
  }
}
