import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_list.dart';
import 'package:our_money/domain/events/guest_list.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/transaction_row.dart' show RowTag;
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/primary_tabs.dart';
import 'package:our_money/presentation/events/event_costs_tab.dart';
import 'package:our_money/presentation/events/event_guests_tab.dart';
import 'package:our_money/presentation/events/event_labels.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/events/grouped_rows_sliver.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// S49, the detail of one event (Story 15.2): a full-screen child of the
/// household hub (back button, no bottom bar), opened from a row of S48 and
/// by its path from anywhere else. The top bar has the event's name and, for
/// those who may write, a ⋮ menu with "Sửa" (S50).
class EventDetailScreen extends ConsumerWidget {
  /// Creates S49 for event [eventId].
  const new({super.key, required this.eventId, this.guestQuery});

  /// The event shown.
  final String eventId;

  /// A guest name to open the Khách mời tab filtered by (the guest lookup of
  /// S48), or `null`.
  final String? guestQuery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final name = ref.watch(
      eventProvider(eventId).select((event) => event?.name),
    );
    final canWrite = ref.watch(canWriteEventsProvider);
    return DestinationPage(
      destination: AppDestination.events,
      title: name ?? l10n.navEvents,
      actions: [
        if (name != null && canWrite) _EventDetailMenu(eventId: eventId),
      ],
      body: (context, padding) => _GuestQueryOpener(
        eventId: eventId,
        query: guestQuery,
        child: EventDetailBody(eventId: eventId, padding: padding),
      ),
    );
  }
}

/// Keeps the guest filter and sort of event [eventId] while S49 is open (so a
/// tab switch does not lose them) and, when S49 opens from the guest lookup of
/// S48, shows the Khách mời tab filtered by [query].
class _GuestQueryOpener extends ConsumerStatefulWidget {
  const new({required this.eventId, required this.query, required this.child});

  final String eventId;
  final String? query;
  final Widget child;

  @override
  ConsumerState<_GuestQueryOpener> createState() => _GuestQueryOpenerState();
}

class _GuestQueryOpenerState extends ConsumerState<_GuestQueryOpener> {
  @override
  void initState() {
    super.initState();
    final id = widget.eventId;
    ref
      ..listenManual(eventGuestFilterStateProvider(id), (_, _) {})
      ..listenManual(eventGuestSortStateProvider(id), (_, _) {})
      ..listenManual(eventDetailTabSelectionProvider(id), (_, _) {});
    _applyQuery();
  }

