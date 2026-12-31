import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/ledger_scope.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// The first day the custom range picker offers.
final DateTime bookRangeFirstDate = DateTime(2000);

/// The last day the custom range picker offers.
final DateTime bookRangeLastDate = DateTime(2100, 12, 31);

/// [range] as the user reads it in [language]: "05/11/2026 – 04/12/2026".
String bookRangeText(
  AppLocalizations l10n,
  AppLanguage language,
  DayRange range,
) => l10n.homePeriodRange(
  _day(range.first, language),
  _day(range.last, language),
);

/// [range] as the header of the book and of an account names it: "Tháng
/// 11/2026" for a calendar month, "Năm 2026" for a calendar year, otherwise
/// its days ([bookRangeText]).
String ledgerRangeName(
  AppLocalizations l10n,
  AppLanguage language,
  DayRange range,
) {
  final first = range.first;
  final last = range.last;
  if (first.day == 1 && last.addDays(1).day == 1 && first.year == last.year) {
    if (first.month == last.month) {
      return l10n.accountDetailMonthLabel('${first.month}', '${first.year}');
    }
    if (first.month == 1 && last.month == 12) {
      return l10n.accountDetailYearLabel('${first.year}');
    }
  }
  return bookRangeText(l10n, language, range);
}

/// The name of [kind] in the sheet "Khoảng báo cáo": "Tuần", "Tháng (Kỳ)",
/// "Năm", "Tuỳ chọn".
String reportRangeKindLabel(AppLocalizations l10n, ReportRangeKind kind) =>
    switch (kind) {
      ReportRangeKind.week => l10n.bookRangeWeek,
      ReportRangeKind.period => l10n.bookRangePeriod,
      ReportRangeKind.year => l10n.bookRangeYear,
      ReportRangeKind.custom => l10n.bookRangeCustom,
    };

String _day(CalendarDay day, AppLanguage language) =>
    formatDay(day.year, day.month, day.day, language);

/// DESIGN `period-selector` of the book (UX-DR187, UX-DR188): the
/// [ReportRangeSelector] of the book's range ([BookSelection.step],
/// [BookSelection.selectKind], [BookSelection.selectCustom]), with the keys
/// `book-period-…` and `book-range-<kind>`.
///
/// In the "Tháng" view the range is always a year:
/// ‹ and › go year by year ("Năm trước", "Năm sau"), and the range is not
/// a button, read "{kind}, {range}" ("Năm, 05/01/2026 – 04/01/2027"),
/// except on an expanded window, which has no switcher: there it opens the
/// sheet, whose choice goes back to "Ngày".
class BookPeriodSelector extends ConsumerWidget {
  /// Creates the selector of [view]; [dense] is for the pinned header.
  const new({super.key, required this.view, this.dense = false});

  /// The book shown.
  final BookView view;

  /// Whether it leaves out its outer padding and the calendar icon, so it
  /// fits a row of the pinned header (`book-toolbar`) beside two buttons.
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ReportRangeSelector(
    range: view.range,
    kind: view.kind,
    periodStartDay: view.periodStartDay,
    today: view.today,
    // "Tháng" always shows a year: ‹ and › go year by year, and the range
    // is not a button. An expanded window has no switcher: there the range
    // stays a button, the way out of the year.
    byYear:
        view.accountId != null ||
        (view.mode == BookViewMode.month &&
            windowClassOf(context) != WindowClass.expanded),
    keyPrefix: view.accountId == null ? 'book' : 'account-detail',
    dense: dense,
    named: true,
    onStep: (step) => stepLedger(ref, view, step),
    onKind: (kind) =>
        ref.read(bookSelectionProvider.notifier).selectKind(kind, shown: view),
    onCustom: (range) =>
        ref.read(bookSelectionProvider.notifier).selectCustom(range),
  );
}

