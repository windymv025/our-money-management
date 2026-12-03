import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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
/// "Tuần", "Năm 2026", or "Tuỳ chọn".
String bookRangeCaption(AppLocalizations l10n, BookView view) =>
    switch (view.kind) {
      ReportRangeKind.week => l10n.bookRangeWeek,
      ReportRangeKind.period => l10n.bookRangeCaptionPeriod(
        view.periodStartDay,
      ),
      ReportRangeKind.year => l10n.bookRangeCaptionYear(
        '${yearOf(view.range.first, startDay: view.periodStartDay)}',
      ),
      ReportRangeKind.custom => l10n.bookRangeCustom,
    };

String _day(CalendarDay day, AppLanguage language) =>
    formatDay(day.year, day.month, day.day, language);

/// DESIGN `period-selector` of the book (UX-DR187, UX-DR188): `‹ range ›`
/// on `surface-container-low`. The range ("05/11/2026 – 04/12/2026", with
/// a calendar icon and a caption such as "Kỳ bắt đầu ngày 5") is a button
/// read "{kind}, {range}. Đổi khoảng" that opens the sheet "Khoảng báo
/// cáo" (Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn, the kind shown checked with
/// its range under it); "Tuỳ chọn" then opens the date range picker. ‹ and
/// › go one range back and forth ([BookSelection.step]), with a tooltip
/// that names the kind ("Kỳ trước", "Tuần sau"…). No swipe changes the
/// range.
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
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final colors = context.appColors;
    final range = bookRangeText(l10n, language, view.range);
    final caption = bookRangeCaption(l10n, view);
    const labelRadius = BorderRadius.all(Radius.circular(AppRadius.base));
    // "Tháng" always shows a year: ‹ and › go year by year, and the range
    // is not a button. An expanded window has no switcher: there the range
    // stays a button, the way out of the year.
    final byYear =
        view.mode == BookViewMode.month &&
        windowClassOf(context) != WindowClass.expanded;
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
                  Icons.calendar_today_outlined,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: AppSpacing.spaceXs),
                Flexible(
                  child: Text(
                    range,
                    key: const ValueKey('book-period-range'),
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
              key: const ValueKey('book-period-caption'),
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
              key: const ValueKey('book-period-previous'),
              tooltip: l10n.bookRangePrevious(view.kind.name),
              color: colors.onSurfaceVariant,
              icon: const Icon(Icons.chevron_left),
              onPressed: () => ref
                  .read(bookSelectionProvider.notifier)
                  .step(-1, shown: view),
            ),
            Expanded(
              child: byYear
                  ? Semantics(
                      key: const ValueKey('book-period-label'),
                      container: true,
                      label: l10n.bookRangeSpoken(
                        reportRangeKindLabel(l10n, view.kind),
                        range,
                      ),
                      excludeSemantics: true,
                      child: label,
                    )
                  : Semantics(
                      key: const ValueKey('book-period-label'),
                      button: true,
                      label: l10n.bookRangeButtonSpoken(
                        reportRangeKindLabel(l10n, view.kind),
                        range,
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
              key: const ValueKey('book-period-next'),
              tooltip: l10n.bookRangeNext(view.kind.name),
              color: colors.onSurfaceVariant,
              icon: const Icon(Icons.chevron_right),
              onPressed: () =>
                  ref.read(bookSelectionProvider.notifier).step(1, shown: view),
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
        selected: view.kind,
        range: bookRangeText(l10n, language, view.range),
      ),
    );
    if (chosen == null || !context.mounted) return;
    if (chosen != ReportRangeKind.custom) {
      ref.read(bookSelectionProvider.notifier).selectKind(chosen, shown: view);
      return;
    }
    final first = _dateOf(view.range.first);
    final last = _dateOf(view.range.last);
    final inBounds =
        !first.isBefore(bookRangeFirstDate) && !last.isAfter(bookRangeLastDate);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: bookRangeFirstDate,
      lastDate: bookRangeLastDate,
      currentDate: _dateOf(view.today),
      initialDateRange: inBounds
          ? DateTimeRange(start: first, end: last)
          : null,
    );
    if (picked == null || !context.mounted) return;
    ref
        .read(bookSelectionProvider.notifier)
        .selectCustom(
          DayRange(
            CalendarDay(
              picked.start.year,
              picked.start.month,
              picked.start.day,
            ),
            CalendarDay(picked.end.year, picked.end.month, picked.end.day),
          ),
        );
  }

  static DateTime _dateOf(CalendarDay day) =>
      DateTime(day.year, day.month, day.day);
}

/// The sheet "Khoảng báo cáo" (DESIGN `picker-sheet`): Tuần · Tháng (Kỳ) ·
/// Năm · Tuỳ chọn, [selected] checked with [range] under it. Closes with
/// the kind tapped (the checked one too), or `null` when closed.
class BookRangeSheet extends StatelessWidget {
  /// Creates the sheet.
  const new({super.key, required this.selected, required this.range});

  /// The kind of the range shown.
  final ReportRangeKind selected;

  /// The range shown, as the user reads it.
  final String range;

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
              key: ValueKey('book-range-${kind.name}'),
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
