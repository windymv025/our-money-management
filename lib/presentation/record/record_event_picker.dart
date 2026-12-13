import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_link.dart';
import 'package:our_money/domain/events/event_list.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/events/event_labels.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// What the event picker returns: the event chosen, or `null` for "Không gắn
/// Đám tiệc". Closing the sheet returns no choice at all.
final class RecordEventChoice {
  /// Creates the choice of event [id] (or none).
  const new(this.id);

  /// The chosen event ID, or `null` to clear the link.
  final String? id;
}

/// DESIGN `input-chip` "Đám tiệc" of the record form (Story 15.3): "Đám tiệc"
/// with no event, "Đám tiệc · tên" with one ("(đã xoá)" after the name of a
/// deleted event). Opens the event picker.
class RecordEventChip extends StatelessWidget {
  /// Creates the chip for [name] (`null` when no event is chosen).
  const new({super.key, required this.name, required this.onPressed});

  /// The name of the chosen event as it reads, or `null`.
  final String? name;

  /// Opens the event picker, or `null` when off.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final name = this.name;
    return ActionChip(
      avatar: Icon(
        Symbols.celebration_rounded,
        size: recordTagChipIconSize,
        color: colors.primary,
      ),
      label: Text(
        name == null ? l10n.recordEvent : l10n.recordEventNamed(name),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.labelMd.copyWith(color: colors.onSurface),
      ),
      backgroundColor: colors.surfaceContainerLow,
      side: BorderSide(color: colors.outline),
      shape: const StadiumBorder(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onPressed: onPressed,
    );
  }
}

/// Opens the event picker over the whole app: the events that are not
/// deleted, the upcoming ones first, then the latest few, with a search over
/// all of them and a row that clears the link. [selectedId] is checked.
Future<RecordEventChoice?> showRecordEventSheet(
  BuildContext context, {
  required LedgerSnapshot snapshot,
  required CalendarDay today,
  required AppLanguage language,
  required String? selectedId,
}) => showAppModalBottomSheet<RecordEventChoice>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: pickerSheetConstraintsOf(context),
  builder: (_) => RecordEventSheet(
    snapshot: snapshot,
    today: today,
    language: language,
    selectedId: selectedId,
  ),
);

/// The event picker sheet: a search field, "Không gắn Đám tiệc" when an
/// event is chosen, then the events ([searchPickableEvents]).
class RecordEventSheet extends StatefulWidget {
  /// Creates the sheet.
  const new({
    super.key,
    required this.snapshot,
    required this.today,
    required this.language,
    required this.selectedId,
  });

  /// The ledger the events come from.
  final LedgerSnapshot snapshot;

  /// Today, on the device's calendar.
  final CalendarDay today;

  /// The language of the dates.
  final AppLanguage language;

  /// The event chosen now, or `null`.
  final String? selectedId;

  @override
  State<RecordEventSheet> createState() => _RecordEventSheetState();
}

class _RecordEventSheetState extends State<RecordEventSheet> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _pick(String? id) => Navigator.of(context).pop(RecordEventChoice(id));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final searching = _query.text.trim().isNotEmpty;
    final events = searchPickableEvents(
      widget.snapshot,
      widget.today,
      _query.text,
    );
    final groups = groupEvents(events, widget.today);
    final liveCount = liveEvents(widget.snapshot).length;
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.spaceSmMd,
        bottom: AppSpacing.spaceXs,
      ),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: AppTypography.labelMd.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
    );
    Widget row(Event event) => PickerRow(
      key: ValueKey('record-event-${event.id}'),
      title: event.name,
      subtitle: eventSubtitle(l10n, event, widget.language),
      selected: event.id == widget.selectedId,
      onTap: () => _pick(event.id),
    );
    Widget note(Key key, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceMd),
      child: Text(
        text,
        key: key,
        style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
      ),
    );
    return PickerSheetFrame(
      title: l10n.recordEventSheetTitle,
      header: liveCount == 0
          ? null
          : TextField(
              key: const ValueKey('record-event-search'),
              controller: _query,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: l10n.recordEventSearch,
                prefixIcon: const Icon(Symbols.search_rounded),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.selectedId != null)
            PickerRow(
              key: const ValueKey('record-event-none'),
              title: l10n.recordEventNone,
              leading: Icon(
                Symbols.close_rounded,
                color: colors.onSurfaceVariant,
              ),
              onTap: () => _pick(null),
            ),
          if (liveCount == 0)
            note(const ValueKey('record-event-empty'), l10n.recordEventNoEvents)
          else if (events.isEmpty)
            note(
              const ValueKey('record-event-no-match'),
              l10n.recordEventNoMatch,
            )
          else if (searching) ...[
            heading(l10n.recordEventResultsHeading),
            for (final event in events) row(event),
          ] else ...[
            if (groups.upcoming.isNotEmpty) ...[
              heading(l10n.recordEventUpcomingHeading),
              for (final event in groups.upcoming) row(event),
            ],
            if (groups.past.isNotEmpty) ...[
              heading(l10n.recordEventRecentHeading),
              for (final event in groups.past) row(event),
            ],
          ],
        ],
      ),
    );
  }
}
