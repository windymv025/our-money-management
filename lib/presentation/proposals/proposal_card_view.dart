import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:our_money/domain/proposals/proposal_card.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart'
    show timeOfDayText;
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the Xác nhận button of a card.
const ValueKey<String> proposalConfirmKey = ValueKey('proposal-confirm');

/// Key of the Bỏ button of a card.
const ValueKey<String> proposalDismissKey = ValueKey('proposal-dismiss');

/// Key of the button that opens the edit sheet of a card.
const ValueKey<String> proposalEditKey = ValueKey('proposal-edit');

/// Key of the button that marks the warning of a card as reviewed.
const ValueKey<String> proposalReviewedKey = ValueKey('proposal-reviewed');

/// Key of the warning strip of a card whose target changed.
const ValueKey<String> proposalWarningKey = ValueKey('proposal-warning');

/// Key of the reason strip of a card that only offers Bỏ.
const ValueKey<String> proposalBlockKey = ValueKey('proposal-block');

/// The `proposal-card` of S42 (Story 14.4): the action (Thêm, Sửa, Xoá), the
/// AI app and the time, the proposed values ("trước → sau" for an edit), a
/// warning strip when the target changed since, and the buttons.
///
/// [values] are the values to show and confirm (the proposal's, or as the
/// member edited them). A card that [ProposalCard.block]s shows its reason
/// and only offers Bỏ; one with [ProposalCard.changedSince] offers Xác nhận
/// only after [onReviewed].
class ProposalCardView extends ConsumerWidget {
  /// Creates the card.
  const new({
    super.key,
    required this.card,
    required this.snapshot,
    required this.values,
    required this.reviewed,
    required this.busy,
    required this.onConfirm,
    required this.onDismiss,
    required this.onEdit,
    required this.onReviewed,
  });

  /// The card to show.
  final ProposalCard card;

  /// The ledger the names are read from.
  final LedgerSnapshot snapshot;

  /// The values shown, or `null` for a delete or an unreadable proposal.
  final ProposalValues? values;

  /// Whether the member reviewed the warning.
  final bool reviewed;

  /// Whether a write of this card is running.
  final bool busy;

  /// Xác nhận.
  final VoidCallback onConfirm;

  /// Bỏ.
  final VoidCallback onDismiss;

  /// Sửa trước khi lưu.
  final VoidCallback onEdit;

  /// "Tôi đã xem lại".
  final VoidCallback onReviewed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final proposal = card.proposal;

    String accountName(String id) {
      if (id.startsWith(privateFundAliasPrefix)) {
        return l10n.bookOthersPrivateFund;
      }
      return snapshot.account(id)?.name ?? l10n.bookMissingAccount;
    }

    String categoryName(String? id) => id == null
        ? ''
        : (categoryLabel(
                snapshot,
                id,
                deletedSuffix: l10n.categoryDeletedSuffix,
              ) ??
              l10n.bookMissingCategory);

    String dateText(ProposalValues v) {
      final day = v.occurredOn;
      final date = formatDay(day.year, day.month, day.day, language);
      final time = v.occurredTime;
      return time == null ? date : l10n.recordDateOther(date, time);
    }

    String kindText(TransactionKind kind) => switch (kind) {
      TransactionKind.income => l10n.homePeriodIncome,
      TransactionKind.expense => l10n.homePeriodExpense,
      TransactionKind.transfer => l10n.recordKindTransfer,
    };

    String fieldLabel(ProposalChange change) => switch (change.field) {
      ProposalField.amount => l10n.amountInputLabel,
      ProposalField.account =>
        change.after.kind == TransactionKind.transfer
            ? l10n.recordFromLabel
            : l10n.recordAccountLabel,
      ProposalField.destination => l10n.recordToLabel,
      ProposalField.category => l10n.recordCategoryLabel,
      ProposalField.date => l10n.recordDateLabel,
      ProposalField.note => l10n.recordNoteLabel,
    };

    String fieldValue(ProposalField field, ProposalValues v) {
      final text = switch (field) {
        ProposalField.amount => formatMoney(v.money, language),
        ProposalField.account => accountName(v.accountId),
        ProposalField.destination => accountName(v.toAccountId ?? ''),
        ProposalField.category => categoryName(v.categoryId),
        ProposalField.date => dateText(v),
        ProposalField.note => v.note.trim(),
      };
      return text.isEmpty ? l10n.editHistoryEmptyValue : text;
    }

