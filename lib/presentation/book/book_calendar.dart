import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/day_note_card.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Minimum height of a `calendar-cell` (DESIGN).
const double calendarCellMinHeight = 56;

/// Width of the ring around today's cell (DESIGN `calendar-cell`
/// `todayRingWidth`).
const double calendarTodayRingWidth = 2;

/// Size of the note icon of a `calendar-cell` with a day note (Story 11.3).
const double calendarNoteIconSize = 12;

/// Above this text scale a cell shows only its expense (UX-DR358).
const double calendarExpenseOnlyTextScale = 1.3;

/// From this text scale the calendar is a list of days by week (UX-DR358).
const double calendarListTextScale = 1.75;

/// What a screen reader says for [day] of the calendar, whose totals are
/// [totals] (`null` for a day without transactions that show): "Thứ Ba, 24
/// tháng 11: Thu 5.000.000 đồng, Chi 392.000 đồng" (both amounts, even at
/// 0), "Thứ Tư, 25 tháng 11, không có Giao dịch", with ", hôm nay" when it
/// is [today]; with `hasNote` (Story 11.3) ", có ghi chú" too.
String calendarDaySpoken(
  AppLocalizations l10n,
  AppLanguage language,
  CalendarDay day, {
  required BookDay? totals,
  required CalendarDay today,
  required String currency,
  bool hasNote = false,
}) {
  final date = l10n.bookDayHeading(
    l10n.bookWeekday('${day.weekday}'),
    l10n.bookCalendarDate('${day.day}', '${day.month}'),
  );
  final label = totals == null
      ? l10n.bookCalendarDayEmptySpoken(date)
      : l10n.bookCalendarDaySpoken(
          date,
          l10n.bookDayTotalsSpoken(
            spokenMoney(l10n, language, Money(totals.income, currency)),
            spokenMoney(l10n, language, Money(totals.expense, currency)),
          ),
        );
  final spoken = hasNote ? l10n.dayNoteCalendarSpoken(label) : label;
  return day == today ? l10n.bookCalendarTodaySpoken(spoken) : spoken;
}

/// The book's "Lịch" view (UX-DR207, UX-DR298, UX-DR307, UX-DR358): under
/// [header] (the switcher, the period selector and the Period card), the
/// range of [view] as a calendar, weeks from the household's first day of
/// the week ([calendarWeeks]), built lazily (a year has about 53 weeks).
///
/// - A heading row of the short day names, then one row per week of
///   `calendar-cell`s. A cell of the range has its day number, the income
///   of the day ("+…", `income-text`) on line 1 and its expense ("−…",
///   `expense-text`) on line 2, numbers without a currency symbol, only
///   when not 0, shrunk to fit, on `surface-container-lowest`; today has a
///   2 px `primary` ring. A cell outside the range has its day number in
///   `on-surface-variant` only, no background, no tap, nothing read.
/// - Each cell of the range is one item for screen readers, empty or not
///   ([calendarDaySpoken]), and takes the focus; a tap opens the day list
///   at that day ([BookSelection.openDay]).
/// - Text above [calendarExpenseOnlyTextScale]: the cells show the expense
///   only. From [calendarListTextScale]: a list by week instead, a heading
///   per week (its days in the range) and a row per day of the range with
///   income, expense and what remains, read and tapped as the cells.
class BookCalendar extends ConsumerWidget {
  /// Creates the calendar of [view] under [header], keeping [padding]
  /// clear of the bars.
  const new({
    super.key,
    required this.view,
    required this.header,
    this.padding = EdgeInsets.zero,
  });

  /// The book shown.
  final BookView view;

