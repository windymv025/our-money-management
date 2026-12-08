import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/scope_note.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// DESIGN `summary-strip`: the totals of a range in one band on
/// `surface-container-low`, at least [SummaryStripTokens.minHeight] tall:
/// three cells, Thu · Chi · Còn lại (a label in `label-md`, the figure in
/// `currency-body`), and under it the [ScopeNote]. It never repeats the dates
/// of the range: the period selector above it shows them.
///
/// Still [income] minus [expense] is what remains, plus the [carryOver] when
/// there is one; [income] and [expense] never include it. From
/// [SummaryStripTokens.stackAtScale] of text size the cells stack into three
/// lines "label · figure"; a figure that does not fit its cell is scaled
/// down, never cut.
///
/// With a [matchCount] it is "Tổng của kết quả" (the search or filter
/// results): the band starts with that title and "N Giao dịch khớp".
///
/// Screen readers read the band as one group: "Thu kỳ này 12.500.000 đồng,
/// Chi kỳ này 8.240.000 đồng, Còn lại 4.260.000 đồng" ([inPeriod]), then the
/// full scope sentence.
class SummaryStrip extends StatelessWidget {
  /// Creates the strip of the totals of a range, in [currency].
  const new({
    super.key,
    required this.income,
    required this.expense,
    required this.currency,
    required this.language,
    this.carryOver,
    this.inPeriod = false,
    this.matchCount,
    this.showScope = true,
    this.adjustmentsExcluded = false,
  });

  /// The income of the range, in minor units of [currency].
  final int income;

  /// The expense of the range, in minor units of [currency].
  final int expense;

  /// The ISO 4217 code of the amounts.
  final String currency;

  /// The language of the numbers.
  final AppLanguage language;

  /// What earlier periods carry into the range, or `null` for none.
  final int? carryOver;

  /// Whether the range is a period, so screen readers say "kỳ này".
  final bool inPeriod;

  /// How many rows the results have, or `null` when the strip is not that of
  /// results.
  final int? matchCount;

  /// Whether the [ScopeNote] shows under the strip.
  final bool showScope;

  /// Whether adjustment transactions are left out of the figures.
  final bool adjustmentsExcluded;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final remaining = income - expense + (carryOver ?? 0);
    final incomeMoney = Money(income, currency);
    final expenseMoney = Money(expense, currency);
    final remainingMoney = Money(remaining, currency);
    final stacked =
        MediaQuery.textScalerOf(context).scale(10) / 10 >=
        SummaryStripTokens.stackAtScale;
    final matchCount = this.matchCount;
    String speak(Money money) => spokenMoney(l10n, language, money);
    final spoken = matchCount != null
        ? l10n.summaryStripResultsSpoken(
            matchCount,
            speak(incomeMoney),
            speak(expenseMoney),
            speak(remainingMoney),
          )
        : (inPeriod ? l10n.summaryStripSpokenPeriod : l10n.summaryStripSpoken)(
            speak(incomeMoney),
            speak(expenseMoney),
            speak(remainingMoney),
          );
    final cells = [
      _Cell(
        key: const ValueKey('summary-strip-income'),
        label: l10n.homePeriodIncome,
        money: incomeMoney,
        tone: AmountTone.income,
        language: language,
        stacked: stacked,
      ),
      _Cell(
        key: const ValueKey('summary-strip-expense'),
        label: l10n.homePeriodExpense,
        money: expenseMoney,
        tone: AmountTone.expense,
        language: language,
        stacked: stacked,
      ),
      _Cell(
        key: const ValueKey('summary-strip-remaining'),
        label: l10n.bookRemaining,
        money: remainingMoney,
        tone: AmountTone.neutral,
        language: language,
        stacked: stacked,
      ),
    ];
    final band = Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: SummaryStripTokens.minHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.spaceSm,
              horizontal: AppSpacing.spaceMd,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (matchCount != null) ...[
                  Wrap(
                    spacing: AppSpacing.spaceSm,
                    runSpacing: AppSpacing.space2xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l10n.bookResultsTitle,
                        style: AppTypography.labelLg.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      Text(
                        l10n.bookFilterMatchCount(matchCount),
                        style: AppTypography.bodySm.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.spaceXs),
                ],
                if (stacked)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: cells,
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (index, cell) in cells.indexed) ...[
                        if (index > 0)
                          const SizedBox(width: AppSpacing.spaceSm),
                        // Room by the length of the figure, so a long one
                        // does not shrink next to a short one.
                        Expanded(flex: cell.weight, child: cell),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        band,
        if (showScope) ScopeNote(adjustmentsExcluded: adjustmentsExcluded),
      ],
    );
  }
}

/// One cell of the strip: its label and its figure, side by side when
/// [stacked].
class _Cell extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.money,
    required this.tone,
    required this.language,
    required this.stacked,
  });

  final String label;
  final Money money;
  final AmountTone tone;
  final AppLanguage language;
  final bool stacked;

  /// The share of the row this cell asks for.
  int get weight => formatMoney(
    Money(money.minor.abs(), money.currency),
    language,
  ).length.clamp(4, 24);

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final labelText = Text(
      label,
      style: AppTypography.labelMd.copyWith(color: colors.onSurfaceVariant),
    );
    final figure = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: stacked
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: MoneyText(
        money,
        language: language,
        tone: tone,
        style: AppTypography.currencyBody.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    if (stacked) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.space2xs),
        child: Row(
          children: [
            Expanded(child: labelText),
            const SizedBox(width: AppSpacing.spaceSm),
            Flexible(child: figure),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [labelText, figure],
    );
  }
}
