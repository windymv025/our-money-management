import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_selection.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/text_width_cache.dart';
import 'package:our_money/presentation/events/event_chip.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/sync/sync_row_notice.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The share of the row's width beyond which the amount goes under the
/// texts instead of next to them, so it is never cut.
const double transactionRowAmountMaxShare = 0.45;

/// Whether a [TransactionRow] writes when its transaction happened.
enum TransactionRowMoment {
  /// Nothing: the band above the rows has the day, the details have the time.
  none,

  /// The time of day today, the short date (`10/11`) any other day: Home.
  dayAndTime,
}

/// DESIGN `row-tag` (and `transfer-tag`): a neutral pill without an icon
/// (`label-sm`, `on-surface-variant` on `surface-container-high`).
class RowTag extends StatelessWidget {
  /// Creates the tag showing [label].
  const new(this.label, {super.key});

  /// The text, such as "Hoàn".
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.space2xs,
          horizontal: AppSpacing.spaceSm,
        ),
        child: Text(
          label,
          style: AppTypography.labelSm.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// The tags of the row of [transaction]: the `transfer-tag` of a transfer,
/// the `row-tag`s of [BookLabels.rowTagsOf], the `event-chip` of the event it
/// is linked to (Story 15.3), then the `pending-pill` "Chờ
/// đồng bộ" when [pending] (a static icon, gone without animation once
/// synced).
List<Widget> transactionTags(
  AppLocalizations l10n,
  BookLabels labels,
  Transaction transaction, {
  required bool pending,
  bool transferTag = true,
}) => [
  if (transferTag && transaction is Transfer) RowTag(l10n.bookTransferTag),
  if (showsMemberFundBadge(transaction)) const PrivateFundBadge(),
  for (final tag in labels.rowTagsOf(transaction)) RowTag(tag),
  if (labels.eventOf(transaction) case final event?) EventChip(event),
  if (pending) PendingSyncPill(l10n.bookPendingSync),
];

bool _isGoldEntry(Transaction transaction) =>
    transaction is! Transfer && isGoldCode(transaction.amount.currency);

/// The amount of a book row with, for a transfer with a fee, the line
/// "Phí −3.300 ₫" under it (`body-sm`, `expense-text`), aligned to
/// [alignment] (the end by default). An income or expense in gold (Story
/// 16.2) has a line under the quantity: the gold type and what it was worth
/// at the price stored with it ("SJC miếng · ≈ 17.040.000 ₫").
class BookAmount extends ConsumerWidget {
  /// Creates the amount of [entry] in the [style] of its place.
  const new({
    super.key,
    required this.entry,
    required this.style,
    required this.language,
    this.alignment = CrossAxisAlignment.end,
  });

  /// The row.
  final BookEntry entry;

  /// The language of the amounts.
  final AppLanguage language;

  /// The style of the amount.
  final TextStyle style;

  /// How the amount and the fee line align.
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final transaction = entry.transaction;
    final fee = entry.fee;
    final textAlign = alignment == CrossAxisAlignment.end
        ? TextAlign.end
        : TextAlign.start;
    final goldLine = _isGoldEntry(transaction)
        ? goldTransactionLine(
            l10n,
            language,
            transaction,
            ref.watch(
              goldTypesByCodeProvider.select(
                (types) => types[transaction.amount.currency],
              ),
            ),
            ref.watch(
              currentHouseholdProvider.select(
                (state) => state.value?.mainCurrency,
              ),
            ),
          )
        : null;
    return Column(
      crossAxisAlignment: alignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        MoneyText(
          transaction.amount,
          language: language,
          tone: amountToneOfTransaction(transaction),
          style: style,
          textAlign: textAlign,
        ),
        if (goldLine != null)
          Text(
            goldLine,
            key: const ValueKey('book-row-gold-line'),
            textAlign: textAlign,
            style: AppTypography.bodySm.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        if (fee != null)
          Text(
            l10n.bookRowFee(
              formatSignedMoney(fee.amount, AmountTone.expense, language),
            ),
            textAlign: textAlign,
            style: AppTypography.bodySm.copyWith(
              color: colors.expenseText,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
      ],
    );
  }
}

/// DESIGN `transaction-row` (S13, S26, S27, Home "Giao dịch gần đây"): two
/// tiers in a [DayGroup] block. The row has no background, corners or
/// shadow of its own: the block gives them, and a hairline separates it from
/// the next row. It is at least [TransactionRowTokens.minHeight] tall, with
/// `space-sm-md` above and below and `space-md` at its sides.
///
/// - Start: the round icon of the category ([CategoryIcon], 36), `swap_horiz`
///   for a transfer.
/// - Tier 1: the category (its own name), or "Nguồn → Đích" of a transfer
///   (`label-lg`), " · " and the note (`body-md`, one line with an ellipsis),
///   then the tags ([transactionTags]; they wrap inside their share when
///   there is no room), and at the end the amount ([BookAmount],
///   `currency-body` 600, never cut: it goes under the texts when it would
///   take too much of the width). From
///   [TransactionRowTokens.noteOwnLineScale] of text size the note has a line
///   of its own under tier 1, two lines at most, and all its lines from
///   [TransactionRowTokens.noteAllLinesScale].
/// - Tier 2 (`body-sm`, `on-surface-variant`): "Danh mục cha · Tài khoản
///   tiền" ("Chuyển khoản" for a transfer, no account in the details of one),
///   then the name of the member who recorded it when that is another member,
///   and the time when [moment] asks for it.
/// - Under it, about its sync (Story 3.12, [SyncRowNotice]): "Bản sửa của
///   bạn không được giữ — xem Lịch sử sửa" when another edit won over the
///   user's; the title of the reason in `field-error` when a change of it
///   could not sync, with a 4px `error` edge on the left of the row.
///
/// Screen readers read the whole row as one button with one sentence
/// ([BookLabels.spokenSentence]), which always says the day and the time;
/// a tap or Enter opens the details (S12, [showTransactionDetail]) once at
/// a time, and closing them gives the focus back to the row. No swipe.
///
/// A [selectable] row (the book, Story 11.2) of a member who may record
/// starts the selection mode on a long press, or on the screen reader action
/// "Chọn nhiều". While the book is in that mode, a [RowCheckbox] replaces the
/// icon, a tap chooses or unchooses the row and the chosen row is on
/// `surface-container`. A row with another member's private fund is off, but
/// still takes the focus, and screen readers read why.
class TransactionRow extends ConsumerStatefulWidget {
  /// Creates the row of [entry].
  const new({
    super.key,
    required this.entry,
    required this.moment,
    this.selectable = false,
    this.accountId,
  });

  /// The account whose details the row is in: the row leaves out its name.
  /// `null` for the book and every other list.
  final String? accountId;

  /// Whether the row can be chosen for a bulk edit.
  final bool selectable;

  /// The row's transaction and the fee of a transfer.
  final BookEntry entry;

  /// How the time is written.
  final TransactionRowMoment moment;

  @override
  ConsumerState<TransactionRow> createState() => _TransactionRowState();
}

class _TransactionRowState extends ConsumerState<TransactionRow> {
  final FocusNode _focus = FocusNode(debugLabel: 'TransactionRow');
  RowFocusController? _group;

  BookEntry get entry => widget.entry;

  @override
  void didUpdateWidget(TransactionRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = oldWidget.entry.transaction.id;
    if (oldId != entry.transaction.id) _group?.detach(oldId, _focus);
  }

  @override
  void dispose() {
    _group?.detach(entry.transaction.id, _focus);
    _focus.dispose();
    super.dispose();
  }

  /// Whether the details this row opened are still open: a second tap
  /// (or Enter) meanwhile does nothing.
  bool _opening = false;

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    final id = entry.transaction.id;
    // The order shown now: once the row is deleted, it is gone from the
    // list before S12 closes.
    final group = _group;
    final before = group?.order ?? const <String>[];
    try {
      final result = await showTransactionDetail(
        context,
        transactionId: id,
        returnFocus: _focus,
      );
      if (result == TransactionDetailResult.deleted) {
        group?.focusAfterDelete(id, before);
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    _group = RowFocusGroup.maybeOf(context)
      ?..attach(entry.transaction.id, _focus);
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    // The names of the whole list, equal while no name changes (not the
    // ledger): an edit of a transaction rebuilds only the row it changed.
    final labels = ref.watch(bookLabelSourceProvider).labels(l10n, language);
    final pending = ref.watch(
      pendingIdsProvider.select((ids) => isEntryPending(entry, ids)),
    );
    final sync = ref.watch(
      syncReviewProvider.select((review) => syncRowStateOf(review, entry)),
    );
    final transaction = entry.transaction;
    final id = transaction.id;
    final canSelect = widget.selectable && ref.watch(canSelectRowsProvider);
    final selecting =
        canSelect &&
        ref.watch(
          rowSelectionProvider.select(
            (state) => state.activeIn(widget.accountId),
          ),
        );
    final selected =
        selecting &&
        ref.watch(rowSelectionProvider.select((s) => s.ids.contains(id)));
    final uid = ref.watch(ledgerScopeProvider.select((scope) => scope?.uid));
    final blocked = canSelect && rowBlocked(transaction, uid);
    final selection = ref.read(rowSelectionProvider.notifier);
    final tap = selecting
        ? (blocked
              ? () {}
              : () => selection.toggle(id, accountId: widget.accountId))
        : () => unawaited(_open());
    final startSelecting = canSelect && !selecting && !blocked
        ? () => selection.enter(id, widget.accountId)
        : null;
    final now = ref.watch(appClockProvider)();
    // Screen readers always hear the day and the time (UX-DR306).
    final dayAndTime = dayAndTimeText(
      context,
      l10n,
      language,
      day: transaction.occurredOn,
      moment: transaction.occurredAt,
      today: now,
    );
    final time = timeOfDayText(context, transaction.occurredAt);
    final day = transaction.occurredOn;
    final momentText = switch (widget.moment) {
      TransactionRowMoment.none => null,
      // The time today, the short date any other day.
      TransactionRowMoment.dayAndTime =>
        day == CalendarDay.localDateOf(now)
            ? time
            : formatDayMonth(day.month, day.day, language),
    };
    final creator = transaction.createdBy == uid
        ? null
        : labels.memberName(transaction.createdBy);
    final meta = [
      ?labels.rowParentOf(transaction),
      if (widget.accountId == null) ?labels.accountOf(transaction),
      ?creator,
      ?momentText,
    ].join(bookMetaSeparator);
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final noteOnItsLine = scale >= TransactionRowTokens.noteOwnLineScale;
    final note = transaction.note.trim();
    final secondary = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final title = Text(
      labels.rowTitleOf(transaction),
      maxLines: noteOnItsLine ? null : 1,
      overflow: noteOnItsLine ? null : TextOverflow.ellipsis,
      style: AppTypography.labelLg.copyWith(color: colors.onSurface),
    );
    final noteText = note.isEmpty
        ? null
        : Text(
            note,
            maxLines: !noteOnItsLine
                ? 1
                : (scale >= TransactionRowTokens.noteAllLinesScale
                      ? null
                      : TransactionRowTokens.noteOwnLineMaxLines),
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          );
    final tags = transactionTags(
      l10n,
      labels,
      transaction,
      pending: pending,
      transferTag: false,
    );
    final tagWrap = tags.isEmpty
        ? null
        : Wrap(
            spacing: AppSpacing.spaceXs,
            runSpacing: AppSpacing.spaceXs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: tags,
          );
    final amountStyle = AppTypography.currencyBody.copyWith(
      fontWeight: FontWeight.w600,
    );
    final amount = BookAmount(
      entry: entry,
      style: amountStyle,
      language: language,
    );
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final amountWidth = _amountWidth(context, amountStyle, language);
        final beside =
            amountWidth <= constraints.maxWidth * transactionRowAmountMaxShare;
        final leading = selecting
            ? RowCheckbox(selected: selected, enabled: !blocked)
            : transaction is Transfer
            ? const CategoryIcon.transfer(
                size: TransactionRowTokens.leadingIconSize,
              )
            : CategoryIcon(
                labels.categoryIconNameOf(transaction)!,
                kind: transaction.kind,
                iconKey: labels.categoryIconKeyOf(transaction),
                size: TransactionRowTokens.leadingIconSize,
              );
        // Room for the texts: what the icon and its gap leave.
        final textsWidth =
            constraints.maxWidth -
            TransactionRowTokens.leadingIconSize -
            AppSpacing.spaceSmMd;
        // With tags, or with larger text, the name and the tags are tier 1
        // and the note has the line under it; otherwise the note follows
        // the name on the same line.
        final noteBelow = noteOnItsLine || tagWrap != null;
        Widget tierOne() {
          if (noteBelow) {
            return Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceXs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [title, ?tagWrap],
            );
          }
          if (noteText == null) return title;
          // What the name and the note share, less the " · ". The name keeps
          // its width when both fit, and at least 55% of it otherwise.
          final separator = Text(' · ', style: secondary);
          final room =
              (beside
                  ? textsWidth - amountWidth - AppSpacing.spaceSm
                  : textsWidth) -
              _textWidth(context, ' · ', secondary);
          final titleWidth = _textWidth(
            context,
            labels.rowTitleOf(transaction),
            AppTypography.labelLg,
          );
          final noteWidth = _textWidth(context, note, AppTypography.bodyMd);
          final titleRoom = titleWidth + noteWidth <= room
              ? titleWidth + 1
              : math.min(titleWidth, math.max(room * 0.55, room - noteWidth));
          return Row(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(titleRoom, 0)),
                child: title,
              ),
              separator,
              Expanded(child: noteText),
            ],
          );
        }

        final texts = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            tierOne(),
            if (noteBelow && noteText != null) noteText,
            if (meta.isNotEmpty) Text(meta, style: secondary),
            if (sync.any) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              SyncRowNotice(state: sync),
            ],
          ],
        );
        if (beside) {
          return Row(
            children: [
              leading,
              const SizedBox(width: AppSpacing.spaceSmMd),
              Expanded(child: texts),
              const SizedBox(width: AppSpacing.spaceSm),
              amount,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                leading,
                const SizedBox(width: AppSpacing.spaceSmMd),
                Expanded(child: texts),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FittedBox(fit: BoxFit.scaleDown, child: amount),
            ),
          ],
        );
      },
    );
    final event = labels.eventOf(transaction);
    final spoken = labels.spokenSentence(
      entry,
      moment: dayAndTime,
      pending: pending,
      notice: sync.text(l10n),
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selecting ? selected : null,
        enabled: selecting && blocked ? false : null,
        label: selecting && blocked
            ? '$spoken. ${blockedReasonText(l10n, labels, transaction)}'
            : spoken,
        onTap: tap,
        onLongPress: startSelecting,
        customSemanticsActions: {
          CustomSemanticsAction(label: l10n.bookSelectMultiple):
              ?startSelecting,
          if (event != null && !event.deleted && !selecting)
            CustomSemanticsAction(label: l10n.eventChipOpen(event.name)): () =>
                openEventDetail(context, event.id),
        },
        excludeSemantics: true,
        child: _RejectedEdge(
          shown: sync.rejected,
          child: Material(
            type: selected ? MaterialType.canvas : MaterialType.transparency,
            color: selected ? dayGroupSelectedBackground(context) : null,
            child: FocusRing(
              borderRadius: BorderRadius.zero,
              child: InkWell(
                focusNode: _focus,
                onTap: tap,
                onLongPress: startSelecting,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: TransactionRowTokens.minHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.spaceSmMd,
                      horizontal: AppSpacing.spaceMd,
                    ),
                    child: content,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// How wide [text] is drawn in [style] on one line, at the text size now
  /// (measured once per text, style and text size: [rowTextWidths]).
  static double _textWidth(
    BuildContext context,
    String text,
    TextStyle style,
  ) => rowTextWidths.widthOf(
    text,
    style,
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
  );

  /// How wide the amount (or the fee line, whichever is wider) is drawn.
  double _amountWidth(
    BuildContext context,
    TextStyle style,
    AppLanguage language,
  ) {
    final transaction = entry.transaction;
    var widest = _textWidth(
      context,
      formatSignedMoney(
        transaction.amount,
        amountToneOfTransaction(transaction),
        language,
      ),
      style,
    );
    final fee = entry.fee;
    if (fee != null) {
      final feeWidth = _textWidth(
        context,
        AppLocalizations.of(context).bookRowFee(
          formatSignedMoney(fee.amount, AmountTone.expense, language),
        ),
        AppTypography.bodySm,
      );
      if (feeWidth > widest) widest = feeWidth;
    }
    return widest;
  }
}

/// [child] with, when [shown], a [syncRejectedEdgeWidth] `error` edge on
/// its left, inside the row (the block of the day clips its corners).
class _RejectedEdge extends StatelessWidget {
  const new({required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      // The same widgets whether shown or not, so a row that becomes
      // refused keeps its focus.
      DecoratedBox(
        key: const ValueKey('sync-row-edge'),
        decoration: BoxDecoration(
          border: Border(
            left: shown
                ? BorderSide(
                    color: context.appColors.error,
                    width: syncRejectedEdgeWidth,
                  )
                : BorderSide.none,
          ),
        ),
        child: child,
      );
}

/// Today on the device's calendar, by the app clock.
CalendarDay todayOf(WidgetRef ref) =>
    CalendarDay.localDateOf(ref.watch(appClockProvider)());
