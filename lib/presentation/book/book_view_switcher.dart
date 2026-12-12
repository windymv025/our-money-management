import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The name of [mode] in the `view-switcher`.
String bookViewModeLabel(AppLocalizations l10n, BookViewMode mode) =>
    switch (mode) {
      BookViewMode.day => l10n.bookViewDay,
      BookViewMode.calendar => l10n.bookViewCalendar,
      BookViewMode.week => l10n.bookViewWeek,
      BookViewMode.month => l10n.bookViewMonth,
      BookViewMode.summary => l10n.bookViewSummary,
      BookViewMode.notes => l10n.bookViewNotes,
    };

/// DESIGN `view-switcher` of the book (UX-DR187, UX-DR494): Ngày · Lịch ·
/// Tuần · Tháng · Tổng kết as a [SegmentedControl] that scrolls sideways when
/// it does not fit. Each segment is a button at least
/// [AppSpacing.minTouchTarget] tall, keyed `book-view-<mode>` and read with
/// its selected state, in a group read "Cách xem Sổ". Only on compact and
/// medium windows.
class BookViewSwitcher extends StatelessWidget {
  /// Creates the switcher.
  const new({super.key, required this.selected, required this.onSelected});

  /// The mode shown.
  final BookViewMode selected;

  /// Called with the mode tapped; the [selected] one too, so "Ngày" again
  /// takes the day list back to its top (`BookSelection.selectMode`).
  final ValueChanged<BookViewMode> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return KeyedSubtree(
      key: const ValueKey('book-view-switcher'),
      child: SegmentedControl<BookViewMode>(
        label: l10n.bookViewSwitcherLabel,
        keyPrefix: 'book-view',
        values: BookViewMode.values,
        selected: selected,
        labelOf: (mode) => bookViewModeLabel(l10n, mode),
        onSelected: onSelected,
        notifyReselect: true,
      ),
    );
  }
}
