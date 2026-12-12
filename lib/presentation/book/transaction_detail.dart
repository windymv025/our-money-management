import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/private_transfer_pins.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/trash.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/attachments/transaction_photos.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/edit_history_section.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/common/bottom_action_bar.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/hero_card.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/events/event_chip.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/installments/installment_actions.dart';
import 'package:our_money/presentation/installments/installment_widgets.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/sync/sync_reason_text.dart';
import 'package:our_money/presentation/sync/sync_row_notice.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// How S12 closed, as its route or panel returns it.
enum TransactionDetailResult {
  /// The transaction was deleted from S12: the list that opened it moves
  /// the focus to the next row.
  deleted,
}

/// S12 as a route below [tab] (compact and medium windows, or a web link):
/// a [DestinationPage] of [tab] titled "Chi tiết Giao dịch", with a back
/// button on compact and medium windows and as the page heading on
/// expanded ones; the bottom bar and the sidebar keep [tab].
class TransactionDetailScreen extends StatelessWidget {
  /// Creates S12 for transaction [transactionId] below [tab].
  const new({super.key, required this.tab, required this.transactionId});

  /// The destination the details opened from: Home, the book, or the
  /// money accounts (below S26).
  final AppDestination tab;

  /// The ID of the transaction shown.
  final String transactionId;

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: tab,
    title: AppLocalizations.of(context).transactionDetailTitle,
    actions: [TransactionDetailActions(transactionId: transactionId)],
    body: (context, padding) => _TransactionDetailBody(
      transactionId: transactionId,
      padding: padding,
      onClose: (result) => context.pop(result),
    ),
  );
}

/// The body of the S12 route: [TransactionDetailView] over the
/// [TransactionDetailBottomBar]. While the bar shows, it already keeps clear
/// of the bottom navigation, so the content does not leave room for it too.
class _TransactionDetailBody extends ConsumerWidget {
  const new({
    required this.transactionId,
    required this.padding,
    required this.onClose,
  });

  final String transactionId;
  final EdgeInsets padding;
  final void Function(TransactionDetailResult? result) onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showsBar = canChangeTransactionNow(ref, transactionId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: TransactionDetailView(
            transactionId: transactionId,
            padding: showsBar ? padding.copyWith(bottom: 0) : padding,
            onClose: onClose,
          ),
        ),
        TransactionDetailBottomBar(
          transactionId: transactionId,
          onClose: onClose,
        ),
      ],
    );
  }
}

