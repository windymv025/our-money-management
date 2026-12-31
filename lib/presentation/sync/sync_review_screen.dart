import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/import_export/export_controller.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/sync/sync_reason_text.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// "Thay đổi cần xem lại" (Story 3.12, UX-DR255, AD-20): a root route
/// ([AppRoutes.syncReview]) with a back button, no bottom bar or sidebar,
/// on every window size. The book opens it from "N thay đổi cần xem lại".
class SyncReviewScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppTopBar(
      title: AppLocalizations.of(context).syncReviewTitle,
      leading: AppTopBarLeading.back,
      onLeadingPressed: () {
        final router = GoRouter.of(context);
        if (router.canPop()) {
          router.pop();
        } else {
          router.go(AppRoutes.home);
        }
      },
    ),
    body: const SyncReviewBody(),
  );
}

/// The content of the review of the open household ([syncReviewProvider]):
///
/// - "Bản sửa không được giữ": the transactions whose edit of the user
///   another edit overwrote, not seen yet, as the book's rows (a tap opens
///   S12, which marks them seen);
/// - "Không đồng bộ được": every change the server refused, latest first,
///   one card each ([RefusedChangeCard]).
///
/// Nothing to review: "Không có gì cần xem lại" and what the list is for.
class SyncReviewBody extends ConsumerWidget {
  /// Creates the content.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final margin = windowClassOf(context).margin;
    final ledgerState = ref.watch(ledgerStateProvider);
    final padding = EdgeInsets.fromLTRB(
      margin,
      AppSpacing.spaceMd,
      margin,
      AppSpacing.spaceXl,
    );
    if (isLedgerLoading(ledgerState)) {
      return SingleChildScrollView(
        padding: padding,
        child: const BookSkeleton.rows(rowCount: 3),
      );
    }
    final review = ref.watch(syncReviewProvider);
    final snapshot = ledgerState.value?.snapshot ?? LedgerSnapshot();
    final overwritten = [
      for (final id in review.overwrittenIds) ?bookEntryOf(snapshot, id),
    ];
    if (overwritten.isEmpty && review.rejected.isEmpty) {
      return EmptyState(
        key: const ValueKey('sync-review-empty'),
        icon: Symbols.task_alt_rounded,
        title: l10n.syncReviewEmptyTitle,
        body: l10n.syncReviewEmptyBody,
        padding: EdgeInsets.symmetric(horizontal: margin),
      );
    }
    final maxWidth = windowClassOf(context) == WindowClass.compact
        ? double.infinity
        : mediumMaxContentWidth;
    return ListView(
      key: const ValueKey('sync-review'),
      padding: padding,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (overwritten.isNotEmpty) ...[
                  _Heading(l10n.syncReviewOverwrittenHeading),
                  const SizedBox(height: AppSpacing.spaceSm),
                  DayGroup(
                    rows: [
                      for (final entry in overwritten)
                        TransactionRow(
                          key: ValueKey(
                            'sync-review-overwritten-${entry.transaction.id}',
                          ),
                          entry: entry,
                          moment: TransactionRowMoment.dayAndTime,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.spaceLg),
                ],
                if (review.rejected.isNotEmpty) ...[
                  _Heading(l10n.syncReviewRejectedHeading),
                  for (final change in review.rejected) ...[
                    const SizedBox(height: AppSpacing.spaceSm),
                    RefusedChangeCard(
                      key: ValueKey('sync-review-rejected-${change.writeId}'),
                      change: change,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppTypography.labelLg.copyWith(color: context.appColors.onSurface),
    ),
  );
}

/// One change the server refused: the title of its reason and what to do,
/// "Sửa lúc …", one line per transaction (kind and amount, category or
/// "Nguồn → Đích", day; [refusedTransactionLine]) and "và N thay đổi
/// khác" for the rest, then:
///
/// - "Sao chép": the card as plain text to the clipboard, "Đã sao chép";
/// - "Xem Lịch sử sửa" (an older edit only): S12 of its transaction;
/// - "Xuất ra file": its transactions to an `.xlsx` file, shared
///   ([exportUnsynced], Story 5.1), "Không tạo được file" when that fails;
///   nothing is dropped;
/// - "Bỏ": asks "Bỏ thay đổi này?" ("Huỷ" first and focused, "Bỏ" in
///   `error`), then drops it ([SyncIssuesRepository.drop]).
class RefusedChangeCard extends ConsumerWidget {
  /// Creates the card of [change].
  const new({super.key, required this.change});

  /// The refused change.
  final RejectedChange change;

  /// The card as plain text, as "Sao chép" copies it.
  static String plainText(
    BookLabels labels,
    RejectedChange change,
    AppLanguage language,
    String editedAt,
  ) {
    final l10n = labels.l10n;
    return [
      syncReasonTitle(l10n, change.reason),
      syncReasonHint(l10n, change.reason),
      l10n.syncReviewEditedAt(editedAt),
      for (final transaction in change.transactions)
        refusedTransactionLine(labels, transaction, language),
      if (change.otherCount > 0) l10n.syncReviewOthers(change.otherCount),
    ].join('\n');
  }

  Future<void> _copy(BuildContext context, String text) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('sync-review-copied-snackbar'),
          content: Text(l10n.syncReviewCopied),
        ),
      );
  }

  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    BookLabels labels,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = labels.l10n;
    final shared = await exportUnsynced(
      ref,
      l10n: l10n,
      transactions: () => change.transactions,
      snapshot: labels.snapshot,
      memberNames: labels.memberNames,
    );
    if (shared || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('export-failed-snackbar'),
          content: Text(l10n.exportFailed),
        ),
      );
  }

  Future<void> _drop(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.syncReviewDropTitle,
        body: l10n.syncReviewDropBody,
        actions: [
          TextButton(
            key: const ValueKey('sync-review-drop-cancel'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('sync-review-drop-confirm'),
            style: TextButton.styleFrom(foregroundColor: colors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.syncReviewDrop),
          ),
        ],
      ),
    );
    // The card may be gone meanwhile (the change synced or was dropped).
    if (confirmed != true || !context.mounted) return;
    await ref
        .read(syncIssuesRepositoryProvider)
        .drop(change.householdId, change.writeId);
  }

  /// The transaction whose history "Xem Lịch sử sửa" opens: the first one
  /// (the transfer of a fee).
  String? get _historyTarget {
    if (change.transactions.isEmpty) return null;
    final first = change.transactions.first;
    return switch (first) {
      Expense(:final feeOf?) => feeOf,
      _ => first.id,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final labels = BookLabels(
      l10n: l10n,
      language: language,
      snapshot: ref.watch(bookSnapshotProvider),
      memberNames: ref.watch(memberNamesProvider).value,
      fundOwnerNames: ref.watch(fundOwnerNamesProvider).value,
    );
    final local = change.editedAt.toLocal();
    final editedAt = l10n.recordDateOther(
      formatDay(local.year, local.month, local.day, language),
      timeOfDayText(context, change.editedAt),
    );
    final secondary = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final lines = [
      for (final transaction in change.transactions)
        refusedTransactionLine(labels, transaction, language),
      if (change.otherCount > 0) l10n.syncReviewOthers(change.otherCount),
    ];
    final target = change.reason == RejectReason.olderEdit
        ? _historyTarget
        : null;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: radius,
        boxShadow: context.appElevation.level1Row,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              container: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Symbols.error_rounded, color: colors.error),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: Text(
                          syncReasonTitle(l10n, change.reason),
                          style: AppTypography.labelLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.spaceXs),
                  Text(syncReasonHint(l10n, change.reason), style: secondary),
                  const SizedBox(height: AppSpacing.spaceSm),
                  Text(l10n.syncReviewEditedAt(editedAt), style: secondary),
                  for (final line in lines) ...[
                    const SizedBox(height: AppSpacing.spaceXs),
                    Text(
                      line,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceXs,
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  key: ValueKey('sync-review-copy-${change.writeId}'),
                  onPressed: () => unawaited(
                    _copy(
                      context,
                      plainText(labels, change, language, editedAt),
                    ),
                  ),
                  child: Text(l10n.syncReviewCopy),
                ),
                if (target != null)
                  TextButton(
                    key: ValueKey('sync-review-history-${change.writeId}'),
                    onPressed: () => unawaited(
                      showTransactionDetail(context, transactionId: target),
                    ),
                    child: Text(l10n.syncReviewOpenHistory),
                  ),
                TextButton(
                  key: ValueKey('sync-review-export-${change.writeId}'),
                  onPressed: () => unawaited(_export(context, ref, labels)),
                  child: Text(l10n.exportToFile),
                ),
                TextButton(
                  key: ValueKey('sync-review-drop-${change.writeId}'),
                  style: TextButton.styleFrom(foregroundColor: colors.error),
                  onPressed: () => unawaited(_drop(context, ref)),
                  child: Text(l10n.syncReviewDrop),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
