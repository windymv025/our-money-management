import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/start_end_layout.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The heading of [day] in [language]: "Thứ Tư, 25/11/2026", with "·
/// Hôm nay" when it is [today].
String dayHeadingText(
  AppLocalizations l10n,
  AppLanguage language,
  CalendarDay day, {
  required CalendarDay today,
}) {
  final text = l10n.bookDayHeading(
    l10n.bookWeekday('${day.weekday}'),
    formatDay(day.year, day.month, day.day, language),
  );
  return day == today ? l10n.bookDayToday(text) : text;
}

/// The full date of [day] for a screen reader: "Thứ Bảy, 28/11/2026", with
/// ", hôm nay" when it is [today].
String daySpokenHeading(
  AppLocalizations l10n,
  AppLanguage language,
  CalendarDay day, {
  required CalendarDay today,
}) {
  final text = l10n.bookDayHeading(
    l10n.bookWeekday('${day.weekday}'),
    formatDay(day.year, day.month, day.day, language),
  );
  return day == today ? l10n.bookDaySpokenToday(text) : text;
}

/// "11.2026": the month and year of [day], next to the day number.
String dayMonthYearText(CalendarDay day) =>
    '${day.month.toString().padLeft(2, '0')}.${day.year}';

/// DESIGN `day-group-header`: one row, at least 48 tall. At the start the
/// big day number, the weekday chip (Sunday `error-container`, Saturday
/// `primary-fixed`, other days neutral) and "11.2026", then "Hôm nay" for
/// today (the day number turns `primary`); with [onRecord] an `add_circle`
/// icon ends that side. At the end the totals of the day in a fixed order,
/// income then expense, each signed even at 0 (`+0 ₫`), so they keep their
/// place and line up with the amounts of the rows below. On a narrow window
/// or with large text the totals go under the start side, still against
/// the end edge.
///
/// With [onRecord] (a member who may record) the whole heading is a button
/// that records a transaction on [day]; otherwise it is only a heading.
/// Screen readers get the day in full, then the totals; the chip, the
/// month and the icon are not read apart.
///
/// With [account] (money account details, S26 and S27) the totals are what
/// came in and went out of that account, and a [closingBalance] adds "Số dư
/// cuối ngày: X" under the heading.
class DayGroupHeader extends StatefulWidget {
  /// Creates the heading of [day].
  const new({
    super.key,
    required this.day,
    required this.today,
    required this.income,
    required this.expense,
    required this.currency,
    required this.language,
    this.account = false,
    this.closingBalance,
    this.onRecord,
  });

  /// The day.
  final CalendarDay day;

  /// Today, on the device's calendar.
  final CalendarDay today;

  /// The income of the day, in minor units of [currency].
  final int income;

  /// The expense of the day, in minor units of [currency].
  final int expense;

  /// The currency of the amounts.
  final String currency;

  /// The language of the day and the amounts.
  final AppLanguage language;

  /// Whether this is the heading of money account details (the totals are
  /// "Tiền vào" and "Tiền ra" of the account).
  final bool account;

  /// The balance at the end of the day, in minor units of [currency], shown
  /// under the heading; `null` for none.
  final int? closingBalance;

  /// Records a transaction on [day]; called with the focus node of this
  /// heading, to give the focus back when the form closes. `null` for a
  /// member who may not record: the heading is then not a button.
  final void Function(FocusNode returnFocus)? onRecord;

  @override
  State<DayGroupHeader> createState() => _DayGroupHeaderState();
}

