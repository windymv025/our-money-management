import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the dot in front of a day heading (DESIGN `day-group-header`
/// marker).
const double dayGroupMarkerSize = 8;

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

/// DESIGN `day-group-header`: a `primary` dot and the day ("Thứ Tư,
/// 25/11/2026 · Hôm nay", `label-lg`, a heading), then on the right the
/// totals of the day in a fixed order, income then expense, each signed
/// even at 0 (`+0 ₫`) so they keep their place (`label-md`, `income-text`
/// and `expense-text`). Screen readers read the totals as "Thu …, Chi …".
/// On a narrow window or with large text the totals go under the day.
class DayGroupHeader extends StatelessWidget {
  /// Creates the heading of [day].
  const new({
    super.key,
    required this.day,
    required this.today,
    required this.income,
    required this.expense,
    required this.currency,
    required this.language,
  });

  /// The day.
  final CalendarDay day;

  /// Today, on the device's calendar.
  final CalendarDay today;

  /// The income of the day, in minor units of [currency].
  final int income;

  /// The expense of the day, in minor units of [currency].
  final int expense;

  /// The household's main currency.
  final String currency;

  /// The language of the day and the amounts.
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final incomeMoney = Money(income, currency);
    final expenseMoney = Money(expense, currency);
    final totalStyle = AppTypography.labelMd.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.spaceSm,
      runSpacing: AppSpacing.spaceXs,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Container(
                width: dayGroupMarkerSize,
                height: dayGroupMarkerSize,
                decoration: BoxDecoration(
                  color: colors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  dayHeadingText(l10n, language, day, today: today),
                  style: AppTypography.labelLg.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
        Semantics(
          container: true,
          label: l10n.bookDayTotalsSpoken(
            spokenMoney(l10n, language, incomeMoney),
            spokenMoney(l10n, language, expenseMoney),
          ),
          excludeSemantics: true,
          child: Wrap(
            spacing: AppSpacing.spaceSmMd,
            children: [
              Text(
                _signed(incomeMoney, AmountTone.income),
                style: totalStyle.copyWith(
                  color: _color(colors, incomeMoney, AmountTone.income),
                ),
              ),
              Text(
                _signed(expenseMoney, AmountTone.expense),
                style: totalStyle.copyWith(
                  color: _color(colors, expenseMoney, AmountTone.expense),
                ),
              ),
            ],
          ),
        ),
      ],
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
    if (money.minor != 0) return formatSignedMoney(money, tone, language);
    final zero = formatSignedMoney(money, AmountTone.neutral, language);
    return tone == AmountTone.income ? '+$zero' : '$minusSign$zero';
  }
}