  @override
  void didUpdateWidget(_GuestQueryOpener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) _applyQuery();
  }

  void _applyQuery() {
    final query = widget.query;
    if (query == null || query.isEmpty) return;
    final id = widget.eventId;
    // Providers may not change while the tree is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(eventGuestFilterStateProvider(id).notifier)
          .set(GuestFilter(query: query));
      ref
          .read(eventDetailTabSelectionProvider(id).notifier)
          .select(EventDetailTab.guests);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

enum _DetailMenuAction { edit }

class _EventDetailMenu extends StatelessWidget {
  const new({required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<_DetailMenuAction>(
      key: const ValueKey('event-detail-more'),
      tooltip: l10n.eventsDetailMenu,
      icon: const Icon(Symbols.more_vert_rounded),
      onSelected: (action) => switch (action) {
        _DetailMenuAction.edit => unawaited(
          context.push<void>(AppRoutes.editEvent(eventId)),
        ),
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          key: const ValueKey('event-detail-edit'),
          value: _DetailMenuAction.edit,
          child: Text(l10n.eventsDetailEdit),
        ),
      ],
    );
  }
}

/// The content of S49 for event [eventId]: the header (kind, days, status,
/// venue), the `primary-tabs` Tổng quan · Chi phí · Khách mời and the tab
/// chosen. Overview shows the budget and the planned costs; Chi phí shows the
/// costs (Story 15.3, [EventCostsSlivers]); Khách mời shows the guests
/// (Story 15.4, [EventGuestsSlivers]). On an expanded window the header sits
/// in a column of its
/// own beside the tabs.
///
/// An event that does not exist or is deleted (also by another device)
/// shows "Đám tiệc này không còn" with a button back.
class EventDetailBody extends ConsumerWidget {
  /// Creates the content for event [eventId], keeping [padding] clear of the
  /// bars.
  const new({super.key, required this.eventId, this.padding = EdgeInsets.zero});

  /// The event shown.
  final String eventId;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final event = ref.watch(eventProvider(eventId));
    if (event == null) {
      if (ref.watch(eventsLoadingProvider)) {
        return Padding(
          padding: padding,
          child: const Center(child: CircularProgressIndicator()),
        );
      }
      return EmptyState(
        key: const ValueKey('event-gone'),
        icon: AppDestination.events.icon,
        title: l10n.eventsGoneTitle,
        body: l10n.eventsGoneBody,
        padding: padding,
        action: FilledButton(
          key: const ValueKey('event-gone-back'),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.events);
            }
          },
          child: Text(l10n.eventsGoneBack),
        ),
      );
    }
    final tab = ref.watch(eventDetailTabSelectionProvider(eventId));
    final tabs = PrimaryTabs<EventDetailTab>(
      keyPrefix: 'event',
      tabs: [
        PrimaryTabItem(
          'overview',
          l10n.eventsTabOverview,
          EventDetailTab.overview,
        ),
        PrimaryTabItem('costs', l10n.eventsTabCosts, EventDetailTab.costs),
        PrimaryTabItem('guests', l10n.eventsTabGuests, EventDetailTab.guests),
      ],
      selected: tab,
      onSelect: (value) => ref
          .read(eventDetailTabSelectionProvider(eventId).notifier)
          .select(value),
    );
    final header = EventHeader(event: event);
    final content = _tabSlivers(event, tab);
    final bottom = padding.bottom + AppSpacing.spaceXl;
    if (windowClassOf(context) == WindowClass.expanded) {
      return Padding(
        padding: padding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: SingleChildScrollView(
                key: const ValueKey('event-detail-left'),
                padding: const EdgeInsetsDirectional.only(
                  top: AppSpacing.spaceSmMd,
                  bottom: AppSpacing.spaceXl,
                  end: AppSpacing.spaceLg,
                ),
                child: header,
              ),
            ),
            Expanded(
              flex: 3,
              child: CustomScrollView(
                key: const ValueKey('event-detail-right'),
                slivers: [
                  SliverToBoxAdapter(child: tabs),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSpacing.spaceMd),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.spaceXl),
                    sliver: SliverMainAxisGroup(slivers: content),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return CustomScrollView(
      key: const ValueKey('event-detail-scroll'),
      slivers: [
        SliverPadding(
          padding: padding.copyWith(
            top: padding.top + AppSpacing.spaceSmMd,
            bottom: bottom,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(child: header),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.spaceMd),
              ),
              SliverToBoxAdapter(child: tabs),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.spaceMd),
              ),
              ...content,
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _tabSlivers(Event event, EventDetailTab tab) => switch (tab) {
    EventDetailTab.overview => [EventOverviewSlivers(event: event)],
    EventDetailTab.costs => [EventCostsSlivers(event: event)],
    EventDetailTab.guests => [EventGuestsSlivers(event: event)],
  };
}

/// The top of S49: the kind of [event] with its icon, its days, the `row-tag`
/// of its status and its venue. A tap on the venue row opens a sheet with
/// the vendor notes and notes too.
class EventHeader extends ConsumerWidget {
  /// Creates the header of [event].
  const new({super.key, required this.event});

  /// The event shown.
  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final today = ref.watch(appTodayProvider);
    final status = eventStatusLabel(l10n, eventTimeStatus(event, today));
    final hasMore =
        event.venue.isNotEmpty ||
        event.vendorNotes.isNotEmpty ||
        event.notes.isNotEmpty;
    const radius = BorderRadius.all(Radius.circular(AppRadius.lg));
    final head = Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: Semantics(
        container: true,
        label:
            '${eventKindLabel(l10n, event)}, '
            '${eventDateText(l10n, event, language)}, $status',
        excludeSemantics: true,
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
                children: [
                  Text(
                    eventKindLabel(l10n, event),
                    key: const ValueKey('event-header-kind'),
                    style: AppTypography.labelLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                  Text(
                    eventDateText(l10n, event, language),
                    key: const ValueKey('event-header-dates'),
                    style: AppTypography.bodyMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            RowTag(status),
          ],
        ),
      ),
    );
    final venue = hasMore
        ? Semantics(
            button: true,
            label: event.venue.isEmpty
                ? l10n.eventsInfoMore
                : '${event.venue}, ${l10n.eventsInfoOpen}',
            excludeSemantics: true,
            onTap: () => unawaited(_showInfo(context)),
            child: FocusRing(
              borderRadius: radius,
              child: InkWell(
                key: const ValueKey('event-header-venue'),
                borderRadius: radius,
                onTap: () => unawaited(_showInfo(context)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.spaceMd,
                      vertical: AppSpacing.spaceSm,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Symbols.location_on_rounded,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.spaceMd),
                        Expanded(
                          child: Text(
                            event.venue.isEmpty
                                ? l10n.eventsInfoMore
                                : event.venue,
                            style: AppTypography.bodyMd.copyWith(
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        Icon(
                          Symbols.chevron_right_rounded,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          )
        : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: radius,
        border: Border.all(color: colors.outlineVariant),
        boxShadow: context.appElevation.level1,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              head,
              if (venue != null) ...[
                Divider(
                  height: GroupedListTokens.dividerHeight,
                  thickness: GroupedListTokens.dividerHeight,
                  color: colors.outlineVariant,
                ),
                venue,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showInfo(BuildContext context) => showAppModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _EventInfoSheet(event: event),
  );
}

class _EventInfoSheet extends StatelessWidget {
  const new({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    Widget field(String label, String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelLg.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          Text(
            text.isEmpty ? l10n.eventsInfoEmpty : text,
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
        ],
      ),
    );
    return SingleChildScrollView(
      key: const ValueKey('event-info-sheet'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.spaceMd,
        0,
        AppSpacing.spaceMd,
        AppSpacing.spaceLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
              child: Text(
                l10n.eventsInfoTitle,
                style: AppTypography.headlineSm.copyWith(
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
          field(l10n.eventsFieldVenue, event.venue),
          field(l10n.eventsFieldVendor, event.vendorNotes),
          field(l10n.eventsFieldNotes, event.notes),
        ],
      ),
    );
  }
}

/// The Overview tab of S49 as slivers: the budget, then the planned costs as
/// a lazy group (no amount "spent": that comes with Story 15.5).
class EventOverviewSlivers extends ConsumerWidget {
  /// Creates the tab of [event].
  const new({super.key, required this.event});

  /// The event shown.
  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final budget = event.budget;
    final items = event.budgetItems;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Semantics(
            container: true,
            label: budget == null
                ? '${l10n.eventsFieldBudget}, ${l10n.eventsOverviewBudgetNone}'
                : '${l10n.eventsFieldBudget}, ${formatMoney(budget, language)}',
            excludeSemantics: true,
            child: DecoratedBox(
              key: const ValueKey('event-overview-budget'),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLowest,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadius.lg),
                ),
                border: Border.all(color: colors.outlineVariant),
                boxShadow: context.appElevation.level1,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceMd),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.eventsFieldBudget,
                        style: AppTypography.labelLg.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        budget == null
                            ? l10n.eventsOverviewBudgetNone
                            : formatMoney(budget, language),
                        textAlign: TextAlign.end,
                        style: AppTypography.headlineSm.copyWith(
                          color: budget == null
                              ? colors.onSurfaceVariant
                              : colors.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(
          child: SizedBox(height: GroupedListTokens.groupGap),
        ),
        if (items.isEmpty)
          SliverToBoxAdapter(
            child: Text(
              l10n.eventsOverviewItemsNone,
              key: const ValueKey('event-overview-items-none'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          )
        else
          GroupedRowsSliver(
            title: l10n.eventsBudgetItemsTitle,
            count: items.length,
            idOf: (index) => items[index].id,
            rowBuilder: (context, index) => _BudgetItemRow(
              key: ValueKey('event-overview-item-${items[index].id}'),
              item: items[index],
              language: language,
            ),
          ),
      ],
    );
  }
}

class _BudgetItemRow extends StatelessWidget {
  const new({super.key, required this.item, required this.language});

  final EventBudgetItem item;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final label = item.label.isEmpty ? l10n.eventsBudgetItemsTitle : item.label;
    final amount = formatMoney(item.amount, language);
    return Semantics(
      container: true,
      label: '$label, $amount',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: GroupedListTokens.rowMinHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceMd,
            vertical: AppSpacing.spaceSm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Text(
                amount,
                style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
