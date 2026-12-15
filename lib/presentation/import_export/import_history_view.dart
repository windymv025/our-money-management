import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/import_export/import_undo.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/import_export/import_undo_controller.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The past imports of the household on S35 with "Hoàn tác" (Story 9.4,
/// AD-25): each row says how many transactions it holds and what dates they
/// cover; undoing asks first, naming how many will be deleted, needs the
/// network, and afterwards proposes deleting the accounts and categories the
/// import left with no transaction.
class ImportHistoryView extends ConsumerWidget {
  /// Creates the view.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final undo = ref.watch(importUndoControllerProvider);
    final controller = ref.read(importUndoControllerProvider.notifier);
    final online = ref.watch(isOnlineProvider).value ?? true;
    final batches = importBatchesOf(ref.watch(bookSnapshotProvider));
    final locale = l10n.localeName;
    String count(int value) =>
        NumberFormat.decimalPattern(locale).format(value);
    String date(CalendarDay day) =>
        DateFormat.yMd(locale).format(DateTime(day.year, day.month, day.day));
    ref.listen(importUndoControllerProvider, (previous, next) {
      if (next.phase != ImportUndoPhase.running || next.total == 0) return;
      final before = previous?.phase == ImportUndoPhase.running
          ? previous!.done * 4 ~/ next.total
          : 0;
      if (next.done * 4 ~/ next.total > before) {
        unawaited(
          SemanticsService.sendAnnouncement(
            View.of(context),
            l10n.importUndoProgress(count(next.done), count(next.total)),
            Directionality.of(context),
          ),
        );
      }
    });
    Widget message(String text, {Key? key, Color? color}) => Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceSm,
          vertical: AppSpacing.spaceXs,
        ),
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
      case ImportUndoPhase.running:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(
              key: const ValueKey('import-undo-bar'),
              value: undo.total == 0 ? null : undo.done / undo.total,
            ),
            message(
              l10n.importUndoProgress(count(undo.done), count(undo.total)),
              key: const ValueKey('import-undo-progress'),
            ),
          ],
        );
      case ImportUndoPhase.offline || ImportUndoPhase.failed:
        final text = undo.phase == ImportUndoPhase.offline
            ? l10n.importUndoInterrupted(count(undo.done), count(undo.total))
            : l10n.importUndoFailed(count(undo.done), count(undo.total));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            message(
              text,
              key: const ValueKey('import-undo-stopped'),
              color: colors.error,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceSm,
              ),
              child: FilledButton(
                key: const ValueKey('import-undo-retry'),
                onPressed: online
                    ? () => unawaited(controller.undo(undo.batchId!))
                    : null,
                child: Text(l10n.importRetry),
              ),
            ),
            if (!online) message(l10n.importUndoOfflineReason),
            TextButton(
              key: const ValueKey('import-undo-give-up'),
              onPressed: controller.dismiss,
              child: Text(l10n.commonCancel),
            ),
          ],
        );
      case ImportUndoPhase.proposing:
        return ImportLeftoversProposal(state: undo);
      case ImportUndoPhase.idle:
        if (batches.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.spaceSm,
                right: AppSpacing.spaceSm,
                top: AppSpacing.spaceMd,
                bottom: AppSpacing.spaceXs,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  l10n.importHistoryHeading,
                  style: AppTypography.labelMd.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            for (final batch in batches)
              ListTile(
                key: ValueKey('import-batch-${batch.batchId}'),
                title: Text(
                  l10n.importHistoryRow(
                    count(batch.liveCount),
                    date(batch.firstDay),
                    date(batch.lastDay),
                  ),
                ),
                subtitle: Text(
                  l10n.importHistoryAt(
                    DateFormat.yMd(locale).format(batch.importedAt.toLocal()),
                  ),
                ),
                trailing: TextButton(
                  key: ValueKey('import-undo-${batch.batchId}'),
                  onPressed: online
                      ? () => unawaited(_confirm(context, controller, batch))
                      : null,
                  child: Text(l10n.importUndoAction),
                ),
              ),
            if (!online) message(l10n.importUndoOfflineReason),
          ],
        );
    }
  }

  Future<void> _confirm(
    BuildContext context,
    ImportUndoController controller,
    ImportBatchSummary batch,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.importUndoConfirmTitle),
        content: Text(
          l10n.importUndoConfirmBody(
            NumberFormat.decimalPattern(l10n.localeName)
                .format(batch.liveCount),
          ),
          key: const ValueKey('import-undo-confirm-body'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const ValueKey('import-undo-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.importUndoAction),
          ),
        ],
      ),
    );
    if (confirmed ?? false) unawaited(controller.undo(batch.batchId));
  }
}