/// Whether the signed-in member may record and change transaction
/// [transactionId] now, so S12 shows its bottom bar.
bool canChangeTransactionNow(WidgetRef ref, String transactionId) {
  final ledgerState = ref.watch(ledgerStateProvider);
  final uid = ref.watch(ledgerScopeProvider)?.uid;
  final canRecord =
      shownHouseholdOf(ref.watch(currentHouseholdProvider))
          ?.can(HouseholdPermission.recordTransactions) ??
      false;
  if (isLedgerLoading(ledgerState) || !canRecord || uid == null) return false;
  final snapshot = ledgerState.value?.snapshot ?? LedgerSnapshot();
  final entry = bookEntryOf(snapshot, transactionId);
  return entry != null && canChangeTransaction(entry.transaction, uid);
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
///   and the tags; then who created it, with when (who edited it last is in
///   "Lịch sử sửa");
/// - "Sửa" and "Xoá" are not here but in the top bar
///   ([TransactionDetailActions]);
/// - for a transfer with a private fund the user may not change (Story
///   6.3), a line saying why instead: "Giao dịch có Quỹ riêng của `tên` —
///   chỉ `tên` hoặc người tạo sửa được" for another member's fund (the
///   destination first), or that it waits to be put in the user's default
///   receiving fund;
/// - for the owner of the private fund of a transfer, "Đổi Quỹ riêng"
///   while another of their funds may take it, also when the other side is
///   another member's private fund and "Sửa" and "Xoá" are off
///   ([repinCandidates]): it opens the account picker on those funds and
///   moves the side there ([RepinTransfer]); a failure shows in a snackbar;
/// - when a change of it could not sync (Story 3.12), the title of the
///   reason in `field-error` and "Xem thay đổi cần xem lại" (the review
///   screen);
/// - after the fields, "Lịch sử sửa" ([EditHistorySection]).
///
/// Opening it for a transaction whose edit was not kept marks that as seen
/// (`SyncIssuesRepository.markSeen`), after the first frame: the row stops
/// saying so.
///
/// While the ledger has its first load: a skeleton. A deleted transaction
/// that may still be restored (deleted on another device while S12 is
/// open, or a link): "Giao dịch này đã bị xoá", the days left, and "Mở
/// Thùng rác". One that is not there, does not show or is past restoring:
/// "Giao dịch này không còn trong Sổ".
class TransactionDetailView extends ConsumerStatefulWidget {
  /// Creates the details of [transactionId], keeping [padding] clear of the
  /// bars; [onClose] closes S12 with a result (by default the closest
  /// navigator pops).
  const new({
    super.key,
    required this.transactionId,
    this.padding = EdgeInsets.zero,
    this.onClose,
  });

  /// The ID of the transaction shown.
  final String transactionId;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  /// Closes S12 with a result.
  final void Function(TransactionDetailResult? result)? onClose;

  @override
  ConsumerState<TransactionDetailView> createState() =>
      _TransactionDetailViewState();
}

class _TransactionDetailViewState extends ConsumerState<TransactionDetailView> {
  /// The IDs [_markSeen] was asked for, so each is asked once while lost.
  final Set<String> _seenAsked = {};

  void _close(TransactionDetailResult? result) {
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose(result);
    } else {
      Navigator.of(context).pop(result);
    }
  }

  /// Marks [ids] (the transaction and the fee of a transfer) of the open
  /// household as seen, after this frame.
  void _markSeen(List<String> ids) {
    final asked = [
      for (final id in ids)
        if (_seenAsked.add(id)) id,
    ];
    if (asked.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final householdId = ref.read(ledgerScopeProvider)?.householdId;
      if (householdId == null) return;
      final issues = ref.read(syncIssuesRepositoryProvider);
      for (final id in asked) {
        unawaited(issues.markSeen(householdId, id));
      }
    });
  }

  void _openReview() {
    final router = GoRouter.of(context);
    if (windowClassOf(context) == WindowClass.expanded) _close(null);
    unawaited(router.push<void>(AppRoutes.syncReview));
  }

  void _openTrash() {
    final router = GoRouter.of(context);
    _close(null);
    router.go(AppRoutes.trash);
  }

  /// Opens the account picker on [candidates] and moves the private fund
  /// side of [transfer] to the fund chosen ([RepinTransfer], Story 6.3).
  Future<void> _repin(
    Transfer transfer,
    List<String> candidates,
    String? currentFundId,
  ) async {
    final l10n = AppLocalizations.of(context);
    final household = shownHouseholdOf(ref.read(currentHouseholdProvider));
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (household == null || snapshot == null) return;
    final fundId = await showAccountPicker(
      context,
      snapshot: snapshot,
      mainCurrency: household.mainCurrency,
      language: ref.read(appLanguageProvider),
      canCreate: false,
      title: l10n.transactionDetailRepin,
      selectedId: currentFundId,
      offers: (account) => candidates.contains(account.id),
    );
    if (!mounted || fundId == null || !candidates.contains(fundId)) return;
    final messenger = ScaffoldMessenger.of(context);
    final useCases = ref.read(transactionUseCasesProvider);
    final now = ref.read(ledgerStoreProvider)?.current.snapshot;
    final result = useCases == null || now == null
        ? const Err<void, Failure>(NotFoundFailure())
        : await useCases.repinTransfer(
            snapshot: now,
            transactionId: transfer.id,
            fundId: fundId,
            mainCurrency: household.mainCurrency,
          );
    if (!mounted) return;
    if (result case Err(:final error)) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const ValueKey('transaction-repin-failed-snackbar'),
            content: Text(failureMessage(l10n, error)),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final padding = widget.padding;
    final transactionId = widget.transactionId;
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
      final stored = snapshot.transaction(transactionId);
      final now = ref.watch(appClockProvider)();
      if (stored != null && canRestore(stored, now)) {
        return EmptyState(
          key: const ValueKey('transaction-detail-deleted'),
          icon: AppDestination.trash.icon,
          title: l10n.transactionDeleted,
          body: l10n.transactionDeletedBody(restoreDaysLeft(stored, now)),
          padding: padding,
          action: FilledButton.tonal(
            key: const ValueKey('transaction-detail-open-trash'),
            onPressed: _openTrash,
            child: Text(l10n.transactionOpenTrash),
          ),
        );
      }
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
      fundOwnerNames: ref.watch(fundOwnerNamesProvider).value,
    );
    final pending = isEntryPending(entry, ref.watch(pendingIdsProvider));
    final transaction = entry.transaction;
    final review = ref.watch(syncReviewProvider);
    final sync = syncRowStateOf(review, entry);
    final lostIds = [
      for (final id in [transaction.id, ?entry.fee?.id])
        if (review.lostIds.contains(id)) id,
    ];
    // Lost again later (another overwrite while open): asked again.
    _seenAsked.retainAll(lostIds);
    if (lostIds.isNotEmpty) _markSeen(lostIds);
    final uid = ref.watch(ledgerScopeProvider)?.uid;
    final canRecord =
        shownHouseholdOf(ref.watch(currentHouseholdProvider))
            ?.can(HouseholdPermission.recordTransactions) ??
        false;
    final canChange =
        canRecord && uid != null && canChangeTransaction(transaction, uid);
    // Why a transfer with a private fund cannot be changed (Story 6.3):
    // the destination's fund first, then the source's.
    final ownMembership = ref.watch(ledgerScopeProvider)?.membershipId;
    final fundSide = switch (transaction) {
      Transfer(:final from, :final to) when !canChange => [
        to,
        from,
      ].whereType<PrivateFundOf>().firstOrNull,
      _ => null,
    };
    final String? privateReason;
    final bool pinPending;
    if (fundSide == null) {
      privateReason = null;
      pinPending = false;
    } else if (fundSide.membershipId == ownMembership) {
      privateReason = null;
      pinPending = true;
    } else {
      // No line until the names load, so a member is never shown as gone.
      final names = labels.fundOwnerNames;
      final membershipId = fundSide.membershipId;
      privateReason = names == null
          ? null
          : l10n.transactionDetailPrivateFundReason(
              names.containsKey(membershipId)
                  ? names[membershipId] ?? l10n.membersUnnamed
                  : l10n.bookFormerMember,
            );
      pinPending = false;
    }
    // The fund owner moves the private fund side to another of their
    // funds (Story 6.3), even when another member's private fund on the
    // other side keeps "Sửa" and "Xoá" from them.
    final mainCurrency = shownHouseholdOf(ref.watch(currentHouseholdProvider))
        ?.mainCurrency;
    final repinTo = canRecord && uid != null && mainCurrency != null
        ? [
            for (final fund in repinCandidates(
              snapshot,
              transaction,
              mainCurrency,
            ))
              fund.id,
          ]
        : const <String>[];
    final pinnedFundId = snapshot.transferSides[transaction.id]?.fundId;
    // The installment plan of an expense on a credit card (Story 7.3).
    final plan = snapshot.planOfTransaction(transaction.id);
    final installment = plan == null
        ? null
        : cardInstallmentOf(plan, snapshot, todayOf(ref));
    final tags = [
      if (showsMemberFundBadge(transaction)) const PrivateFundBadge(),
      for (final tag in labels.rowTagsOf(transaction)) RowTag(tag),
      if (labels.eventOf(transaction) case final event?) EventChip(event),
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
          HeroCard.transaction(
            key: const ValueKey('transaction-detail-hero'),
            icon: _HeroGlyph(
              transaction: transaction,
              name: labels.categoryIconNameOf(transaction),
              iconKey: labels.categoryIconKeyOf(transaction),
            ),
            eyebrow: switch (labels.categoryOf(transaction)) {
              final category? => '${labels.kindOf(transaction)} · $category',
              null => labels.kindOf(transaction),
            },
            figure: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                HeroFigure(
                  formatSignedMoney(
                    transaction.amount,
                    amountToneOfTransaction(transaction),
                    language,
                  ),
                  semanticLabel: amountSpokenLabel(
                    l10n,
                    language,
                    transaction.amount,
                    amountToneOfTransaction(transaction),
                  ),
                ),
                if (fee != null)
                  HeroEyebrow(
                    l10n.bookRowFee(
                      formatSignedMoney(
                        fee.amount,
                        AmountTone.expense,
                        language,
                      ),
                    ),
                  ),
              ],
            ),
            caption: when,
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceXs,
              children: tags,
            ),
          ],
          if (sync.rejected) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            FieldError(
              key: const ValueKey('transaction-detail-rejected'),
              message: syncReasonTitle(l10n, sync.reason),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const ValueKey('transaction-detail-open-review'),
                onPressed: _openReview,
                child: Text(l10n.syncReviewOpen),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.spaceLg),
          GroupedListSection(
            key: const ValueKey('transaction-detail-info'),
            title: l10n.transactionDetailInfoTitle,
            rows: fields,
          ),
          if (snapshot.attachmentsOf(transaction.id) case final photos
              when photos.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            TransactionPhotos(
              key: const ValueKey('transaction-detail-photos'),
              photos: photos,
            ),
          ],
          if (installment != null) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            KeyedSubtree(
              key: const ValueKey('transaction-detail-installment'),
              child: InstallmentBlock(
                entry: installment,
                language: language,
                canChange: canChange,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.spaceLg),
          EditHistorySection(
            transaction: transaction,
            entries: transactionHistory(snapshot, transaction.id),
            labels: labels,
            language: language,
            uid: uid,
            overwrittenEdits: review.overwrittenEdits,
          ),
          if (privateReason != null || pinPending) ...[
            const SizedBox(height: AppSpacing.spaceLg),
            Text(
              privateReason ?? l10n.transactionDetailPinPending,
              key: ValueKey(
                privateReason != null
                    ? 'transaction-detail-private-reason'
                    : 'transaction-detail-pin-pending',
              ),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          if ((canChange && canAttachInstallment(snapshot, transaction.id)) ||
              (transaction is Transfer && repinTo.isNotEmpty)) ...[
            const SizedBox(height: AppSpacing.spaceLg),
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceSm,
              children: [
                if (canChange) ...[
                  if (canAttachInstallment(snapshot, transaction.id))
                    TonalButton.icon(
                      key: const ValueKey('transaction-detail-add-installment'),
                      onPressed: () => unawaited(
                        attachInstallmentFlow(
                          context,
                          ref,
                          transactionId: transaction.id,
                        ),
                      ),
                      icon: const Icon(Symbols.calendar_month_rounded),
                      label: Text(l10n.installmentAttach),
                    ),
                ],
                if (transaction is Transfer && repinTo.isNotEmpty)
                  TonalButton.icon(
                    key: const ValueKey('transaction-detail-repin'),
                    onPressed: () =>
                        unawaited(_repin(transaction, repinTo, pinnedFundId)),
                    icon: const Icon(Symbols.lock_rounded),
                    label: Text(l10n.transactionDetailRepin),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The button of the top bar of S12 (Story 4.17, UX-DR438, Story 19.4): "Sao
/// chép Giao dịch" (`content_copy`, Story 11.1), an icon button with a
/// tooltip and a screen reader label that opens a menu "Giữ ngày gốc" /
/// "Lấy hôm nay" ([openCopyForm]). "Sửa" and "Xoá" moved to the
/// [TransactionDetailBottomBar].
///
/// Only for a member who may record transactions, even when they may not
/// change this one (another member's private fund), but never for a transfer
/// fee or a balance adjustment. A viewer gets nothing, not even a gap, and a
/// change of role shows at once.
class TransactionDetailActions extends ConsumerWidget {
  /// Creates the button of transaction [transactionId]; [onClose] is kept
  /// for the callers that pass it and is not used.
  const new({super.key, required this.transactionId, this.onClose});

  /// The ID of the transaction shown.
  final String transactionId;

  /// Closes S12 with a result (not used by the copy button).
  final void Function(TransactionDetailResult? result)? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ledgerState = ref.watch(ledgerStateProvider);
    final canRecord =
        shownHouseholdOf(ref.watch(currentHouseholdProvider))
            ?.can(HouseholdPermission.recordTransactions) ??
        false;
    if (isLedgerLoading(ledgerState) || !canRecord) {
      return const SizedBox.shrink();
    }
    final snapshot = ledgerState.value?.snapshot ?? LedgerSnapshot();
    final entry = bookEntryOf(snapshot, transactionId);
    if (entry == null) return const SizedBox.shrink();
    // A fee and a balance adjustment are never copied (Story 11.1).
    final canCopy = switch (entry.transaction.origin) {
      TransactionOrigin.fee || TransactionOrigin.adjustment => false,
      _ => true,
    };
    if (!canCopy) return const SizedBox.shrink();
    return PopupMenuButton<bool>(
      key: const ValueKey('transaction-detail-copy'),
      tooltip: l10n.transactionDetailCopy,
      icon: const Icon(Symbols.content_copy_rounded),
      onSelected: (keepDate) => unawaited(
        openCopyForm(
          context,
          transactionId: entry.transaction.id,
          keepDate: keepDate,
        ),
      ),
      itemBuilder: (context) => [
        PopupMenuItem(
          key: const ValueKey('transaction-copy-keep-date'),
          value: true,
          child: Text(l10n.transactionCopyKeepDate),
        ),
        PopupMenuItem(
          key: const ValueKey('transaction-copy-today'),
          value: false,
          child: Text(l10n.transactionCopyToday),
        ),
      ],
    );
  }
}

/// The `bottom-action-bar` of S12 (Story 19.4, UX-DR492): "Xoá" (a
/// `DangerTonalButton`, read "Xoá Giao dịch", key `transaction-detail-delete`)
/// first and "Sửa Giao dịch" (the primary button, key
/// `transaction-detail-edit`) last, so the focus goes Xoá, then Sửa. "Sửa"
/// opens S11 editing it ([openEditForm]). "Xoá" asks "Xoá Giao dịch này?"
/// ("Huỷ" first and focused), soft-deletes it (a transfer with its fee), calls
/// [onClose] with [TransactionDetailResult.deleted] and says "Đã chuyển Giao
/// dịch vào Thùng rác."; a failure shows in a snackbar and S12 stays.
///
/// Only for a member who may record transactions and may change this one
/// ([canChangeTransaction]); otherwise there is no bar at all, not even a
/// gap, and a change of role shows at once.
class TransactionDetailBottomBar extends ConsumerStatefulWidget {
  /// Creates the bar of transaction [transactionId]; [onClose] closes S12
  /// with a result.
  const new({super.key, required this.transactionId, required this.onClose});

  /// The ID of the transaction shown.
  final String transactionId;

  /// Closes S12 with a result.
  final void Function(TransactionDetailResult? result) onClose;

  @override
  ConsumerState<TransactionDetailBottomBar> createState() =>
      _TransactionDetailBottomBarState();
}

class _TransactionDetailBottomBarState
    extends ConsumerState<TransactionDetailBottomBar> {
  final FocusNode _editFocus = FocusNode(debugLabel: 'TransactionDetail edit');
  bool _deleting = false;

  @override
  void dispose() {
    _editFocus.dispose();
    super.dispose();
  }

  Future<void> _delete(BookEntry entry) async {
    if (_deleting) return;
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final transaction = entry.transaction;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.transactionDeleteTitle,
        body: transaction is Transfer && entry.fee != null
            ? l10n.transactionDeleteBodyWithFee
            : l10n.transactionDeleteBody,
        actions: [
          TextButton(
            key: const ValueKey('transaction-delete-cancel'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('transaction-delete-confirm'),
            style: TextButton.styleFrom(foregroundColor: colors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final useCases = ref.read(transactionUseCasesProvider);
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    final stored = snapshot?.transaction(transaction.id);
    final Result<void, Failure> result;
    setState(() => _deleting = true);
    if (useCases == null || snapshot == null || stored == null) {
      result = const Err(NotFoundFailure());
    } else if (stored is Transfer) {
      result = await useCases.deleteTransfer(
        snapshot: snapshot,
        transfer: stored,
      );
    } else {
      result = await useCases.delete(snapshot: snapshot, transaction: stored);
    }
    if (!mounted) return;
    setState(() => _deleting = false);
    switch (result) {
      case Ok():
        widget.onClose(TransactionDetailResult.deleted);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const ValueKey('transaction-deleted-snackbar'),
              content: Text(l10n.transactionDeletedSnackbar),
            ),
          );
      case Err(:final error):
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const ValueKey('transaction-delete-failed-snackbar'),
              content: Text(failureMessage(l10n, error)),
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!canChangeTransactionNow(ref, widget.transactionId)) {
      return const SizedBox.shrink();
    }
    final snapshot = ref.watch(ledgerStateProvider).value!.snapshot;
    final entry = bookEntryOf(snapshot, widget.transactionId)!;
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >=
        BottomActionBarTokens.stackAtScale;
    return BottomActionBar(
      start: DangerTonalButton(
        key: const ValueKey('transaction-detail-delete'),
        semanticLabel: l10n.transactionDetailDelete,
        expand: stacked,
        onPressed: _deleting ? null : () => unawaited(_delete(entry)),
        child: Text(l10n.commonDelete),
      ),
      end: FilledButton(
        key: const ValueKey('transaction-detail-edit'),
        focusNode: _editFocus,
        onPressed: _deleting
            ? null
            : () => unawaited(
                openEditForm(
                  context,
                  transactionId: entry.transaction.id,
                  returnFocus: _editFocus,
                ),
              ),
        child: Text(l10n.transactionDetailEdit),
      ),
    );
  }
}

/// The glyph of the category (or the transfer) on the icon tile of the hero
/// card of S12, in white.
/// The padding of a row of the "Thông tin" group.
const EdgeInsets _fieldPadding = EdgeInsets.symmetric(
  horizontal: AppSpacing.spaceMd,
  vertical: AppSpacing.spaceSmMd,
);

class _HeroGlyph extends StatelessWidget {
  const new({
    required this.transaction,
    required this.name,
    required this.iconKey,
  });

  final Transaction transaction;
  final String? name;
  final String? iconKey;

  @override
  Widget build(BuildContext context) {
    final name = this.name?.trim();
    final entry = name == null ? null : categoryIconOf(iconKey);
    if (transaction is Transfer || name == null) {
      return const Icon(
        Symbols.swap_horiz_rounded,
        weight: 400,
        size: transferIconGlyphSize,
      );
    }
    if (entry != null) {
      return DuotoneIcon(
        entry.glyph,
        size: categoryGlyphSize,
        color: heroForeground,
        secondaryColor: heroForeground,
      );
    }
    return Text(
      name.isEmpty ? '' : name.characters.first.toUpperCase(),
      textScaler: TextScaler.noScaling,
      style: AppTypography.labelLg.copyWith(color: heroForeground),
    );
  }
}

/// One field of S12: [label] (`label-md`, `on-surface-variant`) over
/// [value] (`body-lg`), read as one node "label, value". It is a row of the
/// "Thông tin" group.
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
      child: Padding(
        padding: _fieldPadding,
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
      child: Padding(
        padding: _fieldPadding,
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
      ),
    );
  }
}
