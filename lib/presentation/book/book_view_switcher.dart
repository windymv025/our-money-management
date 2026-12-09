import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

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

/// DESIGN `view-switcher` of the book (UX-DR187): Ngày · Lịch · Tuần ·
/// Tháng · Tổng kết in one strip that scrolls sideways (`surface-container`,
/// `rounded.DEFAULT`). The [selected] segment has a `primary` background and
/// bold text (never colour alone); the others no background and regular
/// text. Each segment is a button at least
/// [AppSpacing.minTouchTarget] tall and wide, read with its selected state,
/// in a group read "Cách xem Sổ". Only on compact and medium windows.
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
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Semantics(
      key: const ValueKey('book-view-switcher'),
      container: true,
      explicitChildNodes: true,
      label: l10n.bookViewSwitcherLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          borderRadius: radius,
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(AppSpacing.spaceXs),
          child: Row(
            children: [
              for (final mode in BookViewMode.values)
                Padding(
                  padding: EdgeInsets.only(
                    right: mode == BookViewMode.values.last
                        ? 0
                        : AppSpacing.spaceXs,
                  ),
                  child: _Segment(
                    key: ValueKey('book-view-${mode.name}'),
                    label: bookViewModeLabel(l10n, mode),
                    selected: mode == selected,
                    onTap: () => onSelected(mode),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.sm));
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.primary : Colors.transparent,
        borderRadius: radius,
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
                minWidth: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceSmMd,
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    style: AppTypography.labelMd.copyWith(
                      color: selected
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