/// After an undo: the accounts and categories with no transaction left, each
/// ticked, to delete or keep.
class ImportLeftoversProposal extends ConsumerStatefulWidget {
  /// Creates the proposal of the undo whose state is [state].
  const new({super.key, required this.state});

  /// The state of the undo, in its proposing phase.
  final ImportUndoState state;

  @override
  ConsumerState<ImportLeftoversProposal> createState() =>
      _ImportLeftoversProposalState();
}

class _ImportLeftoversProposalState
    extends ConsumerState<ImportLeftoversProposal> {
  // Nothing is ticked: the ledger cannot tell what the import created from
  // what the household already had, so the owner picks what to delete.
  final Set<String> _accounts = {};
  final Set<String> _categories = {};

  @override
  void initState() {
    super.initState();
    if (widget.state.leftovers.isEmpty) {
      // Nothing to propose: the undo is over.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(importUndoControllerProvider.notifier).dismiss();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final controller = ref.read(importUndoControllerProvider.notifier);
    final leftovers = widget.state.leftovers;
    if (leftovers.isEmpty) {
      return Text(
        l10n.importUndone,
        key: const ValueKey('import-undone'),
        style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
      );
    }
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
      child: Text(
        text,
        style: AppTypography.labelMd.copyWith(color: colors.onSurfaceVariant),
      ),
    );
    return Column(
      key: const ValueKey('import-leftovers'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.spaceMd),
          child: Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              l10n.importLeftoversHeading,
              style: AppTypography.headlineSm,
            ),
          ),
        ),
        Text(
          l10n.importLeftoversBody,
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
        if (leftovers.accounts.isNotEmpty)
          heading(l10n.importLeftoversAccounts),
        for (final account in leftovers.accounts)
          CheckboxListTile(
            key: ValueKey('import-leftover-account-${account.id}'),
            value: _accounts.contains(account.id),
            title: Text(account.name),
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (on) => setState(
              () => (on ?? false)
                  ? _accounts.add(account.id)
                  : _accounts.remove(account.id),
            ),
          ),
        if (leftovers.categories.isNotEmpty)
          heading(l10n.importLeftoversCategories),
        for (final category in leftovers.categories)
          CheckboxListTile(
            key: ValueKey('import-leftover-category-${category.id}'),
            value: _categories.contains(category.id),
            title: Text(category.name),
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (on) => setState(
              () => (on ?? false)
                  ? _categories.add(category.id)
                  : _categories.remove(category.id),
            ),
          ),
        if (widget.state.deleteFailed)
          Text(
            l10n.importLeftoversFailed,
            key: const ValueKey('import-leftovers-failed'),
            style: AppTypography.bodyMd.copyWith(color: colors.error),
          ),
        const SizedBox(height: AppSpacing.spaceSm),
        FilledButton(
          key: const ValueKey('import-leftovers-delete'),
          onPressed: () => unawaited(
            controller.deleteLeftovers(
              accountIds: _accounts,
              categoryIds: _categories,
            ),
          ),
          child: Text(l10n.importLeftoversDelete),
        ),
        TextButton(
          key: const ValueKey('import-leftovers-keep'),
          onPressed: controller.dismiss,
          child: Text(l10n.importLeftoversKeep),
        ),
      ],
    );
  }
}
