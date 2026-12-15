import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/trash.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/memo.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The content of S33, for `DestinationPage(body:)`.
Widget trashBody(BuildContext context, EdgeInsets padding) =>
    RowFocusGroup(child: TrashBody(padding: padding));

/// S33, the trash (Thùng rác, Story 3.11): the transactions deleted less
/// than 30 days ago ([trashEntries]), latest delete first.
///
/// First a line saying what the list is, then one card per transaction
/// built lazily, as the book's `transaction-row` shows it (the category
/// icon, "Cha › Con" or "Nguồn → Đích", the note, "Tài khoản tiền • Người
/// tạo • ngày", the amount with the fee of a transfer), with "Còn N ngày
/// để khôi phục" and, for a member who may record transactions and may
/// change this one ([canChangeTransaction]), "Khôi phục". A viewer sees
/// the list without the buttons. No selection of several rows.
///
/// Restoring writes `restore` (a transfer with the fee deleted together
/// with it), says "Đã khôi phục Giao dịch.", and gives the focus to the
/// "Khôi phục" of the next row, the one before when it was the last, or
/// the empty state; a failure shows in a snackbar.
///
/// While the ledger has its first load: skeleton rows. Nothing to restore:
/// "Thùng rác trống" with a line saying what the list is for, no button.
/// Everything comes from the household's single ledger.
class TrashBody extends ConsumerWidget {
  /// Creates S33's content, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final household = ref.watch(currentHouseholdProvider);
    final ledgerState = ref.watch(ledgerStateProvider);
    final scrollPadding = padding.copyWith(
      top: padding.top + AppSpacing.spaceSmMd,
      bottom: padding.bottom + AppSpacing.spaceXl,
    );
    if (household.isLoading || isLedgerLoading(ledgerState)) {
      return SingleChildScrollView(
        padding: scrollPadding,
        child: const BookSkeleton.rows(rowCount: 4),
      );
    }
    final current = shownHouseholdOf(household);
    final snapshot = ledgerState.value?.snapshot ?? LedgerSnapshot();
    final entries = current == null
        ? const <TrashEntry>[]
        : trashEntries(snapshot, now: ref.watch(appClockProvider)());
    final rowFocus = RowFocusGroup.maybeOf(context)
      ?..order = [for (final entry in entries) entry.transaction.id];
    if (entries.isEmpty) {
      return Focus(
        focusNode: rowFocus?.emptyFocus,
        child: EmptyState(
          key: const ValueKey('trash-empty'),
          icon: AppDestination.trash.icon,
          title: l10n.trashEmptyTitle,
          body: l10n.trashEmptyBody,
          padding: padding,
        ),
      );
    }
    final canRecord =
        current?.can(HouseholdPermission.recordTransactions) ?? false;
    final uid = ref.watch(ledgerScopeProvider.select((scope) => scope?.uid));
    final maxWidth = windowClassOf(context) == WindowClass.compact
        ? double.infinity
        : mediumMaxContentWidth;
    return CustomScrollView(
      key: const ValueKey('trash-list'),
      slivers: [
        SliverPadding(
          padding: scrollPadding.copyWith(bottom: AppSpacing.spaceMd),
          sliver: SliverConstrainedCrossAxis(
            maxExtent: maxWidth,
            sliver: SliverToBoxAdapter(
              child: Text(
                l10n.trashIntro,
                style: AppTypography.bodyMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: scrollPadding.copyWith(top: 0),
          sliver: SliverConstrainedCrossAxis(
            maxExtent: maxWidth,
            sliver: SliverList.builder(
              itemCount: entries.length,
              findChildIndexCallback: (key) {
                if (key is! ValueKey<String>) return null;
                final index = entries.indexWhere(
                  (entry) => 'trash-row-${entry.transaction.id}' == key.value,
                );
                return index < 0 ? null : index;
              },
              itemBuilder: (context, index) {
                final entry = entries[index];
                final canRestore =
                    canRecord &&
                    uid != null &&
                    canChangeTransaction(entry.transaction, uid);
                return Padding(
                  key: ValueKey('trash-row-${entry.transaction.id}'),
                  padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
                  child: Memo(
                    // A card is built again only when its own deleted
                    // transaction changes, not for the others.
                    inputs: (entry, canRestore),
                    builder: (_) =>
                        TrashRow(entry: entry, canRestore: canRestore),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// One card of the trash (S33): the deleted transaction as the book's
/// `transaction-row` shows it (the day instead of the time), "Còn N ngày
/// để khôi phục", and "Khôi phục" when [canRestore].
///
/// Screen readers read the card as one node, the sentence of the book row
/// (UX-DR306) then ", còn N ngày để khôi phục"; "Khôi phục" is a node of
/// its own, "Khôi phục Chi 392.000 đồng".
class TrashRow extends ConsumerStatefulWidget {
  /// Creates the card of [entry].
  const new({super.key, required this.entry, required this.canRestore});

  /// The deleted transaction, its fee and the days left.
  final TrashEntry entry;

  /// Whether the user may restore it.
  final bool canRestore;

  @override
  ConsumerState<TrashRow> createState() => _TrashRowState();
}

class _TrashRowState extends ConsumerState<TrashRow> {
  final FocusNode _focus = FocusNode(debugLabel: 'TrashRow restore');
  RowFocusController? _group;
  bool _restoring = false;

  TrashEntry get entry => widget.entry;

  @override
  void didUpdateWidget(TrashRow oldWidget) {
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

  Future<void> _restore() async {
    if (_restoring) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final group = _group;
    final before = group?.order ?? const <String>[];
    final id = entry.transaction.id;
    final useCases = ref.read(transactionUseCasesProvider);
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    final stored = snapshot?.transaction(id);
    final now = ref.read(appClockProvider)();
    setState(() => _restoring = true);
    final Result<void, Failure> result;
    if (useCases == null || snapshot == null || stored == null) {
      result = const Err(NotFoundFailure());
    } else if (stored is Transfer) {
      result = await useCases.restoreTransfer(
        snapshot: snapshot,
        transfer: stored,
        now: now,
      );
    } else {
      result = await useCases.restore(
        snapshot: snapshot,
        transaction: stored,
        now: now,
      );
    }
    if (mounted) setState(() => _restoring = false);
    switch (result) {
      case Ok():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const ValueKey('trash-restored-snackbar'),
              content: Text(l10n.trashRestored),
            ),
          );
        group?.focusAfterDelete(id, before);
      case Err(:final error):
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const ValueKey('trash-restore-failed-snackbar'),
              content: Text(failureMessage(l10n, error)),
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    _group = RowFocusGroup.maybeOf(context)
      ?..attach(entry.transaction.id, _focus);
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final labels = ref.watch(bookLabelSourceProvider).labels(l10n, language);
    final transaction = entry.transaction;
    final row = BookEntry(transaction, fee: entry.fee);
    final day = transaction.occurredOn;
    final sentence = labels.spokenSentence(
      row,
      moment: dayAndTimeText(
        context,
        l10n,
        language,
        day: day,
        moment: transaction.occurredAt,
        today: ref.watch(appClockProvider)(),
      ),
      pending: false,
    );
    final meta = [
      ?labels.accountOf(transaction),
      ?labels.memberName(transaction.createdBy),
      formatDay(day.year, day.month, day.day, language),
    ].join(bookMetaSeparator);
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1;
    final note = transaction.note.trim();
    final secondary = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final leading = transaction is Transfer
        ? const CategoryIcon.transfer()
        : CategoryIcon(
            labels.categoryIconNameOf(transaction)!,
            kind: transaction.kind,
            iconKey: labels.categoryIconKeyOf(transaction),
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
            ...transactionTags(l10n, labels, transaction, pending: false),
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
        const SizedBox(height: AppSpacing.spaceXs),
        Text(
          l10n.trashDaysLeft(entry.daysLeft),
          key: ValueKey('trash-days-${transaction.id}'),
          style: secondary,
        ),
      ],
    );
    final amountStyle = AppTypography.headlineSm.copyWith(
      fontWeight: FontWeight.w700,
    );
    final amount = BookAmount(
      entry: row,
      style: amountStyle,
      language: language,
    );
    final content = Semantics(
      container: true,
      label: l10n.trashRowSpoken(sentence, entry.daysLeft),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // As on the book row: the amount goes under the texts when it
          // would take too much of the width, so it is never cut.
          final beside =
              _amountWidth(context, amountStyle, row, language) <=
              constraints.maxWidth * transactionRowAmountMaxShare;
          final top = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              const SizedBox(width: AppSpacing.spaceSmMd),
              Expanded(child: texts),
              if (beside) ...[
                const SizedBox(width: AppSpacing.spaceSm),
                amount,
              ],
            ],
          );
          if (beside) return top;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              top,
              const SizedBox(height: AppSpacing.spaceXs),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FittedBox(fit: BoxFit.scaleDown, child: amount),
              ),
            ],
          );
        },
      ),
    );
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: radius,
        boxShadow: context.appElevation.level1Row,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: TransactionRowTokens.minHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              content,
              if (widget.canRestore)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Semantics(
                    button: true,
                    label: l10n.trashRestoreSpoken(
                      amountSpokenLabel(
                        l10n,
                        language,
                        transaction.amount,
                        amountToneOfTransaction(transaction),
                      ),
                    ),
                    excludeSemantics: true,
                    onTap: _restoring ? null : () => unawaited(_restore()),
                    child: TextButton.icon(
                      key: ValueKey('trash-restore-${transaction.id}'),
                      focusNode: _focus,
                      onPressed: _restoring
                          ? null
                          : () => unawaited(_restore()),
                      icon: const Icon(Symbols.restore_rounded),
                      label: Text(l10n.trashRestore),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// How wide the amount of [row] (or its fee line, whichever is wider) is
  /// drawn.
  static double _amountWidth(
    BuildContext context,
    TextStyle style,
    BookEntry row,
    AppLanguage language,
  ) {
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

    final transaction = row.transaction;
    var widest = width(
      formatSignedMoney(
        transaction.amount,
        amountToneOfTransaction(transaction),
        language,
      ),
      style,
    );
    final fee = row.fee;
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
