import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// S12 as a route below [tab] (compact and medium windows, or a web link):
/// a [DestinationPage] of [tab] titled "Chi tiết Giao dịch", with a back
/// button on compact and medium windows and as the page heading on
/// expanded ones; the bottom bar and the sidebar keep [tab].
class TransactionDetailScreen extends StatelessWidget {
  /// Creates S12 for transaction [transactionId] below [tab].
  const new({super.key, required this.tab, required this.transactionId});

  /// The tab the details opened from: Home or the book.
  final AppDestination tab;

  /// The ID of the transaction shown.
  final String transactionId;

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: tab,
    title: AppLocalizations.of(context).transactionDetailTitle,
    body: (context, padding) =>
        TransactionDetailView(transactionId: transactionId, padding: padding),
  );
}

/// The content of S12 (UX-DR151) for transaction [transactionId], read from
/// the household's ledger ([ledgerStateProvider]):
///
/// - at the top the amount (`currency-display`, signed and coloured by
///   kind, with the fee line of a transfer), the kind ("Chi", "Thu",
///   "Chuyển khoản nội bộ"), its `row-tag`s and the `pending-pill` as on
///   the row;
/// - the fields, each a label (`label-md`) over its value (`body-lg`), read
///   as one node "label, value": for an income or an expense the category,
///   the account, the date and time, the note and the tags; for a transfer
///   the source, the destination, the fee, the date and time, the note
///   and the tags; then who created it and who edited it last, with when;
/// - "Sửa" and "Xoá" only for a member who may record transactions, off
///   until Story 3.11; a viewer has neither.
///
/// While the ledger has its first load: a skeleton. A transaction that is
/// not there or does not show (deleted, here or on another device): "Giao
/// dịch này không còn trong Sổ".
class TransactionDetailView extends ConsumerWidget {
  /// Creates the details of [transactionId], keeping [padding] clear of the
  /// bars.
  const new({
    super.key,
    required this.transactionId,
    this.padding = EdgeInsets.zero,
  });

  /// The ID of the transaction shown.
  final String transactionId;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final ledgerState = ref.watch(ledgerStateProvider);
    if (isLedgerLoading(ledgerState)) {
      return SingleChildScrollView(
        padding: padding.copyWith(
          top: padding.top + AppSpacing.spaceMd,
          bottom: padding.bottom + AppSpacing.spaceMd,
        ),
        child: const BookSkeleton.rows(rowCount: 5),
      );
    }
    final snapshot = ledgerState.value?.snapshot ?? LedgerSnapshot();
    final entry = bookEntryOf(snapshot, transactionId);
    if (entry == null) {
      return EmptyState(
        key: const ValueKey('transaction-detail-gone'),
        icon: AppDestination.book.icon,
        title: l10n.transactionDetailGone,
        body: l10n.transactionDetailGoneBody,
        padding: padding,
      );
    }
    final language = ref.watch(appLanguageProvider);
    final labels = BookLabels(
      l10n: l10n,
      language: language,
      snapshot: snapshot,
      memberNames: ref.watch(memberNamesProvider).value,
    );
    final pending = isEntryPending(entry, ref.watch(pendingIdsProvider));
    final canRecord =
        shownHouseholdOf(ref.watch(currentHouseholdProvider))
            ?.can(HouseholdPermission.recordTransactions) ??
        false;
    final transaction = entry.transaction;
    final tags = [
      for (final tag in labels.rowTagsOf(transaction)) RowTag(tag),
      if (pending) PendingSyncPill(l10n.bookPendingSync),
    ];
    String moment(DateTime at) {
      final local = at.toLocal();
      return l10n.recordDateOther(
        formatDay(local.year, local.month, local.day, language),
        timeOfDayText(context, at),
      );
    }

    String by(String uid, DateTime at) {
      final name = labels.memberName(uid);
      return name == null
          ? moment(at)
          : l10n.transactionDetailBy(name, moment(at));
    }