  /// What the calendar scrolls under.
  final Widget header;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider);
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final weeks = calendarWeeks(view.range, weekStartDay: view.weekStartDay);
    final byDay = {for (final day in view.days) day.day: day};
    void open(CalendarDay day) =>
        ref.read(bookSelectionProvider.notifier).openDay(day);
    // The days with a day note show a note icon (Story 11.3), and a member
    // who may record gets a menu with "Thêm ghi chú" on a long press.
    final noteDays = <CalendarDay>{
      for (final note in view.dayNotes) ?CalendarDay.tryParse(note.occurredOn),
    };
    void menu(CalendarDay day) =>
        unawaited(_openDayMenu(context, language, day));
    final onMenu = canWriteDayNotes(ref) ? menu : null;
    final asList = scale >= calendarListTextScale;
    // A new range: a new scroll view, at its top.
    return KeyedSubtree(
      key: ValueKey(view.range),
      child: CustomScrollView(
        key: ValueKey(asList ? 'book-calendar-list' : 'book-calendar'),
        slivers: [
          SliverPadding(
            padding: padding.copyWith(bottom: AppSpacing.spaceMd),
            sliver: SliverToBoxAdapter(child: header),
          ),
          if (!asList)
            SliverPadding(
              padding: padding.copyWith(top: 0, bottom: AppSpacing.spaceXs),
              sliver: SliverToBoxAdapter(
                child: _WeekdayRow(firstDay: weeks.first.first),
              ),
            ),
          SliverPadding(
            padding: padding.copyWith(top: 0),
            sliver: SliverList.builder(
              itemCount: weeks.length,
              itemBuilder: (context, index) => asList
                  ? _ListWeek(
                      week: weeks[index],
                      view: view,
                      byDay: byDay,
                      noteDays: noteDays,
                      language: language,
                      onOpen: open,
                      onMenu: onMenu,
                    )
                  : _GridWeek(
                      week: weeks[index],
                      view: view,
                      byDay: byDay,
                      noteDays: noteDays,
                      language: language,
                      expenseOnly: scale > calendarExpenseOnlyTextScale,
                      onOpen: open,
                      onMenu: onMenu,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The menu of a day of the calendar (a long press, Story 11.3): "Thêm ghi
/// chú", which opens S15 on [day].
Future<void> _openDayMenu(
  BuildContext context,
  AppLanguage language,
  CalendarDay day,
) async {
  final l10n = AppLocalizations.of(context);
  await showAppModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    constraints: pickerSheetConstraintsOf(context),
    builder: (sheetContext) => PickerSheetFrame(
      title: l10n.dayNoteDayMenuLabel(
        formatDay(day.year, day.month, day.day, language),
      ),
      child: ListTile(
        key: const ValueKey('book-calendar-add-note'),
        leading: const Icon(Symbols.sticky_note_2_rounded),
        title: Text(l10n.dayNoteAddToDay),
        onTap: () {
          Navigator.of(sheetContext).pop();
          unawaited(context.push<void>(AppRoutes.newDayNote(day)));
        },
      ),
    ),
  );
}

/// [minor] of [currency] with the sign of [tone] and no currency symbol:
/// "+5.000.000", "−392.000" (a negative expense, a refund, "+").
String _signedNumber(
  int minor,
  String currency,
  AmountTone tone,
  AppLanguage language,
) {
  final number = formatMoneyNumber(Money(minor, currency), language);
  final plus = tone == AmountTone.income ? minor > 0 : minor < 0;
  return plus ? '+$number' : '$minusSign$number';
}

/// The short day names of a week starting on [firstDay]'s weekday; not
/// read (each cell says its day).
class _WeekdayRow extends StatelessWidget {
  const new({required this.firstDay});

  final CalendarDay firstDay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var offset = 0; offset < DateTime.daysPerWeek; offset++)
            Expanded(
              child: Text(
                l10n.bookWeekdayShort('${firstDay.addDays(offset).weekday}'),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One week of the calendar grid: 7 cells of the same height.
class _GridWeek extends StatelessWidget {
  const new({
    required this.week,
    required this.view,
    required this.byDay,
    required this.noteDays,
    required this.language,
    required this.expenseOnly,
    required this.onOpen,
    required this.onMenu,
  });

  final List<CalendarDay> week;
  final BookView view;
  final Map<CalendarDay, BookDay> byDay;
  final Set<CalendarDay> noteDays;
  final AppLanguage language;
  final bool expenseOnly;
  final ValueChanged<CalendarDay> onOpen;
  final ValueChanged<CalendarDay>? onMenu;

  // Kept: the seven day cells of a week share the height of the tallest.
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in week)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(1),
              child: view.range.contains(day)
                  ? _CalendarCell(
                      day: day,
                      totals: byDay[day],
                      hasNote: noteDays.contains(day),
                      today: view.today,
                      currency: view.currency,
                      language: language,
                      expenseOnly: expenseOnly,
                      onOpen: onOpen,
                      onMenu: onMenu,
                    )
                  : _OutsideCell(day: day),
            ),
          ),
      ],
    ),
  );
}

/// A day of a calendar week outside the range: its number dimmed, nothing
/// else, no tap, not read.
class _OutsideCell extends StatelessWidget {
  const new({required this.day});

  final CalendarDay day;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: calendarCellMinHeight),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceXs),
        child: Text(
          '${day.day}',
          textAlign: TextAlign.center,
          style: AppTypography.labelMd.copyWith(
            color: context.appColors.onSurfaceVariant,
          ),
        ),
      ),
    ),
  );
}

