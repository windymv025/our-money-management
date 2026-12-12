import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_list.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/transaction_row.dart' show RowTag;
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/events/event_excel_actions.dart';
import 'package:our_money/presentation/events/event_labels.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/events/grouped_rows_sliver.dart';
import 'package:our_money/presentation/events/guest_lookup.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The content of S48, for `DestinationPage(body:)`.
Widget eventsBody(BuildContext context, EdgeInsets padding) =>
    EventsBody(padding: padding);

/// Least height of an event row.
const double eventRowMinHeight = 64;

/// S48, the events (Đám tiệc) of the household (Story 15.2, FR-62): two
/// groups, "Sắp tới" (planned and not over, the nearest first) and "Đã qua /
/// Đã xong" (the latest first), each a lazy Calm Layers group of
/// [EventRow]s. A row opens the detail (S49).
///
/// The owner and recorders without a lock get "Tạo Đám tiệc"; viewers and
/// locked recorders read the list and have no button. With no event, an
/// empty state says what Đám tiệc are, with the create button for those who
/// may write. A progress ring shows until the ledger has loaded.
class EventsBody extends ConsumerWidget {
  /// Creates S48's content, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (ref.watch(eventsLoadingProvider)) {
      return Padding(
        padding: padding,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final canWrite = ref.watch(canWriteEventsProvider);
    final groups = ref.watch(eventGroupsProvider);
    void openNew() => unawaited(context.push<void>(AppRoutes.newEvent));
    if (groups.isEmpty) {
      return EmptyState(
        key: const ValueKey('events-empty'),
        icon: AppDestination.events.icon,
        title: l10n.eventsEmptyTitle,
        body: l10n.eventsEmptyBody,
        padding: padding,
        action: canWrite
            ? FilledButton(
                key: const ValueKey('events-create'),
                onPressed: openNew,
                child: Text(l10n.eventsCreate),
              )
            : null,
      );
    }
    final language = ref.watch(appLanguageProvider);
    final today = ref.watch(appTodayProvider);
    final lookingUp = ref.watch(
      guestLookupQueryProvider.select((query) => query.trim().isNotEmpty),
    );
    return CustomScrollView(
      key: const ValueKey('events-list'),
      slivers: [
        SliverPadding(
          padding: padding.copyWith(
            top: padding.top + AppSpacing.spaceSmMd,
            bottom: padding.bottom + AppSpacing.spaceXl,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              if (canWrite)
                SliverToBoxAdapter(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        bottom: AppSpacing.spaceSm,
                      ),
                      child: FilledButton.icon(
                        key: const ValueKey('events-create'),
                        onPressed: openNew,
                        icon: const Icon(Symbols.add_rounded),
                        label: Text(l10n.eventsCreate),
                      ),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: GuestLookupBox()),
              if (lookingUp)
                const GuestLookupResults()
              else ...[
                if (groups.upcoming.isNotEmpty)
                  _eventGroup(
                    key: const ValueKey('events-group-upcoming'),
                    title: l10n.eventsGroupUpcoming,
                    events: groups.upcoming,
                    today: today,
                    language: language,
                    gapBefore: false,
                  ),
                if (groups.past.isNotEmpty)
                  _eventGroup(
                    key: const ValueKey('events-group-past'),
                    title: l10n.eventsGroupPast,
                    events: groups.past,
                    today: today,
                    language: language,
                    gapBefore: groups.upcoming.isNotEmpty,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _eventGroup({
    required Key key,
    required String title,
    required List<Event> events,
    required CalendarDay today,
    required AppLanguage language,
    required bool gapBefore,
  }) => SliverMainAxisGroup(
    key: key,
    slivers: [
      if (gapBefore)
        const SliverToBoxAdapter(
          child: SizedBox(height: GroupedListTokens.groupGap),
        ),
      GroupedRowsSliver(
        title: title,
        count: events.length,
        idOf: (index) => events[index].id,
        dividerInsetStart:
            GroupedListTokens.textInset + GroupedListTokens.leadingSlot,
        rowBuilder: (context, index) => EventRow(
          key: ValueKey('events-row-${events[index].id}'),
          event: events[index],
          today: today,
          language: language,
        ),
      ),
    ],
  );
}

/// One event of S48 (`event-card`): the icon of its kind, its name, "kind ·
/// date · venue", the `row-tag` of its time status and, while it waits to
/// sync, the `pending-pill`. A tap opens S49. It gets everything through the
/// constructor and watches only whether this event waits to sync.
class EventRow extends ConsumerWidget {
  /// Creates the row of [event] on [today].
  const new({
    super.key,
    required this.event,
    required this.today,
    required this.language,
  });

  /// The event shown.
  final Event event;

  /// Today, to tell whether the event is upcoming or past.
  final CalendarDay today;

  /// The language of the dates.
  final AppLanguage language;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final pending = ref.watch(eventPendingProvider(event.id));
    final status = eventStatusLabel(l10n, eventTimeStatus(event, today));
    final subtitle = eventSubtitle(l10n, event, language);
    final net = ref.watch(
      eventNetTotalsProvider.select((nets) => nets[event.id]),
    );
    final summary = l10n.eventsRowSpoken(
      event.name,
      eventKindLabel(l10n, event),
      eventDateText(l10n, event, language),
      status,
    );
    final spoken = net == null
        ? l10n.eventsSummaryNetNoneSpoken(summary)
        : l10n.eventsSummaryNetSpoken(
            summary,
            spokenMoney(l10n, language, net),
          );
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    void open() =>
        unawaited(context.push<void>(AppRoutes.eventDetail(event.id)));
    return Semantics(
      label: pending ? '$spoken, ${l10n.bookPendingSync}' : spoken,
      button: true,
      onTap: open,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          onTap: open,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: eventRowMinHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceMd,
                vertical: AppSpacing.spaceSm,
              ),
              child: Row(
                children: [
                  Icon(
                    eventTypeIcon(event.eventType),
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          event.name,
                          style: AppTypography.bodyLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: AppTypography.bodySm.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spaceXs),
                        Wrap(
                          spacing: AppSpacing.spaceXs,
                          runSpacing: AppSpacing.spaceXs,
                          children: [
                            RowTag(status),
                            if (pending) PendingSyncPill(l10n.bookPendingSync),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  _NetTotal(net: net, language: language),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The signed Tổng = Thu − Chi of an `event-card`: `income-text` with a `+`,
/// `expense-text` with a `−`, neutral at 0, "—" before the event has a Thu or
/// a Chi. Never "profit" or "loss".
class _NetTotal extends StatelessWidget {
  const new({required this.net, required this.language});

  final Money? net;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final money = net;
    return Column(
      key: const ValueKey('event-row-net'),
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.eventsSummaryNet,
          style: AppTypography.labelMd.copyWith(color: colors.onSurfaceVariant),
        ),
        Text(
          money == null
              ? l10n.eventsSummaryNetNone
              : formatSignedMoney(money, AmountTone.income, language),
          style: AppTypography.bodyMd.copyWith(
            color: money == null
                ? colors.onSurfaceVariant
                : moneyColor(
                    colors,
                    money,
                    AmountTone.income,
                    neutral: colors.onSurface,
                  ),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

enum _EventsMenuAction { deleted, template }

/// The ⋮ menu of S48: "Đám tiệc đã xoá" and "Tải file mẫu" (the Excel
/// template, Story 15.6). Every role has them (viewers read the deleted events
/// but cannot restore them).
class EventsMoreMenu extends ConsumerWidget {
  /// Creates the menu.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<_EventsMenuAction>(
      key: const ValueKey('events-more'),
      tooltip: l10n.eventsMoreTooltip,
      icon: const Icon(Symbols.more_vert_rounded),
      onSelected: (action) => switch (action) {
        _EventsMenuAction.deleted => unawaited(
          context.push<void>(AppRoutes.deletedEvents),
        ),
        _EventsMenuAction.template => unawaited(
          shareEventTemplate(context, ref),
        ),
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          key: const ValueKey('events-menu-deleted'),
          value: _EventsMenuAction.deleted,
          child: Text(l10n.eventsMenuDeleted),
        ),
        PopupMenuItem(
          key: const ValueKey('events-menu-template'),
          value: _EventsMenuAction.template,
          child: Text(l10n.eventsExcelMenuTemplate),
        ),
      ],
    );
  }
}