    /// The lines of a whole transaction.
    List<String> summary(ProposalValues v) => [
      '${kindText(v.kind)} · ${formatMoney(v.money, language)}',
      if (v.kind == TransactionKind.transfer)
        '${accountName(v.accountId)} → ${accountName(v.toAccountId ?? '')}'
      else ...[
        accountName(v.accountId),
        categoryName(v.categoryId),
      ],
      dateText(v),
      if (v.note.trim().isNotEmpty) v.note.trim(),
    ];

    final current = card.current;
    final shown = values;
    final lines = <String>[
      if (proposal.action == ProposalAction.delete) l10n.proposalDeleteSummary,
    ];
    switch (proposal.action) {
      case ProposalAction.create:
        if (shown != null) lines.addAll(summary(shown));
      case ProposalAction.edit:
        if (current != null && shown != null) {
          for (final change in proposalChanges(current, shown)) {
            lines.add(
              l10n.editHistoryChange(
                fieldLabel(change),
                fieldValue(change.field, change.before),
                fieldValue(change.field, change.after),
              ),
            );
          }
        }
      case ProposalAction.delete:
        if (current != null) lines.addAll(summary(current));
    }

    final actionLabel = switch (proposal.action) {
      ProposalAction.create => l10n.proposalActionCreate,
      ProposalAction.edit => l10n.proposalActionEdit,
      ProposalAction.delete => l10n.proposalActionDelete,
    };
    final created = proposal.createdAt.toLocal();
    final source = l10n.proposalSource(
      proposal.clientName.isEmpty
          ? l10n.proposalSourceUnknownApp
          : proposal.clientName,
      l10n.recordDateOther(
        formatDay(created.year, created.month, created.day, language),
        timeOfDayText(context, proposal.createdAt),
      ),
    );
    final blockText = switch (card.block) {
      ProposalBlock.targetGone => l10n.proposalBlockTargetGone,
      ProposalBlock.noPermission => l10n.proposalBlockNoPermission,
      ProposalBlock.accountGone => l10n.proposalBlockAccountGone,
      ProposalBlock.categoryGone => l10n.proposalBlockCategoryGone,
      ProposalBlock.invalid => l10n.proposalBlockInvalid,
      null => null,
    };
    final needsReview = card.changedSince && !reviewed;
    final canEdit = card.canConfirm && shown != null;

    Widget strip(Key key, String text, {required IconData icon}) => Container(
      key: key,
      padding: const EdgeInsets.all(AppSpacing.spaceSm),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(icon, color: colors.onErrorContainer, size: 20),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          Expanded(
            child: Text(
              text,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                actionLabel,
                style: AppTypography.labelLg.copyWith(color: colors.primary),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: Text(
                  source,
                  textAlign: TextAlign.end,
                  style: AppTypography.bodySm.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          if (blockText != null) ...[
            strip(proposalBlockKey, blockText, icon: Symbols.block_rounded),
            const SizedBox(height: AppSpacing.spaceSm),
          ] else if (card.changedSince) ...[
            strip(
              proposalWarningKey,
              l10n.proposalChangedWarning,
              icon: Symbols.warning_rounded,
            ),
            const SizedBox(height: AppSpacing.spaceSm),
          ],
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.spaceXs),
              child: Text(
                line,
                style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
              ),
            ),
          const SizedBox(height: AppSpacing.spaceSm),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.spaceSm,
            runSpacing: AppSpacing.spaceXs,
            children: [
              TextButton(
                key: proposalDismissKey,
                onPressed: busy ? null : onDismiss,
                child: Text(l10n.proposalDismiss),
              ),
              if (canEdit)
                TextButton(
                  key: proposalEditKey,
                  onPressed: busy ? null : onEdit,
                  child: Text(l10n.proposalEditFields),
                ),
              if (card.canConfirm && needsReview)
                TonalButton(
                  key: proposalReviewedKey,
                  onPressed: busy ? null : onReviewed,
                  child: Text(l10n.proposalReviewed),
                ),
              if (card.canConfirm)
                FilledButton(
                  key: proposalConfirmKey,
                  onPressed: busy || needsReview ? null : onConfirm,
                  child: Text(l10n.proposalConfirm),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