/// DESIGN `calendar-cell`: a day of the range.
class _CalendarCell extends StatelessWidget {
  const new({
    required this.day,
    required this.totals,
    required this.hasNote,
    required this.today,
    required this.currency,
    required this.language,
    required this.expenseOnly,
    required this.onOpen,
    required this.onMenu,
  });

  final CalendarDay day;
  final BookDay? totals;
  final bool hasNote;
  final CalendarDay today;
  final String currency;
  final AppLanguage language;
  final bool expenseOnly;
  final ValueChanged<CalendarDay> onOpen;
  final ValueChanged<CalendarDay>? onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final income = totals?.income ?? 0;
    final expense = totals?.expense ?? 0;
    return Semantics(
      key: ValueKey('book-calendar-${day.iso}'),
      container: true,
      button: true,
      label: calendarDaySpoken(
        l10n,
        language,
        day,
        totals: totals,
        today: today,
        currency: currency,
        hasNote: hasNote,
      ),
      excludeSemantics: true,
      onTap: () => onOpen(day),
      onLongPress: onMenu == null ? null : () => onMenu!(day),
      onTapHint: l10n.bookCalendarOpenDay(
        l10n.bookCalendarDate('${day.day}', '${day.month}'),
      ),
      child: Material(
        color: colors.surfaceContainerLowest,
        borderRadius: radius,
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () => onOpen(day),
            onLongPress: onMenu == null ? null : () => onMenu!(day),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: calendarCellMinHeight,
              ),
              padding: const EdgeInsets.all(AppSpacing.space2xs),
              decoration: day == today
                  ? BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color: colors.primary,
                        width: calendarTodayRingWidth,
                      ),
                    )
                  : null,
              child: Stack(
                alignment: AlignmentDirectional.topCenter,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${day.day}',
                        textAlign: TextAlign.center,
                        style: AppTypography.labelMd.copyWith(
                          color: colors.onSurface,
                          fontWeight: day == today ? FontWeight.w800 : null,
                        ),
                      ),
                      if (!expenseOnly)
                        _Figure(
                          minor: income,
                          currency: currency,
                          tone: AmountTone.income,
                          language: language,
                        ),
                      _Figure(
                        minor: expense,
                        currency: currency,
                        tone: AmountTone.expense,
                        language: language,
                      ),
                    ],
                  ),
                  if (hasNote)
                    PositionedDirectional(
                      top: 0,
                      end: 0,
                      child: Icon(
                        Symbols.sticky_note_2_rounded,
                        key: ValueKey('book-calendar-note-${day.iso}'),
                        size: calendarNoteIconSize,
                        color: colors.onSurfaceVariant,
                      ),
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

/// One line of a cell: [minor] signed, shrunk to the cell's width; kept
/// in place (empty) at 0 so income and expense keep their lines.
class _Figure extends StatelessWidget {
  const new({
    required this.minor,
    required this.currency,
    required this.tone,
    required this.language,
  });

  final int minor;
  final String currency;
  final AmountTone tone;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Visibility.maintain(
      visible: minor != 0,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          _signedNumber(minor, currency, tone, language),
          maxLines: 1,
          softWrap: false,
          style: AppTypography.labelMd.copyWith(
            color: _colorOf(colors),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Color _colorOf(AppColors colors) => moneyColor(
    colors,
    Money(minor, currency),
    tone,
    neutral: colors.onSurface,
  );
}

/// One week of the calendar as a list (large text): its heading, then a
/// row per day of the range.
class _ListWeek extends StatelessWidget {
  const new({
    required this.week,
    required this.view,
    required this.byDay,
    required this.noteDays,
    required this.language,
    required this.onOpen,
    required this.onMenu,
  });

  final List<CalendarDay> week;
  final BookView view;
  final Map<CalendarDay, BookDay> byDay;
  final Set<CalendarDay> noteDays;
  final AppLanguage language;
  final ValueChanged<CalendarDay> onOpen;
  final ValueChanged<CalendarDay>? onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final days = [
      for (final day in week)
        if (view.range.contains(day)) day,
    ];
    String format(CalendarDay day) =>
        formatDay(day.year, day.month, day.day, language);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.bookCalendarWeekHeading(
                l10n.homePeriodRange(format(days.first), format(days.last)),
              ),
              style: AppTypography.labelLg.copyWith(color: colors.onSurface),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          for (final day in days)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.spaceXs),
              child: _ListDay(
                day: day,
                totals: byDay[day],
                hasNote: noteDays.contains(day),
                today: view.today,
                currency: view.currency,
                language: language,
                onOpen: onOpen,
                onMenu: onMenu,
              ),
            ),
        ],
      ),
    );
  }
}

