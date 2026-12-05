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

/// The name of [kind] in the sheet "Khoảng báo cáo": "Tuần", "Tháng (Kỳ)",
/// "Năm", "Tuỳ chọn".
String reportRangeKindLabel(AppLocalizations l10n, ReportRangeKind kind) =>
    switch (kind) {
      ReportRangeKind.week => l10n.bookRangeWeek,
      ReportRangeKind.period => l10n.bookRangePeriod,
      ReportRangeKind.year => l10n.bookRangeYear,
      ReportRangeKind.custom => l10n.bookRangeCustom,
    };

/// The line under the range of [view]: "Kỳ bắt đầu ngày 5" for a period,
/// "Tuần", "Năm 2026", or "Tuỳ chọn" ([reportRangeCaption]).
String bookRangeCaption(AppLocalizations l10n, BookView view) =>
    reportRangeCaption(l10n, view.kind, view.range, view.periodStartDay);

/// The line under a range of [kind] ([range], periods from day
/// [periodStartDay]): "Kỳ bắt đầu ngày 5" for a period, "Tuần", "Năm 2026"
/// (the year of its first day), or "Tuỳ chọn".
String reportRangeCaption(
  AppLocalizations l10n,
  ReportRangeKind kind,
  DayRange range,
  int periodStartDay,
) => switch (kind) {
  ReportRangeKind.week => l10n.bookRangeWeek,
  ReportRangeKind.period => l10n.bookRangeCaptionPeriod(periodStartDay),
  ReportRangeKind.year => l10n.bookRangeCaptionYear(
    '${yearOf(range.first, startDay: periodStartDay)}',
  ),
  ReportRangeKind.custom => l10n.bookRangeCustom,
};

String _day(CalendarDay day, AppLanguage language) =>
    formatDay(day.year, day.month, day.day, language);

/// DESIGN `period-selector` of the book (UX-DR187, UX-DR188): the
/// [ReportRangeSelector] of the book's range ([BookSelection.step],
/// [BookSelection.selectKind], [BookSelection.selectCustom]), with the keys
/// `book-period-…` and `book-range-<kind>`.
///
/// In the "Tháng" view the range is always a year ("Năm 2026" under it):
/// ‹ and › go year by year ("Năm trước", "Năm sau"), and the range is not
/// a button, read "{kind}, {range}" ("Năm, 05/01/2026 – 04/01/2027"),
/// except on an expanded window, which has no switcher: there it opens the
/// sheet, whose choice goes back to "Ngày".
class BookPeriodSelector extends ConsumerWidget {
  /// Creates the selector of [view].
  const new({super.key, required this.view});

  /// The book shown.
  final BookView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ReportRangeSelector(
    range: view.range,
    kind: view.kind,
    caption: bookRangeCaption(AppLocalizations.of(context), view),
    today: view.today,
    // "Tháng" always shows a year: ‹ and › go year by year, and the range
    // is not a button. An expanded window has no switcher: there the range
    // stays a button, the way out of the year.
    byYear:
        view.mode == BookViewMode.month &&
        windowClassOf(context) != WindowClass.expanded,
    keyPrefix: 'book',
    onStep: (step) =>
        ref.read(bookSelectionProvider.notifier).step(step, shown: view),
    onKind: (kind) =>
        ref.read(bookSelectionProvider.notifier).selectKind(kind, shown: view),
    onCustom: (range) =>
        ref.read(bookSelectionProvider.notifier).selectCustom(range),
  );
}

/// DESIGN `period-selector` (UX-DR187, UX-DR188) of the book and of the
/// reports: `‹ range ›` on `surface-container-low`. The [range]
/// ("05/11/2026 – 04/12/2026", with a calendar icon and [caption] under it,
/// such as "Kỳ bắt đầu ngày 5") is a button read "{kind}, {range}. Đổi
/// khoảng" that opens the sheet "Khoảng báo cáo" (Tuần · Tháng (Kỳ) · Năm ·
/// Tuỳ chọn, [kind] checked with its range under it): another kind goes to
/// [onKind]; "Tuỳ chọn" opens the date range picker (from the range shown,
/// [today] marked), whose days go to [onCustom]. Closing either changes
/// nothing. ‹ and › call [onStep] with −1 and 1, with a tooltip that names
/// the kind ("Kỳ trước", "Tuần sau"…). No swipe changes the range.
///
/// With [byYear] the range is not a button, read "{kind}, {range}".
///
/// Its keys start with [keyPrefix]: `<prefix>-period-range`,
/// `<prefix>-period-caption`, `<prefix>-period-label`,
/// `<prefix>-period-previous`, `<prefix>-period-next`, and the rows of the
/// sheet `<prefix>-range-<kind>`.
class ReportRangeSelector extends ConsumerWidget {
  /// Creates the selector of [range].
  const new({
    super.key,
    required this.range,
    required this.kind,
    required this.caption,
    required this.today,
    required this.keyPrefix,
    required this.onStep,
    required this.onKind,
    required this.onCustom,
    this.byYear = false,
  });

  /// The days shown.
  final DayRange range;

  /// The kind of [range].
  final ReportRangeKind kind;

  /// The line under the range ([reportRangeCaption]).
  final String caption;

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
    final rangeText = bookRangeText(l10n, language, range);
    const labelRadius = BorderRadius.all(Radius.circular(AppRadius.base));
    final label = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.spaceXs,
          horizontal: AppSpacing.spaceXs,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Symbols.calendar_today_rounded,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: AppSpacing.spaceXs),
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
            Text(
              caption,
              key: ValueKey('$keyPrefix-period-caption'),
              textAlign: TextAlign.center,
              style: AppTypography.labelMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceXs),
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
    this.keyPrefix = 'book',
  });

  /// The kind of the range shown.
  final ReportRangeKind selected;

  /// The range shown, as the user reads it.
  final String range;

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
              subtitle: kind == selected ? range : null,
              selected: kind == selected,
              onSelected: () => Navigator.of(context).pop(kind),
              onReselected: () => Navigator.of(context).pop(kind),
            ),
        ],
      ),
    );
  }
}
