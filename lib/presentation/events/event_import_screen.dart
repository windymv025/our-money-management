import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/events/event_import.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/import_export/import_undo.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/events/event_excel_labels.dart';
import 'package:our_money/presentation/events/event_import_controller.dart';
import 'package:our_money/presentation/events/event_import_providers.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/import_export/import_history_view.dart'
    show ImportLeftoversProposal;
import 'package:our_money/presentation/import_export/import_undo_controller.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

final Map<String, NumberFormat> _countFormats = {};

String _count(String locale, int value) =>
    (_countFormats[locale] ??= NumberFormat.decimalPattern(
      locale,
    )).format(value);

/// "Nhập từ Excel" for one event (Story 15.6, FR-65, UX-DR501): a root route
/// outside the navigation shell, behind a [WriteAccessGate] of
/// record_transactions. "Tải file mẫu", "Chọn file đã điền", the preview of
/// the two parts (Khách mời and Chi phí: rows that will be imported, rows
/// skipped as already there, rows with a problem and why), the names the
/// household lacks to map (the owner may create them), and "Nhập N dòng".
/// Nothing is written until that button; it is off with "Cần mạng để nhập
/// file" while offline. While it runs: "Đang nhập 12 / 40 dòng", announced at
/// every 25%. After a stop, "Thử lại" continues without duplicates. The end of
/// an import and the list of imports into the event have "Hoàn tác lần nhập
/// này".
class EventImportScreen extends ConsumerWidget {
  /// Creates the screen for event [eventId].
  const new({super.key, required this.eventId});

  /// The event the rows go to.
  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return FullScreenPage(
      title: l10n.eventsExcelTitle,
      onClose: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.eventDetail(eventId));
        }
      },
      child: WriteAccessGate(
        permission: HouseholdPermission.recordTransactions,
        builder: (context, canWrite) =>
            _EventImportBody(eventId: eventId, canWrite: canWrite),
      ),
    );
  }
}

class _EventImportBody extends ConsumerWidget {
  const new({required this.eventId, required this.canWrite});

