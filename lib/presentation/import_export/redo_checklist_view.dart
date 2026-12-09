import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/import_export/redo_checklist.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/import_export/import_controller.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The text of [item] in the language of [l10n].
String redoItemLabel(AppLocalizations l10n, RedoItem item) => switch (item) {
  RedoItem.cardSettings => l10n.importRedoCardSettings,
  RedoItem.includeInTotal => l10n.importRedoIncludeInTotal,
  RedoItem.transferAsExpense => l10n.importRedoTransferAsExpense,
  RedoItem.installments => l10n.importRedoInstallments,
  RedoItem.recurring => l10n.importRedoRecurring,
  RedoItem.templates => l10n.importRedoTemplates,
  RedoItem.budgets => l10n.importRedoBudgets,
  RedoItem.dayNotes => l10n.importRedoDayNotes,
  RedoItem.photos => l10n.importRedoPhotos,
};

/// The screen that [item] opens: the money accounts (S25, S27), the
/// recurring transactions (S32), the templates (S31), the reports (the
/// budget tab opens there) or the book (the Notes view opens there); `null`
/// for a feature that has no screen yet.
String? redoItemRoute(RedoItem item) => switch (item) {
  RedoItem.cardSettings ||
  RedoItem.includeInTotal ||
  RedoItem.transferAsExpense ||
  RedoItem.installments => AppRoutes.accounts,
  RedoItem.recurring => AppRoutes.recurring,
  RedoItem.templates => AppRoutes.templates,
  RedoItem.budgets => AppRoutes.reports,
  RedoItem.dayNotes => AppRoutes.book,
  RedoItem.photos => null,
};

/// The list of what a Money Manager import could not bring, on the end
/// screen of S35 (Story 9.3). Each item with a screen opens it; an item is
/// done when the owner ticks it or the household got a recurring rule,
/// template or installment plan since the import ended.
class RedoChecklistView extends ConsumerWidget {
  /// Creates the list.
  const new({required this.state, super.key});

  /// The import state: its baseline and ticked items.
  final ImportState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final current = redoCountsOf(ref.watch(bookSnapshotProvider));
    final controller = ref.read(importControllerProvider.notifier);
    return Column(
      key: const ValueKey('import-redo'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.importRedoTitle,
          style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        Text(
          l10n.importRedoIntro,
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
        for (final item in redoItems)
          _item(
            context,
            ref,
            l10n,
            controller,
            item,
            done: redoItemDone(
              item,
              ticked: state.redoTicked,
              baseline: state.redoBaseline,
              current: current,
            ),
          ),
      ],
    );
  }

  Widget _item(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ImportController controller,
    RedoItem item, {
    required bool done,
  }) {
    final route = redoItemRoute(item);
    return CheckboxListTile(
      key: ValueKey('import-redo-${item.name}'),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: done,
      onChanged: (value) => controller.toggleRedo(item, done: value ?? false),
      title: Text(redoItemLabel(l10n, item)),
      secondary: route == null
          ? null
          : TextButton(
              key: ValueKey('import-redo-open-${item.name}'),
              onPressed: () {
                if (item == RedoItem.budgets) {
                  // The reports open on their budget tab.
                  ref
                      .read(reportsPrimaryProvider.notifier)
                      .select(ReportsPrimaryTab.budget);
                  context.go(route);
                } else if (item == RedoItem.dayNotes) {
                  // The book opens on its Notes view.
                  ref
                      .read(bookSelectionProvider.notifier)
                      .selectMode(BookViewMode.notes);
                  context.go(route);
                } else {
                  unawaited(context.push<void>(route));
                }
              },
              child: Text(l10n.importRedoOpen),
            ),
    );
  }
}
