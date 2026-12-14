import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/hero_card.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/scope_note.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Diameter of the tinted circle behind the income and expense icons.
const double periodTileIconCircleSize = 32;

/// Size of the icons of the Period card.
const double periodCardIconSize = 18;

/// The Period card (DESIGN `summary-card`): the [period] with its days and
/// which day today is, what remains (income minus expense), and the income
/// and expense, all in [currency] and formatted for [language]. Always says
/// what the figures leave out (FR-24, FR-13) with a [ScopeNote]: internal
/// transfers are not in them (`incomeExpenseTotals`), their fees are in the
/// expense.
///
/// With [home] (Home, the default) it is a `HeroCard` (Story 19.4, Calm
/// Layers) with white Thu and Chi chips, a champagne day progress bar and a
/// white scope note, laid out as the lean variant of Story 4.13:
/// the first line "Kỳ này · 05/11/2026 – 04/12/2026 · Ngày 24/30" is the
/// heading of the card for screen readers; "Còn lại trong Kỳ" and its figure
/// are on the next line, then the tiles Thu and Chi without an icon, then
/// the scope note: about 180 tall at normal text size. Otherwise (the
/// reports) the first line is the range with a calendar icon and, with
/// [showDayOfPeriod], the chip "Ngày x/y"; the tiles have their round icon;
/// what remains is "Còn lại" rather than "Còn lại trong Kỳ" unless
/// [remainingInPeriod].
///
/// With [adjustmentsExcluded] (the reports' "Loại Giao dịch điều chỉnh",
/// Story 4.7) the scope note also says that adjustment transactions are left
/// out.
class PeriodCard extends StatelessWidget {
  /// Creates the card.
  const new({
    super.key,
    required this.period,
    required this.currency,
    required this.language,
    this.income = 0,
    this.expense = 0,
    this.home = true,
    this.showDayOfPeriod = true,
    this.remainingInPeriod = true,
    this.adjustmentsExcluded = false,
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

  /// Whether this is the lean variant of Home.
  final bool home;

  /// Whether the chip "Ngày x/y" says which day of [period] today is (not
  /// on Home, where it is always in the first line).
  final bool showDayOfPeriod;

  /// Whether what remains is labelled "Còn lại trong Kỳ" (a period) rather
  /// than "Còn lại" (another range).
  final bool remainingInPeriod;

  /// Whether adjustment transactions are left out of the figures.
  final bool adjustmentsExcluded;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final remaining = income - expense;
    final range = l10n.homePeriodRange(
      _day(period.start, language),
      _day(period.end, language),
    );
    if (home) return _buildHero(context, l10n, range, remaining);
    final remainingLabel = Text(
      remainingInPeriod ? l10n.homePeriodRemaining : l10n.bookRemaining,
      style: AppTypography.labelMd.copyWith(color: colors.onSurfaceVariant),
    );
    final remainingFigure = MoneyText(
      Money(remaining, currency),
      language: language,
      style: AppTypography.currencyDisplay.copyWith(color: colors.primary),
    );
    final tiles = Row(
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
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.spaceMd),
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
        remainingLabel,
        remainingFigure,
        const SizedBox(height: AppSpacing.spaceSm),
        tiles,
        ScopeNote(adjustmentsExcluded: adjustmentsExcluded),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        boxShadow: context.appElevation.level1,
      ),
      // Little padding under the scope note: its button is already 48 tall.
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.spaceMd,
          0,
          AppSpacing.spaceMd,
          AppSpacing.space2xs,
        ),
        child: content,
      ),
    );
  }

  /// The Home variant: a [HeroCard] (Story 19.4, DESIGN `hero-card`) with the
  /// eyebrow (the first line, the heading of the card for screen readers),
  /// "Còn lại trong Kỳ" over the signed figure, the Thu and Chi chips, the
  /// champagne day progress bar and the scope note in white.
  Widget _buildHero(
    BuildContext context,
    AppLocalizations l10n,
    String range,
    int remaining,
  ) {
    String spoken(Money money) => spokenMoney(l10n, language, money);
    Widget chip(String label, int minor, AmountTone tone) {
      final money = Money(minor, currency);
      return HeroChip(
        label: label,
        figure: formatSignedMoney(money, tone, language),
        semanticLabel: '$label ${spoken(money)}',
      );
    }

    final dayCount = period.dayCount;
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: HeroEyebrow(
              l10n.homePeriodEyebrow(range, period.dayNumber, dayCount),
              key: const ValueKey('period-card-eyebrow'),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          HeroEyebrow(
            remainingInPeriod ? l10n.homePeriodRemaining : l10n.bookRemaining,
          ),
          HeroFigure(
            heroFigureText(Money(remaining, currency), language),
            semanticLabel: spoken(Money(remaining, currency)),
          ),
          const SizedBox(height: AppSpacing.spaceSmMd),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: chip(l10n.homePeriodIncome, income, AmountTone.income),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: chip(
                  l10n.homePeriodExpense,
                  expense,
                  AmountTone.expense,
                ),
              ),
            ],
          ),
          if (dayCount > 0) ...[
            const SizedBox(height: AppSpacing.spaceSmMd),
            HeroProgress(value: period.dayNumber / dayCount),
          ],
          ScopeNote(adjustmentsExcluded: adjustmentsExcluded, onHero: true),
        ],
      ),
    );
  }

  static String _day(DateTime day, AppLanguage language) =>
      formatDay(day.year, day.month, day.day, language);
}

/// One `summary-card` tile: a label and a figure signed and coloured by
/// [tone], with a tinted icon circle when it has an [icon] (not on Home). The
/// label already says "Thu" or "Chi", so the figure reads as the amount
/// alone.
class _PeriodTile extends StatelessWidget {
  const new({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.figure,
    required this.tone,
    required this.language,
  });

  final IconData? icon;
  final Color iconColor;
  final String label;
  final Money figure;
  final AmountTone tone;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final icon = this.icon;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceSm,
            vertical: icon == null ? AppSpacing.spaceXs : AppSpacing.spaceSm,
          ),
          child: Row(
            children: [
              if (icon != null) ...[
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
              ],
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
