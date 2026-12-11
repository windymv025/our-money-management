import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/day_note_card.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The book's "Notes" view (Story 11.3, UX `view-switcher`): under [header]
/// (the switcher and the search), every live day note of the household
/// ([BookView.notes], whatever the range), newest first (by day, then by the
/// last write), the notes of one day in a block under the day's heading.
/// A tap on a note opens S15 to change it. A member who may record has
/// "Tạo" (S15 on today) above the list; a viewer sees the notes only.
///
/// While the book is searched, only the notes the words match are listed
/// ([BookView.notes]); without notes, or without a match, an empty state.
class BookNotes extends ConsumerWidget {
  /// Creates the view of [view] under [header], keeping [padding] clear of
  /// the bars.
  const new({
    super.key,
    required this.view,
    required this.header,
    this.padding = EdgeInsets.zero,
  });

  /// The book shown.
  final BookView view;

  /// What the list scrolls under.
  final Widget header;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final canWrite = canWriteDayNotes(ref);
    final groups = _groupsOf(view.notes);
    return CustomScrollView(
      key: const ValueKey('book-notes'),
      slivers: [
        SliverPadding(
          padding: padding.copyWith(bottom: 0),
          sliver: SliverToBoxAdapter(child: header),
        ),
        if (canWrite)
          SliverPadding(
            padding: padding.copyWith(
              top: AppSpacing.spaceSm,
              bottom: AppSpacing.spaceXs,
            ),
            sliver: SliverToBoxAdapter(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton.icon(
                  key: const ValueKey('book-notes-create'),
                  onPressed: () => unawaited(
                    context.push<void>(AppRoutes.newDayNote(view.today)),
                  ),
                  icon: const Icon(Symbols.add_rounded),
                  label: Text(l10n.dayNoteCreate),
                ),
              ),
            ),
          ),
        if (groups.isEmpty)
          SliverPadding(
            padding: padding,
            sliver: SliverToBoxAdapter(
              child: view.filter.hasQuery || view.filter.hidesDayNotes
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpacing.spaceLg),
                      child: Text(
                        l10n.dayNotesNoMatch,
                        key: const ValueKey('book-notes-no-match'),
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMd.copyWith(
                          color: context.appColors.onSurfaceVariant,
                        ),
                      ),
                    )
                  : EmptyState(
                      key: const ValueKey('book-notes-empty'),
                      icon: Symbols.sticky_note_2_rounded,
                      title: l10n.dayNotesEmptyTitle,
                      body: l10n.dayNotesEmptyBody,
                    ),
            ),
          )
        else
          SliverPadding(
            padding: padding.copyWith(top: 0),
            sliver: SliverList.builder(
              itemCount: groups.length,
              itemBuilder: (context, index) {
                final (day, notes) = groups[index];
                return Padding(
                  key: ValueKey('book-notes-group-${day.iso}'),
                  padding: const EdgeInsets.only(top: DayGroup.dayGroupGap),
                  child: DayGroup(
                    header: _NotesDayHeading(
                      text: dayHeadingText(
                        l10n,
                        language,
                        day,
                        today: view.today,
                      ),
                    ),
                    rows: [
                      for (final note in notes)
                        DayNoteCard(note: note, editable: canWrite),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  /// [notes] (newest first) grouped by day, in the same order. A note whose
  /// day cannot be read is left out.
  static List<(CalendarDay, List<DayNote>)> _groupsOf(List<DayNote> notes) {
    final groups = <(CalendarDay, List<DayNote>)>[];
    for (final note in notes) {
      final day = CalendarDay.tryParse(note.occurredOn);
      if (day == null) continue;
      if (groups.isNotEmpty && groups.last.$1 == day) {
        groups.last.$2.add(note);
      } else {
        groups.add((day, [note]));
      }
    }
    return groups;
  }
}

/// The heading of a day block of the Notes view: the day, as the book's day
/// heading reads it, without totals.
class _NotesDayHeading extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceMd,
        vertical: AppSpacing.spaceSm,
      ),
      child: Text(
        text,
        style: AppTypography.labelLg.copyWith(
          color: context.appColors.onSurface,
        ),
      ),
    ),
  );
}