  final String eventId;
  final bool canWrite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final exists = ref.watch(
      eventProvider(eventId).select((event) => event != null),
    );
    if (!exists) {
      if (ref.watch(eventsLoadingProvider)) {
        return const Center(child: CircularProgressIndicator());
      }
      return EmptyState(
        key: const ValueKey('event-import-gone'),
        icon: AppDestination.events.icon,
        title: l10n.eventsGoneTitle,
        body: l10n.eventsGoneBody,
      );
    }
    final state = ref.watch(eventImportControllerProvider(eventId));
    final controller = ref.read(
      eventImportControllerProvider(eventId).notifier,
    );
    final online = ref.watch(isOnlineProvider).value ?? true;
    final locale = l10n.localeName;
    ref.listen(eventImportControllerProvider(eventId), (previous, next) {
      if (next.phase != EventImportPhase.importing || next.total == 0) return;
      final before = previous?.phase == EventImportPhase.importing
          ? previous!.written * 4 ~/ next.total
          : 0;
      final now = next.written * 4 ~/ next.total;
      if (now > before) {
        unawaited(
          SemanticsService.sendAnnouncement(
            View.of(context),
            l10n.eventsExcelMilestone('${now * 25}'),
            Directionality.of(context),
          ),
        );
      }
    });
    final errors = state.phase == EventImportPhase.preview
        ? state.plan?.errors ?? const <EventRowError>[]
        : const <EventRowError>[];
    const padding = EdgeInsets.fromLTRB(
      AppSpacing.spaceMd,
      AppSpacing.spaceSm,
      AppSpacing.spaceMd,
      AppSpacing.spaceXl,
    );
    return CustomScrollView(
      key: const ValueKey('event-import-scroll'),
      slivers: [
        SliverPadding(
          padding: padding,
          sliver: SliverToBoxAdapter(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: mediumMaxContentWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.eventsExcelIntro,
                      key: const ValueKey('event-import-intro'),
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    if (state.phase != EventImportPhase.importing)
                      TonalButton(
                        key: const ValueKey('event-import-download-template'),
                        onPressed: () =>
                            unawaited(controller.downloadTemplate(l10n)),
                        child: Text(l10n.eventsExcelMenuTemplate),
                      ),
                    if (state.templateFailed)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          l10n.eventsExcelTemplateFailed,
                          key: const ValueKey('event-import-template-failed'),
                          style: AppTypography.bodyMd.copyWith(
                            color: colors.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.spaceMd),
                    ..._phaseWidgets(
                      context,
                      ref,
                      state,
                      controller,
                      l10n,
                      online: online,
                      locale: locale,
                    ),
                    EventImportUndoStatus(eventId: eventId),
                    if (state.phase == EventImportPhase.idle)
                      EventImportHistory(eventId: eventId, canWrite: canWrite),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (errors.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.symmetric(
              horizontal: padding.left + AppSpacing.spaceXs,
            ),
            sliver: SliverList.builder(
              itemCount: errors.length,
              itemBuilder: (context, index) {
                final error = errors[index];
                final reason = eventImportProblemText(l10n, error.problem);
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.spaceXs,
                  ),
                  child: Text(
                    '${_sheetName(l10n, error.sheet)} · '
                    '${l10n.eventsExcelErrorRow('${error.row}', reason)}',
                    key: ValueKey(
                      'event-import-error-${error.sheet.name}-${error.row}',
                    ),
                    style: AppTypography.bodyMd.copyWith(color: colors.error),
                  ),
                );
              },
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.spaceXl)),
      ],
    );
  }

  List<Widget> _phaseWidgets(
    BuildContext context,
    WidgetRef ref,
    EventImportState state,
    EventImportController controller,
    AppLocalizations l10n, {
    required bool online,
    required String locale,
  }) {
    final colors = context.appColors;
    Widget message(String text, {Key? key, Color? color}) => Semantics(
      liveRegion: true,
      child: Text(
        text,
        key: key,
        style: AppTypography.bodyMd.copyWith(
          color: color ?? colors.onSurfaceVariant,
        ),
      ),
    );
    Widget pick(String label, {Key? key}) => TonalButton(
      key: key ?? const ValueKey('event-import-pick'),
      onPressed: canWrite ? () => unawaited(controller.pickFile(l10n)) : null,
      child: Text(label),
    );
    switch (state.phase) {
      case EventImportPhase.idle:
        return [pick(l10n.eventsExcelPick)];
      case EventImportPhase.reading:
        return [
          const LinearProgressIndicator(),
          const SizedBox(height: AppSpacing.spaceSm),
          message(
            l10n.eventsExcelReading,
            key: const ValueKey('event-import-reading'),
          ),
        ];
      case EventImportPhase.rejected:
        return [
          message(
            state.problem == EventFileProblem.newerVersion
                ? l10n.eventsExcelNewerVersion
                : l10n.eventsExcelWrongFormat,
            key: const ValueKey('event-import-rejected'),
            color: colors.error,
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          pick(l10n.eventsExcelChooseAnother),
        ];
      case EventImportPhase.preview:
        return _preview(
          context,
          ref,
          state,
          controller,
          l10n,
          online: online,
          locale: locale,
        );
      case EventImportPhase.importing:
        return [
          LinearProgressIndicator(
            key: const ValueKey('event-import-progress-bar'),
            value: state.total == 0 ? null : state.written / state.total,
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.eventsExcelProgress(
                _count(locale, state.written),
                _count(locale, state.total),
              ),
              key: const ValueKey('event-import-progress'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ];
      case EventImportPhase.done:
        final batchId = state.batchId;
        return [
          message(
            l10n.eventsExcelDone(
              _count(locale, state.guestTotal),
              _count(locale, state.costTotal),
            ),
            key: const ValueKey('event-import-done'),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          if (batchId != null)
            _UndoButton(
              key: const ValueKey('event-import-undo-current'),
              eventId: eventId,
              batchId: batchId,
              canWrite: canWrite,
            ),
          const SizedBox(height: AppSpacing.spaceSm),
          FilledButton(
            key: const ValueKey('event-import-finish'),
            onPressed: controller.reset,
            child: Text(l10n.eventsExcelDoneAction),
          ),
        ];
      case EventImportPhase.interrupted || EventImportPhase.failed:
        final interrupted = state.phase == EventImportPhase.interrupted;
        final written = _count(locale, state.written);
        final total = _count(locale, state.total);
        return [
          message(
            interrupted
                ? l10n.eventsExcelInterrupted(written, total)
                : l10n.eventsExcelFailed(written, total),
            key: const ValueKey('event-import-stopped'),
            color: colors.error,
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          FilledButton(
            key: const ValueKey('event-import-retry'),
            onPressed: online && canWrite
                ? () => unawaited(controller.start(l10n))
                : null,
            child: Text(l10n.eventsExcelRetry),
          ),
          if (!online) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            message(l10n.eventsExcelOfflineReason),
          ],
        ];
    }
  }

  List<Widget> _preview(
    BuildContext context,
    WidgetRef ref,
    EventImportState state,
    EventImportController controller,
    AppLocalizations l10n, {
    required bool online,
    required String locale,
  }) {
    final plan = state.plan;
    if (plan == null) return const [];
    final colors = context.appColors;
    final canCreate =
        ref.watch(currentHouseholdProvider).value?.role == HouseholdRole.owner;
    final options = ref.watch(eventImportOptionsProvider);
    final accounts = options.accounts;
    final tops = options.categories;
    final children = options.subcategories;
    Widget line(String text, {Key? key, Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: Text(
        text,
        key: key,
        style: AppTypography.bodyMd.copyWith(color: color ?? colors.onSurface),
      ),
    );
    List<Widget> section(EventSheet sheet, int rows, int duplicates) => [
      _Heading(
        _sheetName(l10n, sheet),
        key: ValueKey('event-import-${sheet.name}-heading'),
      ),
      line(
        l10n.eventsExcelPreviewRows(_count(locale, rows)),
        key: ValueKey('event-import-${sheet.name}-rows'),
      ),
      if (duplicates > 0)
        line(
          l10n.eventsExcelPreviewDuplicates(_count(locale, duplicates)),
          key: ValueKey('event-import-${sheet.name}-duplicates'),
        ),
      if (plan.errorsOf(sheet).isNotEmpty)
        line(
          l10n.eventsExcelPreviewErrors(
            _count(locale, plan.errorsOf(sheet).length),
          ),
          key: ValueKey('event-import-${sheet.name}-errors'),
          color: colors.error,
        ),
    ];
    final createLabel = canCreate
        ? l10n.eventsExcelMapCreate
        : l10n.eventsExcelMapChoose;
    return [
      _Heading(l10n.eventsExcelPreviewHeading),
      ...section(EventSheet.guests, plan.guestCount, plan.guestDuplicates),
      if (plan.newRelations.isNotEmpty)
        line(
          l10n.eventsExcelNewRelations(plan.newRelations.join(', ')),
          key: const ValueKey('event-import-new-relations'),
          color: colors.onSurfaceVariant,
        ),
      ...section(EventSheet.costs, plan.costCount, plan.costDuplicates),
      if (plan.unmatchedAccounts.isNotEmpty) ...[
        _Heading(l10n.eventsExcelAccountsHeading),
        for (final entry in plan.unmatchedAccounts)
          _MappingRow(
            key: ValueKey('event-import-map-account-${entry.key}'),
            label: entry.name,
            helper: l10n.eventsExcelMapTo(entry.name),
            selected: state.mapping.accounts[entry.key],
            createLabel: createLabel,
            options: accounts,
            onChanged: (id) => controller.mapAccount(entry.key, id, l10n),
          ),
      ],
      if (plan.unmatchedCategories.isNotEmpty) ...[
        _Heading(l10n.eventsExcelCategoriesHeading),
        for (final entry in plan.unmatchedCategories)
          _MappingRow(
            key: ValueKey('event-import-map-category-${entry.key}'),
            label: entry.parentName == null
                ? entry.name
                : l10n.eventsExcelSubcategoryOf(entry.name, entry.parentName!),
            helper: l10n.eventsExcelMapTo(entry.name),
            selected: state.mapping.categories[entry.key],
            createLabel: createLabel,
            options: entry.parentName == null ? tops : children,
            onChanged: (id) => controller.mapCategory(entry.key, id, l10n),
          ),
      ],
      if (!canCreate &&
          (plan.unmatchedAccounts.isNotEmpty ||
              plan.unmatchedCategories.isNotEmpty))
        line(
          l10n.eventsExcelCannotCreate,
          key: const ValueKey('event-import-cannot-create'),
          color: colors.onSurfaceVariant,
        ),
      const SizedBox(height: AppSpacing.spaceMd),
      if (!plan.hasRows)
        line(
          l10n.eventsExcelNothing,
          key: const ValueKey('event-import-nothing'),
          color: colors.onSurfaceVariant,
        ),
      FilledButton(
        key: const ValueKey('event-import-run'),
        onPressed: online && canWrite && plan.hasRows
            ? () => unawaited(controller.start(l10n))
            : null,
        child: Text(l10n.eventsExcelRun(_count(locale, plan.plan.rowCount))),
      ),
      if (!online) ...[
        const SizedBox(height: AppSpacing.spaceXs),
        Text(
          l10n.eventsExcelOfflineReason,
          key: const ValueKey('event-import-offline-reason'),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      ],
      const SizedBox(height: AppSpacing.spaceSm),
      TonalButton(
        key: const ValueKey('event-import-choose-another'),
        onPressed: canWrite ? () => unawaited(controller.pickFile(l10n)) : null,
        child: Text(l10n.eventsExcelChooseAnother),
      ),
    ];
  }
}

String _sheetName(AppLocalizations l10n, EventSheet sheet) => switch (sheet) {
  EventSheet.guests => l10n.eventsExcelSheetGuests,
  EventSheet.costs => l10n.eventsExcelSheetCosts,
};

class _Heading extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: AppSpacing.spaceSm,
      bottom: AppSpacing.spaceXs,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppTypography.labelMd.copyWith(
          color: context.appColors.onSurfaceVariant,
        ),
      ),
    ),
  );
}

/// A name of the file the household lacks and the choice for it: created
/// (the owner), or mapped to one of [options] (ID and name).
class _MappingRow extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.helper,
    required this.selected,
    required this.createLabel,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String helper;
  final String? selected;
  final String createLabel;
  final List<(String, String)> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodyMd.copyWith(
              color: context.appColors.onSurface,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.spaceSm),
        Semantics(
          label: helper,
          child: DropdownButton<String?>(
            value: options.any((option) => option.$1 == selected)
                ? selected
                : null,
            onChanged: onChanged,
            items: [
              DropdownMenuItem<String?>(child: Text(createLabel)),
              for (final (id, name) in options)
                DropdownMenuItem<String?>(value: id, child: Text(name)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// "Hoàn tác lần nhập này" for import [batchId]: asks first, naming how many
/// Khách mời and Chi will be deleted; needs the network.
class _UndoButton extends ConsumerWidget {
  const new({
    super.key,
    required this.eventId,
    required this.batchId,
    required this.canWrite,
  });

  final String eventId;
  final String batchId;
  final bool canWrite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final online = ref.watch(isOnlineProvider).value ?? true;
    final batch = ref.watch(eventImportBatchProvider(eventId, batchId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TonalButton(
          onPressed: batch != null && online && canWrite
              ? () => unawaited(_confirmUndo(context, ref, batch))
              : null,
          child: Text(l10n.eventsExcelUndoAction),
        ),
        if (!online)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: Text(
              l10n.eventsExcelUndoOfflineReason,
              style: AppTypography.bodyMd.copyWith(
                color: context.appColors.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}

Future<void> _confirmUndo(
  BuildContext context,
  WidgetRef ref,
  ImportBatchSummary batch,
) async {
  final l10n = AppLocalizations.of(context);
  final locale = l10n.localeName;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.eventsExcelUndoConfirmTitle),
      content: Text(
        l10n.eventsExcelUndoConfirmBody(
          _count(locale, batch.guestCount),
          _count(locale, batch.transactionCount),
        ),
        key: const ValueKey('event-import-undo-confirm-body'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const ValueKey('event-import-undo-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.eventsExcelUndoAction),
        ),
      ],
    ),
  );
  if (confirmed ?? false) {
    unawaited(
      ref.read(importUndoControllerProvider.notifier).undo(batch.batchId),
    );
  }
}

/// The progress, the stop and the proposal of an undo that runs (Story 9.4),
/// in the words of the event import; nothing while no undo runs.
class EventImportUndoStatus extends ConsumerWidget {
  /// Creates the status for event [eventId].
  const new({super.key, required this.eventId});

  /// The event the screen is for.
  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final undo = ref.watch(importUndoControllerProvider);
    final controller = ref.read(importUndoControllerProvider.notifier);
    final online = ref.watch(isOnlineProvider).value ?? true;
    final locale = l10n.localeName;
    ref.listen(importUndoControllerProvider, (previous, next) {
      if (next.phase != ImportUndoPhase.running || next.total == 0) return;
      final before = previous?.phase == ImportUndoPhase.running
          ? previous!.done * 4 ~/ next.total
          : 0;
      if (next.done * 4 ~/ next.total > before) {
        unawaited(
          SemanticsService.sendAnnouncement(
            View.of(context),
            l10n.eventsExcelUndoProgress(
              _count(locale, next.done),
              _count(locale, next.total),
            ),
            Directionality.of(context),
          ),
        );
      }
    });
    Widget message(String text, {Key? key, Color? color}) => Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
        child: Text(
          text,
          key: key,
          style: AppTypography.bodyMd.copyWith(
            color: color ?? colors.onSurfaceVariant,
          ),
        ),
      ),
    );
    switch (undo.phase) {
      case ImportUndoPhase.idle:
        return const SizedBox.shrink();
      case ImportUndoPhase.running:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(
              key: const ValueKey('event-import-undo-bar'),
              value: undo.total == 0 ? null : undo.done / undo.total,
            ),
            message(
              l10n.eventsExcelUndoProgress(
                _count(locale, undo.done),
                _count(locale, undo.total),
              ),
              key: const ValueKey('event-import-undo-progress'),
            ),
          ],
        );
      case ImportUndoPhase.offline || ImportUndoPhase.failed:
        final done = _count(locale, undo.done);
        final total = _count(locale, undo.total);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            message(
              undo.phase == ImportUndoPhase.offline
                  ? l10n.eventsExcelUndoInterrupted(done, total)
                  : l10n.eventsExcelUndoFailed(done, total),
              key: const ValueKey('event-import-undo-stopped'),
              color: colors.error,
            ),
            FilledButton(
              key: const ValueKey('event-import-undo-retry'),
              onPressed: online
                  ? () => unawaited(controller.undo(undo.batchId!))
                  : null,
              child: Text(l10n.eventsExcelRetry),
            ),
            if (!online) message(l10n.eventsExcelUndoOfflineReason),
            TextButton(
              key: const ValueKey('event-import-undo-give-up'),
              onPressed: controller.dismiss,
              child: Text(l10n.commonCancel),
            ),
          ],
        );
      case ImportUndoPhase.proposing:
        return ImportLeftoversProposal(state: undo);
    }
  }
}

