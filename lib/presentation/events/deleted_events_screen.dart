import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/trash.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/events/event_labels.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/events/grouped_rows_sliver.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// "Đám tiệc đã xoá" (Story 15.2): a root route outside the navigation shell
/// ([FullScreenPage], ✕), behind a [WriteAccessGate] of record_transactions.
/// It lists the deleted events that can still be restored (the latest
/// delete first, a lazy group): their name, kind and days, and how many days
/// are left. Owners and recorders without a lock get "Khôi phục" on each;
/// viewers and locked recorders only read.
///
/// Restoring asks nothing, says "Đã khôi phục {tên}." and the event leaves
/// the list; a failure shows in a snackbar. A progress ring shows until the
/// ledger has loaded; with nothing deleted an empty state says so.
class DeletedEventsScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final body = ref.watch(eventsLoadingProvider)
        ? const Center(child: CircularProgressIndicator())
        : WriteAccessGate(
            permission: HouseholdPermission.recordTransactions,
            builder: (context, canWrite) =>
                _DeletedEventsList(canRestore: canWrite),
          );
    return FullScreenPage(
      title: l10n.eventsDeletedTitle,
      onClose: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.events);
        }
      },
      child: body,
    );
  }
}

class _DeletedEventsList extends ConsumerWidget {
  const new({required this.canRestore});

  final bool canRestore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final events = ref.watch(deletedEventListProvider).events;
    if (events.isEmpty) {
      return EmptyState(
        key: const ValueKey('deleted-events-empty'),
        icon: AppDestination.events.icon,
        title: l10n.eventsDeletedEmptyTitle,
        body: l10n.eventsDeletedEmptyBody,
      );
    }
    final language = ref.watch(appLanguageProvider);
    final now = ref.watch(appClockProvider)();
    final margin = windowClassOf(context).margin;
    return CustomScrollView(
      key: const ValueKey('deleted-events-list'),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            margin,
            AppSpacing.spaceMd,
            margin,
            AppSpacing.spaceXl,
          ),
          sliver: SliverConstrainedCrossAxis(
            maxExtent: mediumMaxContentWidth,
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
                    child: Text(
                      l10n.eventsDeletedIntro,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                GroupedRowsSliver(
                  count: events.length,
                  idOf: (index) => events[index].id,
                  rowBuilder: (context, index) => DeletedEventRow(
                    key: ValueKey('deleted-event-${events[index].id}'),
                    event: events[index],
                    daysLeft: eventRestoreDaysLeft(events[index], now),
                    language: language,
                    canRestore: canRestore,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One row of "Đám tiệc đã xoá": the deleted [event] with its kind, days and
/// the [daysLeft] to restore it, and "Khôi phục" when [canRestore].
class DeletedEventRow extends ConsumerStatefulWidget {
  /// Creates the row of [event].
  const new({
    super.key,
    required this.event,
    required this.daysLeft,
    required this.language,
    required this.canRestore,
  });

  /// The deleted event.
  final Event event;

  /// The days left to restore it.
  final int daysLeft;

  /// The language of the dates.
  final AppLanguage language;

  /// Whether the user may restore it now.
  final bool canRestore;

  @override
  ConsumerState<DeletedEventRow> createState() => _DeletedEventRowState();
}

class _DeletedEventRowState extends ConsumerState<DeletedEventRow> {
  bool _restoring = false;

  Future<void> _restore() async {
    if (_restoring) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final id = widget.event.id;
    final name = widget.event.name;
    final useCases = ref.read(eventUseCasesProvider);
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    final now = ref.read(appClockProvider)();
    setState(() => _restoring = true);
    final Result<void, Failure> result;
    if (useCases == null || snapshot == null) {
      result = const Err(NotFoundFailure());
    } else {
      result = await useCases.restore(snapshot: snapshot, id: id, now: now);
    }
    if (mounted) setState(() => _restoring = false);
    final message = switch (result) {
      Ok() => (
        const ValueKey('event-restored-snackbar'),
        l10n.eventsRestored(name),
      ),
      Err(:final error) => (
        const ValueKey('event-restore-failed-snackbar'),
        failureMessage(l10n, error),
      ),
    };
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(key: message.$1, content: Text(message.$2)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final event = widget.event;
    final secondary = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final onPressed = widget.canRestore && !_restoring
        ? () => unawaited(_restore())
        : null;
    return ConstrainedBox(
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
            MergeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      eventTypeIcon(event.eventType),
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceMd),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.name,
                    style: AppTypography.bodyLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                  Text(
                    eventSubtitle(l10n, event, widget.language),
                    style: secondary,
                  ),
                  Text(
                    l10n.eventsDeletedDaysLeft(widget.daysLeft),
                    key: ValueKey('deleted-event-days-${event.id}'),
                    style: secondary,
                  ),
                ],
              ),
            ),
            if (widget.canRestore)
              Semantics(
                button: true,
                enabled: onPressed != null,
                label: l10n.eventsRestoreLabel(event.name),
                excludeSemantics: true,
                onTap: onPressed,
                child: TextButton.icon(
                  key: ValueKey('deleted-event-restore-${event.id}'),
                  onPressed: onPressed,
                  icon: const Icon(Symbols.restore_rounded),
                  label: Text(l10n.trashRestore),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
