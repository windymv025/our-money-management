import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Diameter of the tinted circle behind the income and expense icons.
const double periodTileIconCircleSize = 32;

/// Size of the icons of the Period card.
const double periodCardIconSize = 18;

/// The Period card of Home (DESIGN `summary-card`): the current [period]
/// with its days and which day today is, what remains (income minus
/// expense), and the income and expense, all in [currency] and formatted
/// for [language]. Always says what the figures leave out (FR-24, FR-13).
///
/// Until the book exists (Epic 3) the figures are 0.
class PeriodCard extends StatelessWidget {
  /// Creates the card.
  const new({
    super.key,
    required this.period,
    required this.currency,
    required this.language,
    this.income = 0,
    this.expense = 0,
  });

  /// The current period.
  final Period period;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The language of the numbers and dates.
  final AppLanguage language;

  /// The income of the period, in minor units of [currency].
  final int income;

  /// The expense of the period, in minor units of [currency], not negative.
  final int expense;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final caption = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final remaining = income - expense;
    final range = l10n.homePeriodRange(
      _day(period.start, language),
      _day(period.end, language),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        boxShadow: context.appElevation.level1,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceXs,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: periodCardIconSize,
                      color: colors.primary,
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Flexible(
                      child: Text(
                        range,
                        style: AppTypography.labelLg.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainer,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppRadius.full),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.space2xs,
                      horizontal: AppSpacing.spaceSm,
                    ),
                    child: Text(
                      l10n.homePeriodDay(period.dayNumber, period.dayCount),
                      style: AppTypography.labelMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceSmMd),
            Text(
              l10n.homePeriodRemaining,
              style: AppTypography.labelMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            Text(
              formatMoney(Money(remaining, currency), language),
              style: AppTypography.currencyDisplay.copyWith(
                color: remaining < 0 ? colors.expenseText : colors.primary,
              ),
            ),
            Text(l10n.homePeriodScopeTransfers, style: caption),
            Text(l10n.homePeriodScopePrivateFunds, style: caption),
            const SizedBox(height: AppSpacing.spaceSmMd),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _PeriodTile(
                    icon: Icons.arrow_downward,
                    iconColor: colors.income,
                    label: l10n.homePeriodIncome,
                    figure: formatMoney(Money(income, currency), language),
                    figureColor: colors.incomeText,
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(
                  child: _PeriodTile(
                    icon: Icons.arrow_upward,
                    iconColor: colors.expense,
                    label: l10n.homePeriodExpense,
                    figure: formatMoney(Money(expense, currency), language),
                    figureColor: colors.expenseText,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _day(DateTime day, AppLanguage language) =>
      formatDay(day.year, day.month, day.day, language);
}

/// One `summary-card` tile: a tinted icon circle, a label and a figure.
class _PeriodTile extends StatelessWidget {
  const new({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.figure,
    required this.figureColor,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String figure;
  final Color figureColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceSm),
          child: Row(
            children: [
              ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: periodTileIconCircleSize,
                    child: Icon(
                      icon,
                      size: periodCardIconSize,
                      color: iconColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTypography.labelMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      figure,
                      style: AppTypography.labelLg.copyWith(color: figureColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