/// DESIGN `period-selector` (UX-DR187, UX-DR188) of the book and of the
/// reports: `‹ range ›` on `surface-container-low`. The [range]
/// ("05/11/2026 – 04/12/2026", with a calendar icon, and no line under it
/// since Story 4.13) is a button read "{kind}, {range}. Đổi khoảng" that
/// opens the sheet "Khoảng báo cáo" (Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn,
/// [kind] checked with its range under it, "Tháng (Kỳ)" with "Kỳ bắt đầu
/// ngày [periodStartDay]" under it): another kind goes to
/// [onKind]; "Tuỳ chọn" opens the date range picker (from the range shown,
/// [today] marked), whose days go to [onCustom]. Closing either changes
/// nothing. ‹ and › call [onStep] with −1 and 1, with a tooltip that names
/// the kind ("Kỳ trước", "Tuần sau"…). No swipe changes the range.
///
/// With [byYear] the range is not a button, read "{kind}, {range}".
///
/// Its keys start with [keyPrefix]: `<prefix>-period-range`,
/// `<prefix>-period-label`,
/// `<prefix>-period-previous`, `<prefix>-period-next`, and the rows of the
/// sheet `<prefix>-range-<kind>`.
class ReportRangeSelector extends ConsumerWidget {
  /// Creates the selector of [range].
  const new({
    super.key,
    required this.range,
    required this.kind,
    required this.periodStartDay,
    required this.today,
    required this.keyPrefix,
    required this.onStep,
    required this.onKind,
    required this.onCustom,
    this.byYear = false,
    this.dense = false,
    this.named = false,
  });

  /// Whether a calendar month reads "Tháng 11/2026" and a calendar year "Năm
  /// 2026" instead of their first and last days.
  final bool named;

  /// Whether the selector has no outer padding and no calendar icon.
  final bool dense;

  /// The days shown.
  final DayRange range;

  /// The kind of [range].
  final ReportRangeKind kind;

  /// The day of the month periods start on: the line under "Tháng (Kỳ)" in
  /// the sheet.
  final int periodStartDay;

  /// Today, on the device's calendar.
  final CalendarDay today;

  /// Whether the range is not a button (the book's "Tháng" view).
  final bool byYear;

  /// The start of every key.
  final String keyPrefix;

  /// Called with −1 for ‹ and 1 for ›.
  final ValueChanged<int> onStep;

  /// Called with the kind chosen in the sheet, never
  /// [ReportRangeKind.custom].
  final ValueChanged<ReportRangeKind> onKind;

  /// Called with the days chosen in the date range picker.
  final ValueChanged<DayRange> onCustom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final colors = context.appColors;
    final rangeText = named
        ? ledgerRangeName(l10n, language, range)
        : bookRangeText(l10n, language, range);
    const labelRadius = BorderRadius.all(Radius.circular(AppRadius.base));
    final label = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.spaceXs,
          horizontal: AppSpacing.spaceXs,
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!dense) ...[
                Icon(
                  Symbols.calendar_today_rounded,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: AppSpacing.spaceXs),
              ],
              Flexible(
                child: Text(
                  rangeText,
                  key: ValueKey('$keyPrefix-period-range'),
                  textAlign: TextAlign.center,
                  style: AppTypography.labelLg.copyWith(
                    color: colors.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dense ? null : colors.surfaceContainerLow,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
      ),
      child: Padding(
        padding: EdgeInsets.all(dense ? 0 : AppSpacing.spaceXs),
        child: Row(
          children: [
            IconButton(
              key: ValueKey('$keyPrefix-period-previous'),
              tooltip: l10n.bookRangePrevious(kind.name),
              color: colors.onSurfaceVariant,
              icon: const Icon(Symbols.chevron_left_rounded),
              onPressed: () => onStep(-1),
            ),
            Expanded(
              child: byYear
                  ? Semantics(
                      key: ValueKey('$keyPrefix-period-label'),
                      container: true,
                      label: l10n.bookRangeSpoken(
                        reportRangeKindLabel(l10n, kind),
                        rangeText,
                      ),
                      excludeSemantics: true,
                      child: label,
                    )
                  : Semantics(
                      key: ValueKey('$keyPrefix-period-label'),
                      button: true,
                      label: l10n.bookRangeButtonSpoken(
                        reportRangeKindLabel(l10n, kind),
                        rangeText,
                      ),
                      excludeSemantics: true,
                      onTap: () => unawaited(_chooseRange(context, ref)),
                      child: Material(
                        type: MaterialType.transparency,
                        child: FocusRing(
                          borderRadius: labelRadius,
                          child: InkWell(
                            borderRadius: labelRadius,
                            onTap: () => unawaited(_chooseRange(context, ref)),
                            child: label,
                          ),
                        ),
                      ),
                    ),
            ),
            IconButton(
              key: ValueKey('$keyPrefix-period-next'),
              tooltip: l10n.bookRangeNext(kind.name),
              color: colors.onSurfaceVariant,
              icon: const Icon(Symbols.chevron_right_rounded),
              onPressed: () => onStep(1),
            ),
          ],
        ),
      ),
    );
  }

  /// The sheet "Khoảng báo cáo", then for "Tuỳ chọn" the date range picker
  /// (from the range shown); closing either changes nothing.
  Future<void> _chooseRange(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final language = ref.read(appLanguageProvider);
    final chosen = await showAppModalBottomSheet<ReportRangeKind>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: pickerSheetConstraintsOf(context),
      builder: (_) => BookRangeSheet(
        selected: kind,
        range: bookRangeText(l10n, language, range),
        periodCaption: l10n.bookRangeCaptionPeriod(periodStartDay),
        keyPrefix: keyPrefix,
      ),
    );
    if (chosen == null || !context.mounted) return;
    if (chosen != ReportRangeKind.custom) {
      onKind(chosen);
      return;
    }
    final picked = await pickDayRange(context, initial: range, today: today);
    if (picked == null || !context.mounted) return;
    onCustom(picked);
  }
}

