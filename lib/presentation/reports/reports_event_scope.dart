import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/events/event_link.dart';
import 'package:our_money/domain/reports/event_scope.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show bookSnapshotProvider;
import 'package:our_money/presentation/events/event_labels.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// How the choice [scope] reads in the ⋮ menu of the reports: "Tất cả",
/// "Không tính Đám tiệc" or the name of the event ("… (đã xoá)" when it is
/// deleted).
String reportsEventScopeText(
  AppLocalizations l10n,
  EventScope scope,
  String? eventName,
) {
  if (scope.isExcluded) return l10n.reportsEventScopeExcluded;
  if (scope.eventId == null) return l10n.reportsEventScopeAll;
  return eventName ?? l10n.reportsEventScopeTitle;
}

/// Opens the sheet "Đám tiệc" of the reports (Story 15.3): "Tất cả" (the
/// default), "Không tính Đám tiệc" and the events; the one tapped is chosen
/// and the sheet closes. The choice is kept for the session, like the other
/// choices of the reports.
Future<void> showReportsEventScopeSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final selection = ref.read(reportsSelectionProvider.notifier);
  final current = ref.read(reportsSelectionProvider).eventScope;
  final snapshot = ref.read(bookSnapshotProvider);
  final today = ref.read(appTodayProvider);
  final language = ref.read(appLanguageProvider);
  final events = pickableEventsForFilter(snapshot, today, {?current.eventId});
  final chosen = await showAppModalBottomSheet<EventScope>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: pickerSheetConstraintsOf(context),
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return PickerSheetFrame(
        title: l10n.reportsEventScopeTitle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PickerRow(
              key: const ValueKey('reports-event-all'),
              title: l10n.reportsEventScopeAll,
              selected: current.isAll,
              onTap: () => Navigator.of(context).pop(EventScope.all),
            ),
            PickerRow(
              key: const ValueKey('reports-event-excluded'),
              title: l10n.reportsEventScopeExcluded,
              selected: current.isExcluded,
              onTap: () => Navigator.of(context).pop(EventScope.excluded),
            ),
            for (final event in events)
              PickerRow(
                key: ValueKey('reports-event-${event.id}'),
                title: event.deletedAt == null
                    ? event.name
                    : l10n.recordEventDeletedName(event.name),
                subtitle: eventSubtitle(l10n, event, language),
                selected: current.eventId == event.id,
                onTap: () =>
                    Navigator.of(context).pop(EventScope.only(event.id)),
              ),
          ],
        ),
      );
    },
  );
  if (chosen != null) selection.setEventScope(chosen);
}

/// The scope note of the reports for the Đám tiệc choice (Story 15.3):
/// "Không gồm N Giao dịch của Đám tiệc" while events are left out, "Chỉ gồm
/// Giao dịch của Đám tiệc (tên)" for one event; nothing for "Tất cả".
class EventScopeNote extends ConsumerWidget {
  /// Creates the note; [showCount] is false on the tabs whose period is not
  /// the reports' one, where a count of the reports' range would be wrong.
  const new({super.key, this.showCount = true});

  /// Whether the note says how many event transactions are left out.
  final bool showCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(
      reportsViewProvider.select((view) => view?.eventScope),
    );
    if (scope == null || scope.isAll) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final String text;
    if (scope.isExcluded && !showCount) {
      text = l10n.reportsEventsLeftOutGeneric;
    } else if (scope.isExcluded) {
      final count = ref.watch(
        reportsViewProvider.select((view) => view?.eventTransactionsLeftOut),
      );
      text = l10n.reportsEventsLeftOutNote(count ?? 0);
    } else {
      final event = ref.watch(
        bookSnapshotProvider.select(
          (snapshot) => snapshot.event(scope.eventId!),
        ),
      );
      final name = event == null
          ? l10n.reportsEventScopeTitle
          : event.deletedAt == null
          ? event.name
          : l10n.recordEventDeletedName(event.name);
      text = l10n.reportsEventOnlyNote(name);
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
      child: Semantics(
        container: true,
        liveRegion: true,
        label: text,
        excludeSemantics: true,
        child: Row(
          key: const ValueKey('reports-event-note'),
          children: [
            Icon(
              Symbols.celebration_rounded,
              size: 16,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.spaceXs),
            Expanded(
              child: Text(
                text,
                style: AppTypography.bodySm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
