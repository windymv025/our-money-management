import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/sync/sync_row_notice.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Minimum height of a [TransactionRow] (DESIGN `transaction-row`
/// `minHeight`).
const double transactionRowMinHeight = 64;

/// The share of the row's width beyond which the amount goes under the
/// texts instead of next to them, so it is never cut.
const double transactionRowAmountMaxShare = 0.45;

/// How a [TransactionRow] writes when its transaction happened.
enum TransactionRowMoment {
  /// The time of day only: the book, where the day heading has the day.
  time,

  /// "Hôm nay, 10:15", "Hôm qua, …" or the day and the time: Home.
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
/// the `row-tag`s of [BookLabels.rowTagsOf], then the `pending-pill` "Chờ
/// đồng bộ" when [pending] (a static icon, gone without animation once
/// synced).
List<Widget> transactionTags(
  AppLocalizations l10n,
  BookLabels labels,
  Transaction transaction, {
  required bool pending,
}) => [
  if (transaction is Transfer) RowTag(l10n.bookTransferTag),
  if (showsMemberFundBadge(transaction)) const PrivateFundBadge(),
  for (final tag in labels.rowTagsOf(transaction)) RowTag(tag),
  if (pending) PendingSyncPill(l10n.bookPendingSync),
];

/// The amount of a book row with, for a transfer with a fee, the line
/// "Phí −3.300 ₫" under it (`body-sm`, `expense-text`), aligned to
/// [alignment] (the end by default).
class BookAmount extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final transaction = entry.transaction;
    final fee = entry.fee;
    final textAlign = alignment == CrossAxisAlignment.end
        ? TextAlign.end
        : TextAlign.start;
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

/// DESIGN `transaction-row` (S13, Home "Giao dịch gần đây"): a
/// `surface-container-lowest` card with `rounded.md` corners, `space-md`
/// padding and the `level-1-row` shadow, at least
/// [transactionRowMinHeight] tall.
///
/// - Left: the round icon of the category ([CategoryIcon]), `swap_horiz`
///   for a transfer.
/// - Line 1 (`label-lg`): the category "Cha › Con", or "Nguồn → Đích" of a
///   transfer, then its tags ([transactionTags]); the tags go to a line of
///   their own when there is no room.
/// - Line 2: the note (`body-md`), on one line with an ellipsis at normal
///   text size, wrapped with larger text; no line without a note.
/// - Line 3 (`body-sm`, `on-surface-variant`): "Tài khoản tiền • Người tạo
///   • thời điểm" (a transfer leaves out the account), [moment] saying
///   how the time is written.
/// - Under it, about its sync (Story 3.12, [SyncRowNotice]): "Bản sửa của
///   bạn không được giữ — xem Lịch sử sửa" when another edit won over the
///   user's; the title of the reason in `field-error` when a change of it
///   could not sync, with a 4px `error` edge on the left of the card.
/// - Right: the amount ([BookAmount], `headline-sm` bold, never cut: it
///   goes under the texts when it would take too much of the width).
///
/// Screen readers read the whole row as one button with one sentence
/// ([BookLabels.spokenSentence]), which always says the day and the time;
/// a tap or Enter opens the details (S12, [showTransactionDetail]) once at
/// a time, and closing them gives the focus back to the row. No long
/// press, no swipe.
class TransactionRow extends ConsumerStatefulWidget {
  /// Creates the row of [entry].
  const new({super.key, required this.entry, required this.moment});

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
    final labels = BookLabels(
      l10n: l10n,
      language: language,
      snapshot: ref.watch(bookSnapshotProvider),
      memberNames: ref.watch(memberNamesProvider).value,
      fundOwnerNames: ref.watch(fundOwnerNamesProvider).value,
    );
    final pending = isEntryPending(entry, ref.watch(pendingIdsProvider));
    final sync = ref.watch(
      syncReviewProvider.select((review) => syncRowStateOf(review, entry)),
    );
    final transaction = entry.transaction;
    // Screen readers always hear the day too (UX-DR306); the book shows
    // only the time, its day heading has the day.
    final dayAndTime = dayAndTimeText(
      context,
      l10n,
      language,
      day: transaction.occurredOn,
      moment: transaction.occurredAt,
      today: ref.watch(appClockProvider)(),
    );
    final momentText = switch (widget.moment) {
      TransactionRowMoment.time => timeOfDayText(
        context,
        transaction.occurredAt,
      ),
      TransactionRowMoment.dayAndTime => dayAndTime,
    };
    final creator = labels.memberName(transaction.createdBy);
    final meta = [
      ?labels.accountOf(transaction),
      ?creator,
      momentText,
    ].join(bookMetaSeparator);
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1;
    final note = transaction.note.trim();
    final secondary = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceXs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              labels.titleOf(transaction),
              style: AppTypography.labelLg.copyWith(color: colors.onSurface),
            ),
            ...transactionTags(l10n, labels, transaction, pending: pending),
          ],
        ),
        if (note.isNotEmpty)
          Text(
            note,
            maxLines: largeText ? null : 1,
            overflow: largeText ? null : TextOverflow.ellipsis,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        Text(meta, style: secondary),
        if (sync.any) ...[
          const SizedBox(height: AppSpacing.spaceXs),
          SyncRowNotice(state: sync),
        ],
      ],
    );
    final amountStyle = AppTypography.headlineSm.copyWith(
      fontWeight: FontWeight.w700,
    );
    final amount = BookAmount(
      entry: entry,
      style: amountStyle,
      language: language,
    );
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final beside =
            _amountWidth(context, amountStyle, language) <=
            constraints.maxWidth * transactionRowAmountMaxShare;
        final leading = transaction is Transfer
            ? const CategoryIcon.transfer()
            : CategoryIcon(
                labels.categoryIconNameOf(transaction)!,
                iconKey: labels.categoryIconKeyOf(transaction),
              );
        if (beside) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: labels.spokenSentence(
          entry,
          moment: dayAndTime,
          pending: pending,
          notice: sync.text(l10n),
        ),
        onTap: () => unawaited(_open()),
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: radius,
            boxShadow: context.appElevation.level1Row,
          ),
          child: _RejectedEdge(
            shown: sync.rejected,
            radius: radius,
            child: Material(
              type: MaterialType.transparency,
              child: FocusRing(
                borderRadius: radius,
                child: InkWell(
                  focusNode: _focus,
                  onTap: () => unawaited(_open()),
                  borderRadius: radius,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: transactionRowMinHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.spaceMd),
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// How wide the amount (or the fee line, whichever is wider) is drawn.
  double _amountWidth(
    BuildContext context,
    TextStyle style,
    AppLanguage language,
  ) {
    final transaction = entry.transaction;
    double width(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final result = painter.width;
      painter.dispose();
      return result;
    }

    var widest = width(
      formatSignedMoney(
        transaction.amount,
        amountToneOfTransaction(transaction),
        language,
      ),
      style,
    );
    final fee = entry.fee;
    if (fee != null) {
      final feeWidth = width(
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
/// its left, clipped to the card's [radius].
class _RejectedEdge extends StatelessWidget {
  const new({required this.shown, required this.radius, required this.child});

  final bool shown;
  final BorderRadius radius;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      // The same widgets whether shown or not, so a row that becomes
      // refused keeps its focus; it clips only with the edge, so the focus
      // ring outside the card shows otherwise.
      ClipRRect(
        borderRadius: radius,
        clipBehavior: shown ? Clip.antiAlias : Clip.none,
        child: DecoratedBox(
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
        ),
      );
}

/// Today on the device's calendar, by the app clock.
CalendarDay todayOf(WidgetRef ref) =>
    CalendarDay.localDateOf(ref.watch(appClockProvider)());
