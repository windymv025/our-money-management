import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/reports/range_totals.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Minimum height of a `period-row` (DESIGN).
const double periodRowMinHeight = 56;

/// Above this text scale the three columns of a `period-row` stack, one
/// line each (UX-DR359).
const double periodRowStackedTextScale = 1.3;

/// [range] as a screen reader says it: "16 đến 22 tháng 11" within a
/// month, "30 tháng 11 đến 4 tháng 12" over two ("November 16 to 22",
/// "November 30 to December 4"); a single day is that day alone.
String bookRangeSpokenText(AppLocalizations l10n, DayRange range) {
  final first = range.first;
  final last = range.last;
  if (first == last) {
    return l10n.bookCalendarDate('${first.day}', '${first.month}');
  }
  if (first.year == last.year && first.month == last.month) {
    return l10n.bookSpokenRangeSameMonth(
      '${first.day}',
      '${last.day}',
      '${first.month}',
    );
  }
  return l10n.bookSpokenRange(
    l10n.bookCalendarDate('${first.day}', '${first.month}'),
    l10n.bookCalendarDate('${last.day}', '${last.month}'),
  );
}

/// What a screen reader says for the row [totals] of a week ([isPeriod]
/// false) or a period: "Tuần 16 đến 22 tháng 11: Thu 5.000.000 đồng, Chi
/// 392.000 đồng, Còn lại 4.608.000 đồng" (a negative amount says "âm").
String periodRowSpoken(
  AppLocalizations l10n,
  AppLanguage language,
  RangeTotals totals, {
  required bool isPeriod,
  required String currency,
}) => l10n.bookPeriodRowSpoken(
  isPeriod ? 'period' : 'week',
  bookRangeSpokenText(l10n, totals.range),
  spokenMoney(l10n, language, Money(totals.income, currency)),
  spokenMoney(l10n, language, Money(totals.expense, currency)),
  spokenMoney(l10n, language, Money(totals.remaining, currency)),
);

/// The book's "Tuần" and "Tháng" views (UX-DR57, UX-DR207, UX-DR298,
/// UX-DR307, UX-DR359): under [header] (the switcher, the period selector
/// and the Period card, whose totals stay those of the whole range), a
/// [PeriodRow] per part of the range of [view], newest first, built
/// lazily ([rangeTotals]):
///
/// - "Tuần" ([BookViewMode.week]): the weeks of the range, from the
///   household's first day of the week, the first and the last cut at the
///   ends of the range ([weeksIn]).
/// - "Tháng" ([BookViewMode.month]): the 12 periods of the year shown
///   ([periodsIn]).
///
/// Parts that start after today and have no transaction are left out; an
/// empty part up to today shows 0. A tap on a row, or a double tap with a
/// screen reader, opens the day list of exactly that part
/// ([BookSelection.openRange]).
class BookPeriodRows extends ConsumerWidget {
  /// Creates the rows of [view] under [header], keeping [padding] clear of
  /// the bars.
  const new({
    super.key,
    required this.view,
    required this.header,
    this.padding = EdgeInsets.zero,
  });

  /// The book shown, on [BookViewMode.week] or [BookViewMode.month].
  final BookView view;

  /// What the rows scroll under.
  final Widget header;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider);
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final isPeriod = view.mode == BookViewMode.month;
    final rows = rangeTotals(
      isPeriod
          ? periodsIn(view.range, startDay: view.periodStartDay)
          : weeksIn(view.range, weekStartDay: view.weekStartDay),
      view.days,
      today: view.today,
    );
    void open(DayRange range) =>
        ref.read(bookSelectionProvider.notifier).openRange(range);
    // A new range or view: a new scroll view, at its top.
    return KeyedSubtree(
      key: ValueKey((view.mode, view.range)),
      child: CustomScrollView(
        key: ValueKey(isPeriod ? 'book-month-rows' : 'book-week-rows'),
        slivers: [
          SliverPadding(
            padding: padding.copyWith(bottom: AppSpacing.spaceMd),
            sliver: SliverToBoxAdapter(child: header),
          ),
          SliverPadding(
            padding: padding.copyWith(top: 0),
            sliver: SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
                child: PeriodRow(
                  key: ValueKey(
                    'book-period-row-${rows[index].range.first.iso}',
                  ),
                  totals: rows[index],
                  isPeriod: isPeriod,
                  currency: view.currency,
                  language: language,
                  stacked: scale > periodRowStackedTextScale,
                  onOpen: open,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// DESIGN `period-row`: the range of [totals] ("16/11/2026 – 22/11/2026"),
/// then three columns Thu / Chi / Còn lại, each a label and its amount
/// with its sign and colour, shrunk to fit; [stacked] (large text), one
/// line each, "label amount", not shrunk. One item for screen readers
/// ([periodRowSpoken]); a tap calls [onOpen] with its range.
class PeriodRow extends StatelessWidget {
  /// Creates the row of [totals].
  const new({
    super.key,
    required this.totals,
    required this.isPeriod,
    required this.currency,
    required this.language,
    required this.onOpen,
    this.stacked = false,
  });

  /// The totals of the row.
  final RangeTotals totals;

  /// Whether the row is a period (Kỳ), otherwise a week.
  final bool isPeriod;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The language of the amounts.
  final AppLanguage language;

  /// Whether the columns stack, one line each (large text).
  final bool stacked;

  /// Opens the day list of a range.
  final ValueChanged<DayRange> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    final figures = [
      (l10n.homePeriodIncome, totals.income, AmountTone.income),
      (l10n.homePeriodExpense, totals.expense, AmountTone.expense),
      (l10n.bookRemaining, totals.remaining, AmountTone.neutral),
    ];
    final labelStyle = AppTypography.labelMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    TextStyle figureStyle(Money money, AmountTone tone) =>
        AppTypography.labelLg.copyWith(
          color: moneyColor(colors, money, tone, neutral: colors.onSurface),
          fontFeatures: const [FontFeature.tabularFigures()],
        );
    return Semantics(
      container: true,
      button: true,
      label: periodRowSpoken(
        l10n,
        language,
        totals,
        isPeriod: isPeriod,
        currency: currency,
      ),
      excludeSemantics: true,
      onTap: () => onOpen(totals.range),
      onTapHint: l10n.bookPeriodRowOpen,
      child: Material(
        color: colors.surfaceContainerLowest,
        borderRadius: radius,
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () => onOpen(totals.range),
            child: Container(
              constraints: const BoxConstraints(minHeight: periodRowMinHeight),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceMd,
                vertical: AppSpacing.spaceSm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    bookRangeText(l10n, language, totals.range),
                    style: AppTypography.labelLg.copyWith(
                      color: colors.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spaceXs),
                  if (stacked)
                    for (final (label, minor, tone) in figures)
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: '$label ', style: labelStyle),
                            TextSpan(
                              text: formatSignedMoney(
                                Money(minor, currency),
                                tone,
                                language,
                              ),
                              style: figureStyle(Money(minor, currency), tone),
                            ),
                          ],
                        ),
                      )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (index, (label, minor, tone))
                            in figures.indexed) ...[
                          if (index > 0)
                            const SizedBox(width: AppSpacing.spaceSm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  label,
                                  textAlign: TextAlign.end,
                                  style: labelStyle,
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: Text(
                                    formatSignedMoney(
                                      Money(minor, currency),
                                      tone,
                                      language,
                                    ),
                                    maxLines: 1,
                                    softWrap: false,
                                    style: figureStyle(
                                      Money(minor, currency),
                                      tone,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