class _DayGroupHeaderState extends State<DayGroupHeader> {
  final FocusNode _focus = FocusNode(debugLabel: 'day-heading');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final header = widget;
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final day = header.day;
    final language = header.language;
    final isToday = day == header.today;
    final incomeMoney = Money(header.income, header.currency);
    final expenseMoney = Money(header.expense, header.currency);
    final closing = header.closingBalance;
    final onRecord = header.onRecord;
    final spoken = _spoken(l10n, incomeMoney, expenseMoney);
    final totalStyle = AppTypography.labelMd.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final content = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: DayGroupHeaderTokens.minHeight,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.spaceSm,
          horizontal: AppSpacing.spaceMd,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            StartEndLayout(
              gap: AppSpacing.spaceSm,
              runGap: AppSpacing.spaceXs,
              start: Wrap(
                spacing: AppSpacing.spaceSm,
                runSpacing: AppSpacing.spaceXs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${day.day}',
                    key: const ValueKey('day-heading-number'),
                    style: AppTypography.headlineLg.copyWith(
                      color: isToday ? colors.primary : colors.onSurface,
                    ),
                  ),
                  _WeekdayChip(
                    day: day,
                    label: l10n.bookWeekdayShort('${day.weekday}'),
                  ),
                  Text(
                    dayMonthYearText(day),
                    style: AppTypography.bodySm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  if (isToday)
                    Text(
                      l10n.bookDayTodayLabel,
                      style: AppTypography.labelMd.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  if (onRecord != null)
                    Icon(
                      Symbols.add_circle_rounded,
                      key: const ValueKey('day-heading-add'),
                      size: DayGroupHeaderTokens.addIconSize,
                      color: colors.primary,
                    ),
                ],
              ),
              end: Wrap(
                alignment: WrapAlignment.end,
                spacing: AppSpacing.spaceSmMd,
                runSpacing: AppSpacing.space2xs,
                children: [
                  Text(
                    _signed(incomeMoney, AmountTone.income),
                    key: const ValueKey('day-heading-income'),
                    style: totalStyle.copyWith(
                      color: _color(colors, incomeMoney, AmountTone.income),
                    ),
                  ),
                  Text(
                    _signed(expenseMoney, AmountTone.expense),
                    key: const ValueKey('day-heading-expense'),
                    style: totalStyle.copyWith(
                      color: _color(colors, expenseMoney, AmountTone.expense),
                    ),
                  ),
                ],
              ),
            ),
            if (closing != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.space2xs),
                child: Text(
                  l10n.accountDetailDayClosing(
                    formatSignedMoney(
                      Money(closing, header.currency),
                      AmountTone.neutral,
                      language,
                    ),
                  ),
                  key: ValueKey('account-detail-day-closing-${day.iso}'),
                  style: AppTypography.bodySm.copyWith(
                    // A negative balance is always in `expense-text`.
                    color: closing < 0
                        ? colors.expenseText
                        : colors.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (onRecord == null) {
      return Semantics(
        container: true,
        header: true,
        label: spoken,
        excludeSemantics: true,
        child: content,
      );
    }
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    void record() => onRecord(_focus);
    return Semantics(
      container: true,
      header: true,
      button: true,
      label: spoken,
      excludeSemantics: true,
      onTap: record,
      onTapHint: l10n.bookDayRecordAction(
        formatDay(day.year, day.month, day.day, language),
      ),
      child: FocusRing(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            focusNode: _focus,
            onTap: record,
            borderRadius: radius,
            focusColor: Colors.transparent,
            hoverColor: dayGroupHeaderStateBackground(context),
            highlightColor: dayGroupHeaderStateBackground(context),
            splashFactory: NoSplash.splashFactory,
            child: content,
          ),
        ),
      ),
    );
  }

  /// The heading as one sentence for a screen reader: the day in full, then
  /// the totals (and the closing balance of an account).
  String _spoken(AppLocalizations l10n, Money income, Money expense) {
    final header = widget;
    final language = header.language;
    final heading = daySpokenHeading(
      l10n,
      language,
      header.day,
      today: header.today,
    );
    final inflow = spokenMoney(l10n, language, income);
    final outflow = spokenMoney(l10n, language, expense);
    if (!header.account) {
      return '$heading. ${l10n.bookDayTotalsSpoken(inflow, outflow)}';
    }
    final closing = header.closingBalance;
    return closing == null
        ? l10n.accountDetailRowSpokenNoBalance(heading, inflow, outflow)
        : l10n.accountDetailRowSpoken(
            heading,
            inflow,
            outflow,
            spokenMoney(l10n, language, Money(closing, header.currency)),
          );
  }

  /// The colour of [money]: by its sign ([moneyColor]), and at 0 the
  /// colour of [tone].
  Color _color(AppColors colors, Money money, AmountTone tone) =>
      money.minor == 0
      ? (tone == AmountTone.income ? colors.incomeText : colors.expenseText)
      : moneyColor(colors, money, tone, neutral: colors.onSurface);

  /// [money] with its sign, `+` (income) or `−` (expense) even at 0.
  String _signed(Money money, AmountTone tone) {
    final language = widget.language;
    if (money.minor != 0) return formatSignedMoney(money, tone, language);
    final zero = formatSignedMoney(money, AmountTone.neutral, language);
    return tone == AmountTone.income ? '+$zero' : '$minusSign$zero';
  }
}

/// The weekday chip of a day heading: Sunday in `error-container`, Saturday
/// in `primary-fixed` (so it follows the colour theme), other days neutral.
class _WeekdayChip extends StatelessWidget {
  const new({required this.day, required this.label});

  final CalendarDay day;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (background, foreground) = switch (day.weekday) {
      DateTime.sunday => (colors.errorContainer, colors.onErrorContainer),
      DateTime.saturday => (colors.primaryFixed, colors.onPrimaryFixedVariant),
      _ => (colors.surfaceContainerHighest, colors.onSurfaceVariant),
    };
    return DecoratedBox(
      key: ValueKey('day-heading-chip-${day.iso}'),
      decoration: BoxDecoration(
        color: background,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.sm)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.space2xs,
          horizontal: AppSpacing.spaceXs,
        ),
        child: Text(
          label,
          style: AppTypography.labelSm.copyWith(color: foreground),
        ),
      ),
    );
  }
}