/// The date range picker, from [bookRangeFirstDate] to [bookRangeLastDate],
/// starting on [initial] when it is inside them, with [today] marked.
/// Completes with the days chosen, or `null` when closed.
Future<DayRange?> pickDayRange(
  BuildContext context, {
  required DayRange initial,
  required CalendarDay today,
}) async {
  final first = _dateOf(initial.first);
  final last = _dateOf(initial.last);
  final inBounds =
      !first.isBefore(bookRangeFirstDate) && !last.isAfter(bookRangeLastDate);
  final picked = await showDateRangePicker(
    context: context,
    firstDate: bookRangeFirstDate,
    lastDate: bookRangeLastDate,
    currentDate: _dateOf(today),
    initialDateRange: inBounds ? DateTimeRange(start: first, end: last) : null,
  );
  if (picked == null) return null;
  return DayRange(
    CalendarDay(picked.start.year, picked.start.month, picked.start.day),
    CalendarDay(picked.end.year, picked.end.month, picked.end.day),
  );
}

DateTime _dateOf(CalendarDay day) => DateTime(day.year, day.month, day.day);

/// The sheet "Khoảng báo cáo" (DESIGN `picker-sheet`): Tuần · Tháng (Kỳ) ·
/// Năm · Tuỳ chọn, [selected] checked with [range] under it. Closes with
/// the kind tapped (the checked one too), or `null` when closed. Its rows
/// have the keys `<keyPrefix>-range-<kind>`.
class BookRangeSheet extends StatelessWidget {
  /// Creates the sheet.
  const new({
    super.key,
    required this.selected,
    required this.range,
    required this.periodCaption,
    this.keyPrefix = 'book',
  });

  /// The kind of the range shown.
  final ReportRangeKind selected;

  /// The range shown, as the user reads it.
  final String range;

  /// The line under "Tháng (Kỳ)": "Kỳ bắt đầu ngày 5".
  final String periodCaption;

  /// The start of the keys of the rows.
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PickerSheetFrame(
      title: l10n.bookRangeSheetTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final kind in ReportRangeKind.values)
            SettingsChoiceRow(
              key: ValueKey('$keyPrefix-range-${kind.name}'),
              label: reportRangeKindLabel(l10n, kind),
              subtitle: switch (kind) {
                ReportRangeKind.period when kind == selected =>
                  '$range · $periodCaption',
                ReportRangeKind.period => periodCaption,
                _ => kind == selected ? range : null,
              },
              selected: kind == selected,
              onSelected: () => Navigator.of(context).pop(kind),
              onReselected: () => Navigator.of(context).pop(kind),
            ),
        ],
      ),
    );
  }
}
