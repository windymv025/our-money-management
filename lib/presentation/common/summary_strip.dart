import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/categories/category.dart';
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
import 'package:our_money/presentation/theme/focus_ring.dart';

/// DESIGN `summary-strip`: the totals of a range in one white card
/// (`surface-container-lowest`, `rounded.lg`), at least
/// [SummaryStripTokens.minHeight] tall:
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
/// With a [selectedKind] the Thu and Chi cells are two buttons that choose
/// the kind ([onSelectKind], keyed `<kindKeyPrefix>-income|expense`): the
/// selected one has a [SummaryStripTokens.selectableIndicatorHeight] bar of
/// `primary` under it and is read "Chi, đã chọn"; Còn lại cannot be chosen.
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
    this.matchAction,
    this.showScope = true,
    this.adjustmentsExcluded = false,
    this.selectedKind,
    this.onSelectKind,
    this.kindKeyPrefix = 'summary-strip-kind',
    this.closingBalance,
    this.account = false,
    this.showRemaining = true,
    this.flat = false,
  });

  /// The balance at the end of the range, in minor units of [currency]: the
  /// last cell is then "Số dư cuối kỳ", `income-text` when it is 0 or more
  /// and `expense-text` below 0, in place of "Còn lại".
  final int? closingBalance;

  /// Whether the figures are what came in and went out of an account ("Tiền
  /// vào", "Tiền ra").
  final bool account;

  /// Whether "Còn lại" shows when there is no [closingBalance].
  final bool showRemaining;

  /// Whether the strip has no card of its own: it is part of a header.
  final bool flat;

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

  /// A button after the "N Giao dịch khớp" line, such as "Chọn tất cả kết
  /// quả" (Story 11.2); only with a [matchCount].
  final Widget? matchAction;

  /// Whether the [ScopeNote] shows under the strip.
  final bool showScope;

  /// Whether adjustment transactions are left out of the figures.
  final bool adjustmentsExcluded;

  /// The kind the Thu and Chi cells show as chosen, or `null` when the cells
  /// are only figures.
  final CategoryKind? selectedKind;

  /// Called with the kind of the cell the user taps; used with
  /// [selectedKind].
  final ValueChanged<CategoryKind>? onSelectKind;

  /// The key prefix of the two selectable cells.
  final String kindKeyPrefix;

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
    final closing = closingBalance;
    final closingMoney = closing == null ? null : Money(closing, currency);
    final incomeLabel = account
        ? l10n.accountDetailInflow
        : l10n.homePeriodIncome;
    final expenseLabel = account
        ? l10n.accountDetailOutflow
        : l10n.homePeriodExpense;
    final spoken = closingMoney != null || !showRemaining
        ? [
            '$incomeLabel ${speak(incomeMoney)}',
            '$expenseLabel ${speak(expenseMoney)}',
            if (closingMoney != null)
              '${l10n.accountDetailClosingBalance} ${speak(closingMoney)}',
          ].join(', ')
        : matchCount != null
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
    final selectedKind = this.selectedKind;
    final onSelectKind = this.onSelectKind;
    final selectable = selectedKind != null && onSelectKind != null;
    final cells = [
      _Cell(
        key: const ValueKey('summary-strip-income'),
        label: incomeLabel,
        money: incomeMoney,
        tone: AmountTone.income,
        language: language,
        stacked: stacked,
        choice: selectable
            ? _Choice(
                key: ValueKey('$kindKeyPrefix-income'),
                selected: selectedKind == CategoryKind.income,
                spoken: _spokenChoice(
                  l10n,
                  l10n.homePeriodIncome,
                  speak(incomeMoney),
                  selectedKind == CategoryKind.income,
                ),
                onTap: () => onSelectKind(CategoryKind.income),
              )
            : null,
      ),
      _Cell(
        key: const ValueKey('summary-strip-expense'),
        label: expenseLabel,
        money: expenseMoney,
        tone: AmountTone.expense,
        language: language,
        stacked: stacked,
        choice: selectable
            ? _Choice(
                key: ValueKey('$kindKeyPrefix-expense'),
                selected: selectedKind == CategoryKind.expense,
                spoken: _spokenChoice(
                  l10n,
                  l10n.homePeriodExpense,
                  speak(expenseMoney),
                  selectedKind == CategoryKind.expense,
                ),
                onTap: () => onSelectKind(CategoryKind.expense),
              )
            : null,
      ),
      if (closingMoney != null)
        _Cell(
          key: const ValueKey('summary-strip-closing'),
          label: l10n.accountDetailClosingBalance,
          money: closingMoney,
          tone: AmountTone.neutral,
          color: closingMoney.minor < 0
              ? colors.expenseText
              : colors.incomeText,
          language: language,
          stacked: stacked,
        )
      else if (showRemaining)
        _Cell(
          key: const ValueKey('summary-strip-remaining'),
          label: l10n.bookRemaining,
          money: remainingMoney,
          tone: AmountTone.neutral,
          language: language,
          stacked: stacked,
          plainSpoken: selectable
              ? '${l10n.bookRemaining} ${speak(remainingMoney)}'
              : null,
        ),
    ];
    final body = DecoratedBox(
      decoration: flat
          ? const BoxDecoration()
          : BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadius.lg),
              ),
              border: Border.all(color: colors.outlineVariant),
              boxShadow: context.appElevation.level1,
            ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: SummaryStripTokens.minHeight,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: flat ? AppSpacing.spaceXs : AppSpacing.spaceSm,
            horizontal: flat ? 0 : AppSpacing.spaceMd,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (matchCount != null) ...[
                _ResultsLine(
                  title: Text(
                    l10n.bookResultsTitle,
                    style: AppTypography.labelLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                  count: Text(
                    l10n.bookFilterMatchCount(matchCount),
                    style: AppTypography.bodySm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  action: matchAction,
                  oneLine: !stacked,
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
                      if (index > 0) const SizedBox(width: AppSpacing.spaceSm),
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
    );
    // Selectable cells speak for themselves; otherwise the band is one group.
    final band = selectable
        ? body
        : Semantics(
            container: true,
            label: spoken,
            excludeSemantics: true,
            child: body,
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
    this.choice,
    this.plainSpoken,
    this.color,
  });

  /// The colour of a figure that is not coloured by its [tone].
  final Color? color;

  final String label;
  final Money money;
  final AmountTone tone;
  final AppLanguage language;
  final bool stacked;

  /// How the cell is chosen, or `null` when it is only a figure.
  final _Choice? choice;

  /// What screen readers read for a cell that is not chosen, when the strip
  /// is not read as one group; `null` otherwise.
  final String? plainSpoken;

  /// The share of the row this cell asks for.
  int get weight => math
      .max(
        formatMoney(Money(money.minor.abs(), money.currency), language).length,
        // A label keeps to one line; its letters are smaller than the figure's.
        label.length * 3 ~/ 4,
      )
      .clamp(4, 24);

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
          color: color ?? colors.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final Widget content = stacked
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.space2xs),
            child: Row(
              children: [
                Expanded(child: labelText),
                const SizedBox(width: AppSpacing.spaceSm),
                Flexible(child: figure),
              ],
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [labelText, figure],
          );
    final choice = this.choice;
    if (choice == null) {
      final spoken = plainSpoken;
      return spoken == null
          ? content
          : Semantics(
              container: true,
              label: spoken,
              excludeSemantics: true,
              child: content,
            );
    }
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Semantics(
      key: choice.key,
      button: true,
      selected: choice.selected,
      label: choice.spoken,
      excludeSemantics: true,
      onTap: choice.onTap,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          onTap: choice.onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                content,
                DecoratedBox(
                  key: ValueKey('${choice.key.value}-indicator'),
                  decoration: BoxDecoration(
                    color: choice.selected
                        ? colors.primary
                        : Colors.transparent,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppRadius.full),
                    ),
                  ),
                  child: const SizedBox(
                    height: SummaryStripTokens.selectableIndicatorHeight,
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

/// How a selectable cell of the strip is chosen.
class _Choice {
  const new({
    required this.key,
    required this.selected,
    required this.spoken,
    required this.onTap,
  });

  final ValueKey<String> key;
  final bool selected;
  final String spoken;
  final VoidCallback onTap;
}

String _spokenChoice(
  AppLocalizations l10n,
  String label,
  String money,
  bool selected,
) => '${selected ? l10n.summaryStripKindSelected(label) : label} $money';

/// The line above the figures of a search: "Kết quả", "N Giao dịch khớp" and,
/// when there is one, an action at the end. It stays one line tall, so the
/// action does not push the figures down.
class _ResultsLine extends StatelessWidget {
  const new({
    required this.title,
    required this.count,
    required this.oneLine,
    this.action,
  });

  final Widget title;
  final Widget count;
  final Widget? action;

  /// Whether the text is small enough to keep the line on one row; at large
  /// text sizes the parts wrap.
  final bool oneLine;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    if (action == null || !oneLine) {
      return Wrap(
        spacing: AppSpacing.spaceSm,
        runSpacing: AppSpacing.space2xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [title, count, ?action],
      );
    }
    // Each part shrinks before it wraps: the line stays one row tall.
    return Row(
      children: [
        title,
        const SizedBox(width: AppSpacing.spaceSm),
        Flexible(
          child: FittedBox(fit: BoxFit.scaleDown, child: count),
        ),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.spaceSm,
              ),
              child: FittedBox(fit: BoxFit.scaleDown, child: action),
            ),
          ),
        ),
      ],
    );
  }
}
