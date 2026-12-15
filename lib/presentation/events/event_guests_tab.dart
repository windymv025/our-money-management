import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/guest_list.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/events/grouped_rows_sliver.dart';
import 'package:our_money/presentation/events/guest_labels.dart';
import 'package:our_money/presentation/events/guest_sheet.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Least height of a guest row.
const double guestRowMinHeight = 64;

/// The Khách mời tab of S49 (Story 15.4), as slivers: the strip "N Khách
/// mời · M người dự · tổng Tiền mừng" with "Thêm Khách mời" (for those who
/// may record), the search box, the `filter-chip`s Quan hệ and Có đến, the
/// sort, and the guests as a lazy list of [GuestRow]s (on an expanded window
/// a table whose column titles sort it). With no guest it is an
/// `EmptyState`; with a filter that keeps none, a "no match" one.
///
/// A viewer or a locked recorder reads, searches and filters; they get no
/// add button, no edit and no delete.
class EventGuestsSlivers extends ConsumerWidget {
  /// Creates the tab of [event].
  const new({super.key, required this.event});

  /// The event shown.
  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(eventGuestsViewProvider(event.id));
    if (view == null) return const SliverToBoxAdapter(child: SizedBox());
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final canWrite = ref.watch(canWriteEventsProvider);
    final table = windowClassOf(context) == WindowClass.expanded;
    void add() => unawaited(showGuestSheet(context, eventId: event.id));
    final addButton = canWrite
        ? TonalButton(
            key: const ValueKey('event-guests-add'),
            onPressed: add,
            child: Text(l10n.eventsGuestsAdd),
          )
        : null;
    if (view.total == 0) {
      return SliverToBoxAdapter(
        child: EmptyState(
          key: const ValueKey('event-guests-empty'),
          icon: Symbols.group_rounded,
          title: l10n.eventsGuestsEmptyTitle,
          body: l10n.eventsGuestsEmptyBody,
          action: addButton,
        ),
      );
    }
    final guests = view.guests;
    final goldNames = ref.watch(householdGoldNamesProvider);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: _SummaryCard(
            summary: view.summary,
            language: language,
            goldNames: goldNames,
            action: addButton,
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.spaceMd)),
        SliverToBoxAdapter(
          child: GuestControls(eventId: event.id, relations: view.relations),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.spaceMd)),
        if (guests.isEmpty)
          SliverToBoxAdapter(child: _NoMatch(eventId: event.id))
        else ...[
          if (table) SliverToBoxAdapter(child: _TableHeader(eventId: event.id)),
          GroupedRowsSliver(
            count: guests.length,
            idOf: (index) => guests[index].id,
            rowBuilder: (context, index) => GuestRow(
              key: ValueKey('event-guest-${guests[index].id}'),
              guest: guests[index],
              language: language,
              canWrite: canWrite,
              table: table,
              goldName: _goldNameOf(guests[index], goldNames),
            ),
          ),
        ],
      ],
    );
  }
}

String? _goldNameOf(EventGuest guest, Map<String, String> names) {
  final gold = guest.giftGold;
  return gold == null ? null : names[gold.currency];
}

class _SummaryCard extends StatelessWidget {
  const new({
    required this.summary,
    required this.language,
    required this.goldNames,
    required this.action,
  });

  final GuestSummary summary;
  final AppLanguage language;
  final Map<String, String> goldNames;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final text = l10n.eventsGuestsSummary(
      summary.guestCount,
      summary.attendeeCount,
      formatMoney(summary.giftTotal, language),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              container: true,
              label: text,
              excludeSemantics: true,
              child: Text(
                text,
                key: const ValueKey('event-guests-summary'),
                style: AppTypography.labelLg.copyWith(color: colors.onSurface),
              ),
            ),
            for (final gold in summary.goldTotals)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
                child: Semantics(
                  container: true,
                  label: l10n.eventsGuestsSummaryGold(
                    guestGoldSpoken(
                      l10n,
                      language,
                      gold,
                      goldNames[gold.currency],
                    ),
                  ),
                  excludeSemantics: true,
                  child: Text(
                    l10n.eventsGuestsSummaryGold(
                      guestGoldText(
                        l10n,
                        language,
                        gold,
                        goldNames[gold.currency],
                      ),
                    ),
                    key: ValueKey('event-guests-summary-gold-${gold.currency}'),
                    style: AppTypography.bodyMd.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
            if (action != null) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              Align(alignment: AlignmentDirectional.centerStart, child: action),
            ],
          ],
        ),
      ),
    );
  }
}