/// The imports into event [eventId] that still have live records (guests and
/// costs together, Story 9.4 and 15.6), the newest first, each with "Hoàn tác
/// lần nhập này".
class EventImportHistory extends ConsumerWidget {
  /// Creates the list for event [eventId].
  const new({super.key, required this.eventId, required this.canWrite});

  /// The event the screen is for.
  final String eventId;

  /// Whether the member may undo.
  final bool canWrite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final online = ref.watch(isOnlineProvider).value ?? true;
    final batches = ref.watch(eventImportBatchesProvider(eventId)).batches;
    final undoing = ref.watch(
      importUndoControllerProvider.select(
        (state) => state.phase != ImportUndoPhase.idle,
      ),
    );
    if (batches.isEmpty || undoing) return const SizedBox.shrink();
    final locale = l10n.localeName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.spaceMd,
            bottom: AppSpacing.spaceXs,
          ),
          child: Semantics(
            header: true,
            child: Text(
              l10n.eventsExcelHistoryHeading,
              style: AppTypography.labelMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
        for (final batch in batches)
          ListTile(
            key: ValueKey('event-import-batch-${batch.batchId}'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              l10n.eventsExcelHistoryRow(
                _count(locale, batch.guestCount),
                _count(locale, batch.transactionCount),
              ),
            ),
            subtitle: Text(
              l10n.eventsExcelHistoryAt(
                DateFormat.yMd(locale).format(batch.importedAt.toLocal()),
              ),
            ),
            trailing: TextButton(
              key: ValueKey('event-import-undo-${batch.batchId}'),
              onPressed: online && canWrite
                  ? () => unawaited(_confirmUndo(context, ref, batch))
                  : null,
              child: Text(l10n.eventsExcelUndoAction),
            ),
          ),
        if (!online)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: Text(
              l10n.eventsExcelUndoOfflineReason,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
