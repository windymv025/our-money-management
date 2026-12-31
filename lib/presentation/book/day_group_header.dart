import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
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

/// DESIGN `day-group-header`: the band of one day, tinted with the colour
/// theme between two hairlines, so it stands apart from the rows. At the
/// start a solid `primary` tile with the day number, then the weekday ("Thứ
/// 6", with "Hôm nay" for today and "11/2026" when [showMonth]) and, with a
/// [closingBalance], the balance at the end of that day: only the number,
/// `income-text` when it is 0 or more and `expense-text` below 0. At the end
/// the totals of the day, income then expense; one that is 0 is left out.
///
/// On compact and medium windows the balance is under the weekday and the
/// expense under the income; [wide] (the table of an expanded window) puts
/// them side by side. With large text the totals go under the start side,
/// against the end edge.
///
/// With [onRecord] (a member who may record) the whole band is a button that
/// records a transaction on [day]; otherwise it is only a heading. Screen
/// readers get the day in full, both totals (also at 0) and "Số dư cuối
/// ngày".
///
/// With [account] (money account details, S26 and S27) the totals are read as
/// what came in and went out of that account.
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
    this.wide = false,
    this.showMonth = false,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.spaceMd),
    this.tileGap = AppSpacing.spaceSmMd,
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

  /// Whether the parts are side by side on one line (the table).
  final bool wide;

  /// Whether the month shows after the weekday: a list with days of more
  /// than one month.
  final bool showMonth;

  /// The space at the sides of the band.
  final EdgeInsets padding;

  /// The space between the tile and the weekday.
  final double tileGap;

  /// The balance at the end of the day, in minor units of [currency]; `null`
  /// for none.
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
    const tabular = [FontFeature.tabularFigures()];
    final figureStyle = AppTypography.currencyBody.copyWith(
      fontWeight: FontWeight.w700,
      fontFeatures: tabular,
    );
    final weekday = Text(
      [
        l10n.bookWeekdayNumber('${day.weekday}'),
        if (header.showMonth) '${day.month}/${day.year}',
        if (isToday) l10n.bookDayTodayLabel,
      ].join(' · '),
      key: const ValueKey('day-heading-weekday'),
      style: AppTypography.labelLg.copyWith(color: colors.onSurface),
    );
    final balance = closing == null
        ? null
        : Text(
            formatSignedMoney(
              Money(closing, header.currency),
              AmountTone.neutral,
              language,
            ),
            key: ValueKey('account-detail-day-closing-${day.iso}'),
            style: figureStyle.copyWith(
              color: closing < 0 ? colors.expenseText : colors.incomeText,
            ),
          );
    final totals = [
      if (header.income != 0)
        Text(
          formatSignedMoney(incomeMoney, AmountTone.income, language),
          key: const ValueKey('day-heading-income'),
          style: figureStyle.copyWith(
            color: _color(colors, incomeMoney, AmountTone.income),
          ),
        ),
      if (header.expense != 0)
        Text(
          formatSignedMoney(expenseMoney, AmountTone.expense, language),
          key: const ValueKey('day-heading-expense'),
          style: figureStyle.copyWith(
            color: _color(colors, expenseMoney, AmountTone.expense),
          ),
        ),
    ];
    final wide = header.wide;
    final hairline = BorderSide(color: dayBandHairline(context));
    final content = DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: hairline, bottom: hairline),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: DayGroupHeaderTokens.minHeight,
        ),
        child: Padding(
          padding: header.padding.copyWith(
            top: AppSpacing.spaceSm,
            bottom: AppSpacing.spaceSm,
          ),
          child: Row(
            children: [
              _DayTile(day: day.day),
              SizedBox(width: header.tileGap),
              Expanded(
                child: StartEndLayout(
                  gap: AppSpacing.spaceSm,
                  runGap: AppSpacing.space2xs,
                  start: wide
                      ? Wrap(
                          spacing: AppSpacing.spaceMd,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [weekday, ?balance],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [weekday, ?balance],
                        ),
                  end: wide
                      ? Wrap(
                          alignment: WrapAlignment.end,
                          spacing: AppSpacing.spaceMd,
                          children: totals,
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: totals,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final background = dayBandBackground(context);
    if (onRecord == null) {
      return Semantics(
        container: true,
        header: true,
        label: spoken,
        excludeSemantics: true,
        child: ColoredBox(color: background, child: content),
      );
    }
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
        borderRadius: BorderRadius.zero,
        child: Material(
          color: background,
          child: InkWell(
            focusNode: _focus,
            onTap: record,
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
    final closing = header.closingBalance;
    if (!header.account) {
      final totals = '$heading. ${l10n.bookDayTotalsSpoken(inflow, outflow)}';
      if (closing == null) return totals;
      final balance = Money(closing, header.currency);
      final spoken = spokenMoney(l10n, language, balance);
      return '$totals. ${l10n.accountDetailDayClosing(spoken)}';
    }
    return closing == null
        ? l10n.accountDetailRowSpokenNoBalance(heading, inflow, outflow)
        : l10n.accountDetailRowSpoken(
            heading,
            inflow,
            outflow,
            spokenMoney(l10n, language, Money(closing, header.currency)),
          );
  }

  Color _color(AppColors colors, Money money, AmountTone tone) =>
      moneyColor(colors, money, tone, neutral: colors.onSurface);
}

/// The solid tile with the day number at the start of the band.
class _DayTile extends StatelessWidget {
  const new({required this.day});

  final int day;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      key: const ValueKey('day-heading-tile'),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: const BorderRadius.all(
          Radius.circular(DayGroupHeaderTokens.tileRadius),
        ),
      ),
      child: SizedBox.square(
        dimension: DayGroupHeaderTokens.tileSize,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$day',
              key: const ValueKey('day-heading-number'),
              style: AppTypography.currencyBody.copyWith(
                color: colors.onPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
