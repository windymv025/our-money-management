import 'dart:math' as math;

import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/budgets/budget_progress.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Height of the bar of a `budget-bar`.
const double budgetBarHeight = 12;

/// Gap between the part of the bar within the limit and the part over it.
const double budgetBarOverGap = 2;

/// The "Còn X" or "Vượt X" text of a spend against a limit.
String budgetStatusText(
  AppLocalizations l10n,
  AppLanguage language, {
  required int limit,
  required int spent,
  required String currency,
}) => spent > limit
    ? l10n.budgetOver(formatMoney(Money(spent - limit, currency), language))
    : l10n.budgetLeft(formatMoney(Money(limit - spent, currency), language));

/// DESIGN `budget-bar` (Story 10.2): a row "[name]  [spent / limit]" over a
/// bar 12 high with `full` corners on `surface-container`, the part within
/// the limit in `primary` and the part over it in `expense`, set apart by 2
/// px; the bar is as long as the larger of the spend and the limit. Under it
/// "Còn X", or "Vượt X" in `expense-text` with an icon, so being over is
/// never only a colour. One item for screen readers. Texts wrap at large
/// text, nothing is cut.
///
/// A spend of 0 or less (refunds) leaves the bar empty. [bold] is for the
/// total row. Inside, `<keyPrefix>-amounts`, `<keyPrefix>-bar` and
/// `<keyPrefix>-status`.
class BudgetBar extends StatelessWidget {
  /// Creates the bar of [spent] against [limit] (minor units of
  /// [currency]) for [name].
  const new({
    super.key,
    required this.keyPrefix,
    required this.name,
    required this.limit,
    required this.spent,
    required this.currency,
    required this.language,
    this.bold = false,
    this.copiedLabel,
  });

  /// The start of the keys inside.
  final String keyPrefix;

  /// The category, or "Tổng".
  final String name;

  /// The limit.
  final int limit;

  /// What was spent; 0 or less after refunds.
  final int spent;

  /// The ISO 4217 code the amounts are in.
  final String currency;

  /// The language of the numbers.
  final AppLanguage language;

  /// Whether the name is set heavier (the total row).
  final bool bold;

  /// A line under the name ("Sao từ Kỳ trước"), or `null`.
  final String? copiedLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final over = spent > limit;
    final spentText = formatMoney(Money(spent, currency), language);
    final limitText = formatMoney(Money(limit, currency), language);
    final status = budgetStatusText(
      l10n,
      language,
      limit: limit,
      spent: spent,
      currency: currency,
    );
    final spokenStatus = over
        ? l10n.budgetOver(
            spokenMoney(l10n, language, Money(spent - limit, currency)),
          )
        : l10n.budgetLeft(
            spokenMoney(l10n, language, Money(limit - spent, currency)),
          );
    final spoken = l10n.budgetBarSpoken(
      name,
      spokenMoney(l10n, language, Money(spent < 0 ? 0 : spent, currency)),
      spokenMoney(l10n, language, Money(limit, currency)),
      spokenStatus,
    );
    final nameStyle = (bold ? AppTypography.labelLg : AppTypography.bodyLg)
        .copyWith(
          color: colors.onSurface,
          fontWeight: bold ? FontWeight.w700 : null,
        );
    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.spaceSm,
                runSpacing: AppSpacing.spaceXs,
                children: [
                  Text(name, style: nameStyle),
                  Text(
                    l10n.budgetSpentOfLimit(spentText, limitText),
                    key: ValueKey('$keyPrefix-amounts'),
                    style: AppTypography.bodyMd.copyWith(
                      color: colors.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (copiedLabel != null)
                Text(
                  copiedLabel!,
                  key: ValueKey('$keyPrefix-copied'),
                  style: AppTypography.bodySm.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: AppSpacing.spaceXs),
              _Bar(key: ValueKey('$keyPrefix-bar'), limit: limit, spent: spent),
              const SizedBox(height: AppSpacing.spaceXs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (over) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Symbols.error_rounded,
                        size: 16,
                        color: colors.expenseText,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceXs),
                  ],
                  Expanded(
                    child: Text(
                      status,
                      key: ValueKey('$keyPrefix-status'),
                      style: AppTypography.labelMd.copyWith(
                        color: over
                            ? colors.expenseText
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The bar itself: `surface-container` track, `primary` within the limit,
/// `expense` over it after a gap of [budgetBarOverGap].
class _Bar extends StatelessWidget {
  const new({super.key, required this.limit, required this.spent});

  final int limit;
  final int spent;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final whole = math.max(math.max(spent, limit), 1);
    final within = spent <= 0 ? 0.0 : math.min(spent, limit) / whole;
    final over = spent > limit ? (spent - limit) / whole : 0.0;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
      child: SizedBox(
        height: budgetBarHeight,
        child: ColoredBox(
          color: colors.surfaceContainer,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final withinWidth = width * within;
              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: withinWidth,
                    child: ColoredBox(color: colors.primary),
                  ),
                  if (over > 0) ...[
                    Positioned(
                      left: withinWidth,
                      top: 0,
                      bottom: 0,
                      right: 0,
                      child: ColoredBox(color: colors.expense),
                    ),
                    if (withinWidth > 0)
                      Positioned(
                        left: withinWidth,
                        top: 0,
                        bottom: 0,
                        width: budgetBarOverGap,
                        child: ColoredBox(color: colors.surfaceContainerLowest),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The total row of [progress]: "Tổng", all spent / all limits, "Còn X" or
/// "Vượt X".
class BudgetTotalBar extends StatelessWidget {
  /// Creates the total row of [progress].
  const new({
    super.key,
    required this.keyPrefix,
    required this.progress,
    required this.currency,
    required this.language,
  });

  /// The start of the keys inside.
  final String keyPrefix;

  /// The budgets of the period.
  final BudgetProgress progress;

  /// The ISO 4217 code the amounts are in.
  final String currency;

  /// The language of the numbers.
  final AppLanguage language;

  @override
  Widget build(BuildContext context) => BudgetBar(
    keyPrefix: keyPrefix,
    name: AppLocalizations.of(context).budgetTotalLabel,
    limit: progress.totalLimit,
    spent: progress.totalSpent,
    currency: currency,
    language: language,
    bold: true,
  );
}
