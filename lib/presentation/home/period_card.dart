import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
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
/// for [language]. Always says what the figures leave out (FR-24, FR-13):
/// internal transfers are not in them (`incomeExpenseTotals`), their fees
/// are in the expense.
///
/// The book shows it for the range it shows: without "Ngày x/y" unless
/// [showDayOfPeriod], and with "Còn lại" rather than "Còn lại trong Kỳ"
/// unless [remainingInPeriod].
///
/// With a [matchCount], it is the card of the results of the book's search
/// and filters ("Tổng của kết quả", Story 4.5): its first line says "N
/// Giao dịch khớp" instead of the range and the day chip, and what remains
/// is "Còn lại"; [income] and [expense] are those of the results.
///
/// With a [carryOver] (the book's "Chuyển từ Kỳ trước", FR-54), what
/// remains includes it; [income] and [expense] never do.
///
/// A [note] is a third scope line under the two (the reports' "Đã loại
/// Giao dịch điều chỉnh", Story 4.7).
class PeriodCard extends StatelessWidget {
  /// Creates the card.
  const new({
    super.key,
    required this.period,
    required this.currency,
    required this.language,
    this.income = 0,
    this.expense = 0,
    this.showDayOfPeriod = true,
    this.remainingInPeriod = true,
    this.matchCount,
    this.note,
    this.carryOver,
  });

  /// The current period.
  final Period period;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The language of the numbers and dates.
  final AppLanguage language;

  /// The income of the period, in minor units of [currency]; negative
  /// when reversals outweigh it.
  final int income;

  /// The expense of the period, in minor units of [currency]; negative
  /// when refunds outweigh it (shown with `+`, as income).
  final int expense;

  /// Whether the chip "Ngày x/y" says which day of [period] today is.
  final bool showDayOfPeriod;

  /// Whether what remains is labelled "Còn lại trong Kỳ" (a period) rather
  /// than "Còn lại" (another range).
  final bool remainingInPeriod;

  /// How many rows the book's results have, or `null` for the card of a
  /// range.
  final int? matchCount;

  /// A third scope line under "Không gồm Chuyển khoản nội bộ" and "Không
  /// gồm Quỹ riêng của người khác", or `null` for none.
  final String? note;

  /// What earlier periods carry into [period], in minor units of
  /// [currency], or `null` for none.
  final int? carryOver;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final caption = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final remaining = income - expense + (carryOver ?? 0);
    final range = l10n.homePeriodRange(
      _day(period.start, language),
      _day(period.end, language),
    );
    final matchCount = this.matchCount;
    final note = this.note;
    final card = DecoratedBox(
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
            if (matchCount != null)
              Text(
                l10n.bookFilterMatchCount(matchCount),
                style: AppTypography.labelLg.copyWith(color: colors.onSurface),
              )
            else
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
                        Symbols.calendar_today_rounded,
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
                  if (showDayOfPeriod)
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
              remainingInPeriod && matchCount == null
                  ? l10n.homePeriodRemaining
                  : l10n.bookRemaining,
              style: AppTypography.labelMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            MoneyText(
              Money(remaining, currency),
              language: language,
              style: AppTypography.currencyDisplay.copyWith(
                color: colors.primary,
              ),
            ),
            Text(l10n.homePeriodScopeTransfers, style: caption),
            Text(l10n.homePeriodScopePrivateFunds, style: caption),
            if (note != null)
              Text(
                note,
                key: const ValueKey('period-card-note'),
                style: caption,
              ),
            const SizedBox(height: AppSpacing.spaceSmMd),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _PeriodTile(
                    icon: Symbols.arrow_downward_rounded,
                    iconColor: colors.income,
                    label: l10n.homePeriodIncome,
                    figure: Money(income, currency),
                    tone: AmountTone.income,
                    language: language,
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(
                  child: _PeriodTile(
                    icon: Symbols.arrow_upward_rounded,
                    iconColor: colors.expense,
                    label: l10n.homePeriodExpense,
                    figure: Money(expense, currency),
                    tone: AmountTone.expense,
                    language: language,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (matchCount == null) return card;
    return Semantics(
      container: true,
      label: l10n.bookResultsTitle,
      child: card,
    );
  }

  static String _day(DateTime day, AppLanguage language) =>
      formatDay(day.year, day.month, day.day, language);
}

/// One `summary-card` tile: a tinted icon circle, a label and a figure
/// signed and coloured by [tone]. The label already says "Thu" or "Chi", so
/// the figure reads as the amount alone.
class _PeriodTile extends StatelessWidget {
  const new({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.figure,
    required this.tone,
    required this.language,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final Money figure;
  final AmountTone tone;
  final AppLanguage language;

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
                    MoneyText(
                      figure,
                      language: language,
                      tone: tone,
                      style: AppTypography.labelLg,
                      semanticsLabel: spokenMoney(
                        AppLocalizations.of(context),
                        language,
                        figure,
                      ),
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