/// A day of the calendar as a list: the day, then Thu / Chi / Còn lại.
class _ListDay extends StatelessWidget {
  const new({
    required this.day,
    required this.totals,
    required this.hasNote,
    required this.today,
    required this.currency,
    required this.language,
    required this.onOpen,
    required this.onMenu,
  });

  final CalendarDay day;
  final BookDay? totals;
  final bool hasNote;
  final CalendarDay today;
  final String currency;
  final AppLanguage language;
  final ValueChanged<CalendarDay> onOpen;
  final ValueChanged<CalendarDay>? onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final income = Money(totals?.income ?? 0, currency);
    final expense = Money(totals?.expense ?? 0, currency);
    final remaining = Money(income.minor - expense.minor, currency);
    final labelStyle = AppTypography.labelMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    final figureStyle = AppTypography.labelMd.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    InlineSpan figure(String label, Money money, AmountTone tone) => TextSpan(
      children: [
        TextSpan(text: '$label ', style: labelStyle),
        TextSpan(
          text: formatSignedMoney(money, tone, language),
          style: figureStyle.copyWith(
            color: moneyColor(colors, money, tone, neutral: colors.onSurface),
          ),
        ),
      ],
    );
    return Semantics(
      key: ValueKey('book-calendar-${day.iso}'),
      container: true,
      button: true,
      label: calendarDaySpoken(
        l10n,
        language,
        day,
        totals: totals,
        today: today,
        currency: currency,
        hasNote: hasNote,
      ),
      excludeSemantics: true,
      onTap: () => onOpen(day),
      onLongPress: onMenu == null ? null : () => onMenu!(day),
      onTapHint: l10n.bookCalendarOpenDay(
        l10n.bookCalendarDate('${day.day}', '${day.month}'),
      ),
      child: Material(
        color: colors.surfaceContainerLowest,
        borderRadius: radius,
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () => onOpen(day),
            onLongPress: onMenu == null ? null : () => onMenu!(day),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              padding: const EdgeInsets.all(AppSpacing.spaceSm),
              decoration: day == today
                  ? BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color: colors.primary,
                        width: calendarTodayRingWidth,
                      ),
                    )
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          dayHeadingText(l10n, language, day, today: today),
                          style: AppTypography.labelLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      if (hasNote) ...[
                        const SizedBox(width: AppSpacing.spaceXs),
                        Icon(
                          Symbols.sticky_note_2_rounded,
                          key: ValueKey('book-calendar-note-${day.iso}'),
                          size: calendarNoteIconSize,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ],
                  ),
                  Wrap(
                    spacing: AppSpacing.spaceSmMd,
                    children: [
                      Text.rich(
                        figure(
                          l10n.homePeriodIncome,
                          income,
                          AmountTone.income,
                        ),
                      ),
                      Text.rich(
                        figure(
                          l10n.homePeriodExpense,
                          expense,
                          AmountTone.expense,
                        ),
                      ),
                      Text.rich(
                        figure(
                          l10n.bookRemaining,
                          remaining,
                          AmountTone.neutral,
                        ),
                      ),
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
