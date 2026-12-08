import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/day_notes/day_note_colors.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Width of the coloured edge of a [DayNoteCard] (DESIGN `day-note-card`).
const double dayNoteEdgeWidth = 4;

/// Size of the `sticky_note_2` icon of a [DayNoteCard].
const double dayNoteIconSize = 20;

/// Whether the signed-in member may create, change and delete day notes: the
/// same permission as recording transactions (Story 11.3).
bool canWriteDayNotes(WidgetRef ref) => ref.watch(
  currentHouseholdProvider.select(
    (household) =>
        shownHouseholdOf(household)
            ?.can(HouseholdPermission.recordTransactions) ??
        false,
  ),
);

/// DESIGN `day-note-card` (UX-DR51): a day note as a row of a `day-group`,
/// directly under the day heading. A 4px edge at the start in the colour the
/// member chose (`outline` without one; decoration, it carries no meaning),
/// the `sticky_note_2` icon, the text (`body-md`, as many lines as it has)
/// and, while the note waits to sync, the `pending-pill`.
///
/// With [editable] a tap opens S15 on the note; without it (a viewer, or
/// selection mode) the card only shows. Screen readers hear "Ghi chú: text".
class DayNoteCard extends ConsumerWidget {
  /// Creates the card of [note].
  const new({super.key, required this.note, this.editable = true});

  /// The note shown.
  final DayNote note;

  /// Whether a tap opens S15.
  final bool editable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final pending = ref.watch(pendingIdsProvider).contains(note.id);
    final canEdit = editable && canWriteDayNotes(ref);
    void open() =>
        unawaited(context.push<void>(AppRoutes.editDayNote(note.id)));
    final body = Container(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(
            color: dayNoteAccentOf(colors, note.color),
            width: dayNoteEdgeWidth,
          ),
        ),
      ),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.spaceMd,
        vertical: AppSpacing.spaceSm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Symbols.sticky_note_2_rounded,
            size: dayNoteIconSize,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.spaceSmMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  note.text,
                  style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
                ),
                if (pending) ...[
                  const SizedBox(height: AppSpacing.spaceXs),
                  PendingSyncPill(l10n.bookPendingSync),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      button: canEdit,
      label: l10n.dayNoteCardSpoken(note.text),
      hint: canEdit ? l10n.dayNoteCardEditHint : null,
      excludeSemantics: true,
      onTap: canEdit ? open : null,
      child: KeyedSubtree(
        key: ValueKey('day-note-${note.id}'),
        child: canEdit
            ? FocusRing(
                borderRadius: BorderRadius.zero,
                child: InkWell(onTap: open, child: body),
              )
            : body,
      ),
    );
  }
}