class _NoMatch extends ConsumerWidget {
  const new({required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      key: const ValueKey('event-guests-no-match'),
      icon: Symbols.search_off_rounded,
      title: l10n.eventsGuestsNoMatchTitle,
      body: l10n.eventsGuestsNoMatchBody,
      action: TonalButton(
        key: const ValueKey('event-guests-clear'),
        onPressed: () => ref
            .read(eventGuestFilterStateProvider(eventId).notifier)
            .set(const GuestFilter()),
        child: Text(l10n.eventsGuestsClearFilters),
      ),
    );
  }
}

/// The search box, the two `filter-chip`s (Quan hệ, Có đến) and the sort of
/// the guest list of event [eventId].
class GuestControls extends ConsumerStatefulWidget {
  /// Creates the controls; [relations] are the ones the guests use.
  const new({super.key, required this.eventId, required this.relations});

  /// The event whose list the controls narrow.
  final String eventId;

  /// The relations the event's guests use.
  final List<String> relations;

  @override
  ConsumerState<GuestControls> createState() => _GuestControlsState();
}

class _GuestControlsState extends ConsumerState<GuestControls> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(
      text: ref.read(eventGuestFilterStateProvider(widget.eventId)).query,
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  GuestFilter get _filter =>
      ref.read(eventGuestFilterStateProvider(widget.eventId));

  void _setFilter(GuestFilter filter) => ref
      .read(eventGuestFilterStateProvider(widget.eventId).notifier)
      .set(filter);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final filter = ref.watch(eventGuestFilterStateProvider(widget.eventId));
    final sort = ref.watch(eventGuestSortStateProvider(widget.eventId));
    ref.listen(eventGuestFilterStateProvider(widget.eventId), (_, next) {
      if (_search.text != next.query) _search.text = next.query;
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('event-guests-search'),
          controller: _search,
          onChanged: (text) => _setFilter(_filter.copyWith(query: text)),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: l10n.eventsGuestsSearch,
            prefixIcon: const Icon(Symbols.search_rounded),
            suffixIcon: filter.query.isEmpty
                ? null
                : IconButton(
                    key: const ValueKey('event-guests-search-clear'),
                    tooltip: l10n.eventsLookupClear,
                    onPressed: () => _setFilter(_filter.copyWith(query: '')),
                    icon: const Icon(Symbols.close_rounded),
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceXs,
          children: [
            _MenuChip<String?>(
              key: const ValueKey('event-guests-filter-relation'),
              label: filter.relation == null
                  ? l10n.eventsGuestsFilterRelation
                  : '${l10n.eventsGuestsFilterRelation}: ${filter.relation}',
              active: filter.relation != null,
              items: [
                (null, l10n.eventsGuestsFilterAll),
                for (final relation in widget.relations) (relation, relation),
              ],
              onSelected: (value) => _setFilter(
                value == null
                    ? _filter.copyWith(clearRelation: true)
                    : _filter.copyWith(relation: value),
              ),
            ),
            _MenuChip<GuestAttendance?>(
              key: const ValueKey('event-guests-filter-attendance'),
              label: filter.attendance == null
                  ? l10n.eventsGuestsFilterAttendance
                  : '${l10n.eventsGuestsFilterAttendance}: '
                        '${guestAttendanceLabel(l10n, filter.attendance!)}',
              active: filter.attendance != null,
              items: [
                (null, l10n.eventsGuestsFilterAll),
                for (final value in GuestAttendance.values)
                  (value, guestAttendanceLabel(l10n, value)),
              ],
              onSelected: (value) => _setFilter(
                value == null
                    ? _filter.copyWith(clearAttendance: true)
                    : _filter.copyWith(attendance: value),
              ),
            ),
            _MenuChip<GuestSort>(
              key: const ValueKey('event-guests-sort'),
              label: '${l10n.eventsGuestsSort}: ${guestSortLabel(l10n, sort)}',
              active: false,
              icon: Symbols.sort_rounded,
              items: [
                for (final value in GuestSort.values)
                  (value, guestSortLabel(l10n, value)),
              ],
              onSelected: (value) => ref
                  .read(eventGuestSortStateProvider(widget.eventId).notifier)
                  .set(value),
            ),
          ],
        ),
      ],
    );
  }
}