    final day = transaction.occurredOn;
    final when = l10n.recordDateOther(
      formatDay(day.year, day.month, day.day, language),
      timeOfDayText(context, transaction.occurredAt),
    );
    final note = transaction.note.trim();
    final fee = entry.fee;
    final fields = <Widget>[
      if (transaction case final Transfer transfer) ...[
        _DetailField(
          label: l10n.recordFromLabel,
          value: labels.accountName(transfer.from),
        ),
        _DetailField(
          label: l10n.recordToLabel,
          value: labels.accountName(transfer.to),
        ),
        _DetailField(
          label: l10n.recordFeeLabel,
          value: fee == null
              ? l10n.recordFeeNone
              : l10n.transactionDetailFee(
                  formatMoney(fee.amount, language),
                  labels.categoryName(fee.categoryId),
                ),
        ),
      ] else ...[
        _DetailField(
          label: l10n.recordCategoryLabel,
          value: labels.categoryOf(transaction)!,
        ),
        _DetailField(
          label: l10n.recordAccountLabel,
          value: labels.accountOf(transaction)!,
        ),
      ],
      _DetailField(label: l10n.recordDateLabel, value: when),
      _DetailField(
        label: l10n.recordNoteLabel,
        value: note.isEmpty ? l10n.transactionDetailNoNote : note,
      ),
      _TagsField(tags: transaction.tags),
      _DetailField(
        label: l10n.transactionDetailCreatedBy,
        value: by(transaction.createdBy, transaction.createdAt),
      ),
      _DetailField(
        label: l10n.transactionDetailEditedBy,
        value: by(transaction.updatedBy, transaction.editedAt),
      ),
    ];
    return SingleChildScrollView(
      key: const ValueKey('transaction-detail'),
      padding: padding.copyWith(
        top: padding.top + AppSpacing.spaceMd,
        bottom: padding.bottom + AppSpacing.spaceXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: BookAmount(
              entry: entry,
              language: language,
              style: AppTypography.currencyDisplay,
              alignment: CrossAxisAlignment.start,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            labels.kindOf(transaction),
            style: AppTypography.labelLg.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceXs,
              children: tags,
            ),
          ],
          const SizedBox(height: AppSpacing.spaceLg),
          for (final (index, field) in fields.indexed) ...[
            if (index > 0) const SizedBox(height: AppSpacing.spaceMd),
            field,
          ],
          if (canRecord) ...[
            const SizedBox(height: AppSpacing.spaceLg),
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceSm,
              children: [
                // Editing and deleting come with Story 3.11.
                OutlinedButton.icon(
                  key: const ValueKey('transaction-detail-edit'),
                  onPressed: null,
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(l10n.transactionDetailEdit),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('transaction-detail-delete'),
                  onPressed: null,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(l10n.commonDelete),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One field of S12: [label] (`label-md`, `on-surface-variant`) over
/// [value] (`body-lg`), read as one node "label, value".
class _DetailField extends StatelessWidget {
  const new({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      container: true,
      label: AppLocalizations.of(context).recordFieldSemantics(label, value),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
        ],
      ),
    );
  }
}

/// The tags field of S12: read-only `#tag` chips, or "Không có Tag".
class _TagsField extends StatelessWidget {
  const new({required this.tags});

  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    if (tags.isEmpty) {
      return _DetailField(
        label: l10n.recordTags,
        value: l10n.transactionDetailNoTags,
      );
    }
    final names = [for (final tag in tags) '#$tag'];
    return Semantics(
      container: true,
      label: l10n.recordFieldSemantics(
        l10n.recordTags,
        names.join(bookSpokenSeparator),
      ),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.recordTags,
            style: AppTypography.labelMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Wrap(
            spacing: AppSpacing.spaceSm,
            runSpacing: AppSpacing.spaceXs,
            children: [
              for (final name in names)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppRadius.full),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.spaceXs,
                      horizontal: AppSpacing.spaceSmMd,
                    ),
                    child: Text(
                      name,
                      style: AppTypography.labelLg.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