/// A pill that opens a menu of [items] (value, text); [active] marks a
/// filter that narrows the list.
class _MenuChip<T> extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.active,
    required this.items,
    required this.onSelected,
    this.icon = Symbols.arrow_drop_down_rounded,
  });

  final String label;
  final bool active;
  final List<(T, String)> items;
  final ValueChanged<T> onSelected;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final background = active
        ? colors.primaryContainer
        : colors.surfaceContainerLowest;
    final foreground = active
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    return PopupMenuButton<int>(
      tooltip: label,
      onSelected: (index) => onSelected(items[index].$1),
      itemBuilder: (_) => [
        for (var i = 0; i < items.length; i++)
          PopupMenuItem(value: i, child: Text(items[i].$2)),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: background,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadius.full),
              ),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.spaceMd,
                end: AppSpacing.spaceSm,
                top: AppSpacing.spaceSm,
                bottom: AppSpacing.spaceSm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLg.copyWith(color: foreground),
                    ),
                  ),
                  Icon(icon, size: 20, color: foreground),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The titles of the table of an expanded window: Tên · Quan hệ · Tiền mừng.
/// A tap sorts by the column.
class _TableHeader extends ConsumerWidget {
  const new({required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final sort = ref.watch(eventGuestSortStateProvider(eventId));
    Widget title(
      GuestSort value,
      int flex, {
      TextAlign align = TextAlign.start,
    }) => Expanded(
      flex: flex,
      child: Semantics(
        button: true,
        selected: sort == value,
        label: guestSortLabel(l10n, value),
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('event-guests-column-${value.name}'),
          onTap: () => ref
              .read(eventGuestSortStateProvider(eventId).notifier)
              .set(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Align(
              alignment: align == TextAlign.end
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: Text(
                guestSortLabel(l10n, value),
                style: AppTypography.labelLg.copyWith(
                  color: sort == value
                      ? colors.onSurface
                      : colors.onSurfaceVariant,
                  fontWeight: sort == value ? FontWeight.w700 : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceMd),
      child: Row(
        children: [
          title(GuestSort.name, 4),
          title(GuestSort.relation, 3),
          const Spacer(flex: 3),
          title(GuestSort.gift, 3, align: TextAlign.end),
          const SizedBox(width: AppSpacing.minTouchTarget),
        ],
      ),
    );
  }
}

enum _RowAction { delete }

/// One guest (`guest-row`): the name with the people who come along, "relation
/// · attendance · how the gift came", the in-kind gift with a `redeem` icon,
/// and the gift money. A tap opens S51 to change it; a long press (a ⋮ menu
/// in the table) offers "Xoá". A viewer gets none of these. Everything comes
/// through the constructor: the row watches nothing.
class GuestRow extends StatelessWidget {
  /// Creates the row of [guest].
  const new({
    super.key,
    required this.guest,
    required this.language,
    required this.canWrite,
    this.table = false,
    this.goldName,
  });

  /// The guest shown.
  final EventGuest guest;

  /// The language of the amounts.
  final AppLanguage language;

  /// Whether the member may change and delete guests.
  final bool canWrite;

  /// Whether the row is a line of the table of an expanded window.
  final bool table;

  /// The name of the gold type of the guest's gold, or `null` when the guest
  /// gave none or the type is not known.
  final String? goldName;

  void _edit(BuildContext context) =>
      unawaited(showGuestSheet(context, eventId: guest.eventId, guest: guest));

  Future<void> _menu(BuildContext context, Offset? at) async {
    final l10n = AppLocalizations.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final origin = at ?? box.localToGlobal(Offset.zero);
    final selected = await showMenu<_RowAction>(
      context: context,
      position: RelativeRect.fromLTRB(
        origin.dx,
        origin.dy,
        origin.dx + 1,
        origin.dy + 1,
      ),
      items: [
        PopupMenuItem(
          key: const ValueKey('event-guest-menu-delete'),
          value: _RowAction.delete,
          child: Text(l10n.eventsGuestDelete),
        ),
      ],
    );
    if (selected == _RowAction.delete && context.mounted) {
      await deleteGuestWithUndo(context, guest);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final attendance = guestAttendanceLongLabel(l10n, guest.attendance);
    final via = guest.giftVia;
    final inKind = guest.giftInKind;
    final money = formatMoney(guest.gift, language);
    final gold = guest.giftGold;
    final detail = [
      if (guest.relation.isNotEmpty) guest.relation,
      attendance,
      if (via != null) giftViaLabel(l10n, via),
      if (gold != null) guestGoldText(l10n, language, gold, goldName),
    ].join(' · ');
    final spoken = [
      l10n.eventsGuestRowSpoken(
        guest.name,
        guest.relation.isEmpty ? '-' : guest.relation,
        money,
        attendance,
      ),
      if (guest.companions > 0) l10n.eventsGuestCompanions(guest.companions),
      if (gold != null) guestGoldSpoken(l10n, language, gold, goldName),
      if (inKind != null && inKind.isNotEmpty)
        l10n.eventsGuestInKindRow(inKind),
    ].join(', ');
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final name = Text(
      guest.companions > 0
          ? '${guest.name} · ${l10n.eventsGuestCompanions(guest.companions)}'
          : guest.name,
      style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
    );
    final detailLine = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.spaceSm,
      children: [
        Text(
          detail,
          style: AppTypography.bodySm.copyWith(color: colors.onSurfaceVariant),
        ),
        if (inKind != null && inKind.isNotEmpty)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Symbols.redeem_rounded,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.spaceXs),
              Flexible(
                child: Text(
                  inKind,
                  style: AppTypography.bodySm.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
    final amount = MoneyText(
      guest.gift,
      language: language,
      style: AppTypography.currencyBody,
    );
    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceMd,
        vertical: AppSpacing.spaceSm,
      ),
      child: table
          ? Row(
              children: [
                Expanded(flex: 4, child: name),
                Expanded(flex: 6, child: detailLine),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: amount,
                  ),
                ),
                SizedBox(
                  width: AppSpacing.minTouchTarget,
                  child: canWrite
                      ? Builder(
                          builder: (context) => IconButton(
                            key: ValueKey('event-guest-more-${guest.id}'),
                            tooltip: l10n.eventsGuestRowMenu,
                            onPressed: () => unawaited(_menu(context, null)),
                            icon: const Icon(Symbols.more_vert_rounded),
                          ),
                        )
                      : null,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [name, detailLine],
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                amount,
              ],
            ),
    );
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: guestRowMinHeight),
      child: content,
    );
    if (!canWrite) {
      return Semantics(
        container: true,
        label: spoken,
        excludeSemantics: true,
        child: row,
      );
    }
    return Builder(
      builder: (context) => Semantics(
        label: spoken,
        button: true,
        onTap: () => _edit(context),
        onLongPress: () => unawaited(_menu(context, null)),
        excludeSemantics: true,
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () => _edit(context),
            onLongPress: () => unawaited(_menu(context, null)),
            child: row,
          ),
        ),
      ),
    );
  }
}

/// Deletes [guest] (a soft delete) and offers "Hoàn tác" for 5 seconds.
Future<void> deleteGuestWithUndo(BuildContext context, EventGuest guest) async {
  final container = ProviderScope.containerOf(context);
  final useCases = container.read(eventGuestUseCasesProvider);
  final snapshot = container.read(ledgerStoreProvider)?.current.snapshot;
  if (useCases == null || snapshot == null) return;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final result = await useCases.delete(snapshot: snapshot, id: guest.id);
  if (result case Err(:final error)) {
    _showFailure(messenger, l10n, error);
    return;
  }
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('event-guest-deleted'),
        persist: false,
        duration: const Duration(seconds: 5),
        content: Text(l10n.eventsGuestDeleted(guest.name)),
        action: SnackBarAction(
          label: l10n.eventsGuestUndo,
          onPressed: () {
            final current = container
                .read(ledgerStoreProvider)
                ?.current
                .snapshot;
            if (current == null) return;
            unawaited(() async {
              final restored = await useCases.restore(
                snapshot: current,
                id: guest.id,
              );
              if (restored case Err(:final error)) {
                _showFailure(messenger, l10n, error);
              }
            }());
          },
        ),
      ),
    );
}

void _showFailure(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  Failure failure,
) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, failure))));
}
