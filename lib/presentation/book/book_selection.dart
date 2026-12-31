import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/bulk_edit.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/keyboard_hub.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'book_selection.g.dart';

/// The height the list of the book keeps clear for the [BatchActionBar]
/// while it shows (two rows).
const double batchActionBarHeight = 128;

/// The rows the user has chosen in the book (Story 11.2).
@immutable
final class RowSelectionState {
  /// Creates the state.
  const new({this.active = false, this.ids = const {}, this.accountId});

  /// The account whose details the rows are chosen in; `null` for the book.
  final String? accountId;

  /// Whether the book is in selection mode: the checkboxes show and the
  /// [BatchActionBar] with them.
  final bool active;

  /// The IDs of the transactions chosen.
  final Set<String> ids;

  /// Whether the list of account [accountId] (the book for `null`) is in
  /// selection mode.
  bool activeIn(String? accountId) => active && this.accountId == accountId;

  /// The rows chosen in the list of account [accountId], or of the book.
  Set<String> idsIn(String? accountId) =>
      this.accountId == accountId ? ids : const {};

  @override
  bool operator ==(Object other) =>
      other is RowSelectionState &&
      other.active == active &&
      other.accountId == accountId &&
      other.ids.length == ids.length &&
      other.ids.containsAll(ids);

  @override
  int get hashCode =>
      Object.hash(active, accountId, Object.hashAllUnordered(ids));

  // IDs only: a selection never holds amounts or names.
  @override
  String toString() => 'RowSelectionState($active, ${ids.length})';
}

/// The selection of the book: [RowSelectionState]. Back to nothing when
/// another household opens; never stored.
@riverpod
class RowSelection extends _$RowSelection {
  @override
  RowSelectionState build() {
    ref.watch(
      currentHouseholdProvider.select((household) => household.value?.id),
    );
    // What the rows are changes with the range, the search and filters and
    // the view: hidden rows must not stay chosen.
    ref.watch(
      bookViewProvider.select(
        (view) => (view?.range, view?.mode, view?.filter),
      ),
    );
    return const RowSelectionState();
  }

  /// Starts selection mode, with [id] chosen when given.
  /// The rows are those of the list of account [accountId], or of the book:
  /// one list at a time has chosen rows.
  void enter([String? id, String? accountId]) {
    state = RowSelectionState(
      active: true,
      ids: {...state.idsIn(accountId), ?id},
      accountId: accountId,
    );
  }

  /// Leaves selection mode and chooses nothing.
  void exit() {
    if (!state.active && state.ids.isEmpty) return;
    state = const RowSelectionState();
  }

  /// Chooses [id], or takes it out when it is chosen. With [leaveWhenEmpty]
  /// (the table, where the mode is just "something is chosen"), choosing
  /// nothing leaves the mode.
  void toggle(String id, {bool leaveWhenEmpty = false, String? accountId}) {
    final ids = {...state.idsIn(accountId)};
    if (!ids.remove(id)) ids.add(id);
    state = RowSelectionState(
      active: !(leaveWhenEmpty && ids.isEmpty),
      ids: ids,
      accountId: accountId,
    );
  }

  /// Chooses exactly [ids], in selection mode.
  void selectAll(Iterable<String> ids, {String? accountId}) {
    state = RowSelectionState(
      active: true,
      ids: {...ids},
      accountId: accountId,
    );
  }
}

/// Whether the member may select rows and edit them in bulk: a member who
/// may record transactions (not a viewer, not a locked editor).
@riverpod
bool canSelectRows(Ref ref) => ref.watch(
  currentHouseholdProvider.select(
    (household) =>
        shownHouseholdOf(household)
            ?.can(HouseholdPermission.recordTransactions) ??
        false,
  ),
);

/// Whether the member may not choose [transaction] (another member's private
/// fund is on it), for the signed-in user [uid].
bool rowBlocked(Transaction transaction, String? uid) =>
    uid == null || bulkBlockOf(transaction, uid) != null;

/// Why [transaction] cannot be chosen: "Không sửa hàng loạt được Giao dịch
/// có Tài khoản riêng của {tên}", read by screen readers on the disabled row.
String blockedReasonText(
  AppLocalizations l10n,
  BookLabels labels,
  Transaction transaction,
) {
  final sides = switch (transaction) {
    Income(:final account) || Expense(:final account) => [account],
    Transfer(:final from, :final to) => [from, to],
  };
  for (final side in sides) {
    if (side case PrivateFundOf(:final membershipId)) {
      final name = labels.fundOwnerName(membershipId);
      if (name != null) return l10n.bookSelectionBlocked(name);
    }
  }
  return l10n.bookSelectionBlockedOther;
}

/// Chooses every row of the results of [view] the member may choose, even
/// the ones not scrolled to.
void selectAllResults(WidgetRef ref, BookView view) {
  final uid = ref.read(ledgerScopeProvider)?.uid;
  final ids = [
    for (final day in view.results ?? view.days)
      for (final entry in day.entries)
        if (!rowBlocked(entry.transaction, uid)) entry.transaction.id,
  ];
  if (ids.isEmpty) return;
  ref
      .read(rowSelectionProvider.notifier)
      .selectAll(ids, accountId: view.accountId);
}

/// The checkbox of a row (DESIGN `checkbox`): the box of a row that can be
/// chosen, a disabled one for a row that cannot. It is only a picture: the
/// row takes the taps and the focus, and says its state to screen readers.
class RowCheckbox extends StatelessWidget {
  /// Creates the checkbox.
  const new({super.key, required this.selected, required this.enabled});

  /// Whether the row is chosen.
  final bool selected;

  /// Whether the row can be chosen.
  final bool enabled;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ExcludeFocus(
      child: IgnorePointer(
        child: SizedBox.square(
          dimension: TransactionRowTokens.leadingIconSize,
          child: Checkbox(value: selected, onChanged: enabled ? (_) {} : null),
        ),
      ),
    ),
  );
}

/// What closes the selection mode (Esc, Back) and the [BatchActionBar] over
/// the bottom of [child], the body of the book. Nothing changes while the
/// book is not in selection mode.
class BookSelectionLayer extends ConsumerWidget {
  /// Creates the layer over [child]; [bottom] keeps the bar clear of what the
  /// shell draws at the bottom.
  const new({super.key, required this.child, this.bottom = 0, this.accountId});

  /// The account whose details [child] is; `null` for the book.
  final String? accountId;

  /// The body of the book.
  final Widget child;

  /// Space the bar keeps from the bottom edge.
  final double bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active =
        ref.watch(rowSelectionProvider.select((s) => s.activeIn(accountId))) &&
        ref.watch(canSelectRowsProvider);
    void exit() => ref.read(rowSelectionProvider.notifier).exit();
    // The same widgets whether the mode is on or not, so the body keeps its
    // scroll position and its focus when it starts or ends.
    return PopScope(
      canPop: !active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) exit();
      },
      child: CallbackShortcuts(
        bindings: {
          if (active) const SingleActivator(LogicalKeyboardKey.escape): exit,
        },
        child: Stack(
          children: [
            Positioned.fill(child: child),
            if (active)
              Positioned(
                left: 0,
                right: 0,
                bottom: bottom,
                child: const BatchActionBar(),
              ),
          ],
        ),
      ),
    );
  }
}

/// What a button of the [BatchActionBar] does.
enum BatchAction {
  /// Sets the day of every chosen transaction.
  date,

  /// Replaces the note.
  note,

  /// Moves income and expenses to an account.
  account,

  /// Files income and expenses under a category.
  category,

  /// Replaces the tags.
  tags,

  /// Moves them to the trash.
  delete,
}

/// DESIGN `batch-action-bar`: "Đã chọn N" with a ✕ that leaves the mode, and
/// the actions Đổi ngày · Ghi chú · Tài khoản tiền · Danh mục · Tag · Xoá, in
/// two rows when they do not fit one. The actions are off while nothing is
/// chosen.
class BatchActionBar extends ConsumerStatefulWidget {
  /// Creates the bar.
  const new({super.key});

  @override
  ConsumerState<BatchActionBar> createState() => _BatchActionBarState();
}

class _BatchActionBarState extends ConsumerState<BatchActionBar> {
  bool _busy = false;

  Future<void> _run(BatchAction action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await runBatchAction(context, ref, action);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final count = ref.watch(rowSelectionProvider.select((s) => s.ids.length));
    final enabled = count > 0 && !_busy;
    Widget button(BatchAction action, IconData icon, String label) =>
        TextButton.icon(
          key: ValueKey('batch-${action.name}'),
          onPressed: enabled ? () => unawaited(_run(action)) : null,
          icon: Icon(icon, size: 20),
          label: Text(label),
        );
    return Semantics(
      container: true,
      label: l10n.bookSelectionBar,
      child: Material(
        key: const ValueKey('batch-action-bar'),
        color: colors.surfaceContainerHigh,
        elevation: 3,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceSm,
            vertical: AppSpacing.spaceXs,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    key: const ValueKey('batch-exit'),
                    focusNode: ref.read(keyboardHubProvider).batchBarFocus,
                    tooltip: l10n.bookSelectionExit,
                    onPressed: () =>
                        ref.read(rowSelectionProvider.notifier).exit(),
                    icon: const Icon(Symbols.close_rounded),
                  ),
                  Expanded(
                    child: Text(
                      l10n.bookSelectionCount(count),
                      key: const ValueKey('batch-count'),
                      style: AppTypography.labelLg.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              Wrap(
                children: [
                  button(
                    BatchAction.date,
                    Symbols.calendar_today_rounded,
                    l10n.bookBatchDate,
                  ),
                  button(
                    BatchAction.note,
                    Symbols.edit_note_rounded,
                    l10n.bookBatchNote,
                  ),
                  button(
                    BatchAction.account,
                    Symbols.account_balance_wallet_rounded,
                    l10n.bookBatchAccount,
                  ),
                  button(
                    BatchAction.category,
                    Symbols.category_rounded,
                    l10n.bookBatchCategory,
                  ),
                  button(
                    BatchAction.tags,
                    Symbols.sell_rounded,
                    l10n.bookBatchTags,
                  ),
                  button(
                    BatchAction.delete,
                    Symbols.delete_rounded,
                    l10n.bookBatchDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The words of [reason] for "bỏ qua M (lý do)".
String bulkReasonText(AppLocalizations l10n, BulkSkipReason reason) =>
    switch (reason) {
      BulkSkipReason.unavailable => l10n.bookBulkReasonUnavailable,
      BulkSkipReason.privateFund => l10n.bookBulkReasonPrivateFund,
      BulkSkipReason.installment => l10n.bookBulkReasonInstallment,
      BulkSkipReason.transfer => l10n.bookBulkReasonTransfer,
      BulkSkipReason.kindMismatch => l10n.bookBulkReasonKind,
      BulkSkipReason.currency => l10n.bookBulkReasonCurrency,
      BulkSkipReason.zone => l10n.bookBulkReasonZone,
      BulkSkipReason.unchanged => l10n.bookBulkReasonUnchanged,
      BulkSkipReason.invalidValue => l10n.bookBulkReasonInvalid,
    };

/// The sentence of the confirmation of [plan]: "Đổi N Giao dịch, bỏ qua M
/// (lý do)", or, for a delete, "Chuyển N Giao dịch vào Thùng rác (khôi phục
/// trong 30 ngày)" with the same skip part.
String bulkConfirmText(
  AppLocalizations l10n,
  BulkPlan plan, {
  required bool delete,
}) {
  final reasons = [
    for (final reason in plan.skipReasons) bulkReasonText(l10n, reason),
  ].join(', ');
  if (plan.changedCount == 0) {
    return l10n.bookBulkNothing(plan.skippedCount, reasons);
  }
  if (plan.skippedCount == 0) {
    return delete
        ? l10n.bookBulkConfirmDelete(plan.changedCount)
        : l10n.bookBulkConfirmChange(plan.changedCount);
  }
  return delete
      ? l10n.bookBulkConfirmDeleteSkip(
          plan.changedCount,
          plan.skippedCount,
          reasons,
        )
      : l10n.bookBulkConfirmChangeSkip(
          plan.changedCount,
          plan.skippedCount,
          reasons,
        );
}

/// Asks for the value [action] sets, shows what it would do, and writes it
/// once confirmed (Story 11.2). On success the mode ends with a snackbar;
/// on a failure the selection stays and the snackbar says so. Over
/// [bulkOfflineLimit] transactions it needs the network.
Future<void> runBatchAction(
  BuildContext context,
  WidgetRef ref,
  BatchAction action,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final selection = ref.read(rowSelectionProvider.notifier);
  final ids = [...ref.read(rowSelectionProvider).ids];
  if (ids.isEmpty) return;
  void say(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  if (bulkNeedsNetwork(ids.length) &&
      ref.read(isOnlineProvider).value == false) {
    say(l10n.bookBulkNeedsNetwork);
    return;
  }
  final store = ref.read(ledgerStoreProvider);
  final useCase = ref.read(bulkEditTransactionsProvider);
  final uid = ref.read(ledgerScopeProvider)?.uid;
  if (store == null || useCase == null) {
    say(failureMessage(l10n, const NotFoundFailure()));
    return;
  }
  final household = shownHouseholdOf(ref.read(currentHouseholdProvider));
  final snapshot = store.current.snapshot;

  BulkChange? change;
  switch (action) {
    case BatchAction.delete:
      break;
    case BatchAction.date:
      final today = ref.read(appClockProvider)().toLocal();
      final picked = await showDatePicker(
        context: context,
        initialDate: today,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100, 12, 31),
      );
      if (picked == null || !context.mounted) return;
      change = BulkDate(CalendarDay(picked.year, picked.month, picked.day));
    case BatchAction.note:
      final text = await showDialog<String>(
        context: context,
        builder: (_) => const _BulkNoteDialog(),
      );
      if (text == null || !context.mounted) return;
      change = BulkNote(text);
    case BatchAction.account:
      if (household == null) return;
      final id = await showAccountPicker(
        context,
        language: ref.read(appLanguageProvider),
        canCreate: false,
        title: l10n.bookBatchAccount,
      );
      if (id == null || id == createAccountChoice || !context.mounted) {
        return;
      }
      change = BulkAccount(id);
    case BatchAction.category:
      if (household == null) return;
      // Income and expenses have their own categories: the kind most of
      // the chosen ones are of; the others are skipped.
      var incomes = 0;
      var expenses = 0;
      for (final id in ids) {
        switch (snapshot.transaction(id)) {
          case Income():
            incomes++;
          case Expense():
            expenses++;
          case _:
            break;
        }
      }
      final id = await showCategoryPicker(
        context,
        snapshot: snapshot,
        kind: incomes > expenses ? CategoryKind.income : CategoryKind.expense,
        subcategoriesEnabled: household.subcategoriesEnabled,
        canManage: false,
        onOpenCategories: () {},
      );
      if (id == null || !context.mounted) return;
      change = BulkCategory(id);
    case BatchAction.tags:
      final tags = await showRecordTagSheet(
        context,
        tags: const [],
        suggestions: knownTags(snapshot),
      );
      if (tags == null || !context.mounted) return;
      change = BulkTags(tags);
  }
  if (!context.mounted) return;

  final delete = action == BatchAction.delete;
  final plan = delete
      ? planBulkDelete(snapshot: snapshot, ids: ids, uid: uid)
      : planBulkEdit(snapshot: snapshot, ids: ids, change: change!, uid: uid);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => ConfirmDialog(
      title: delete ? l10n.bookBulkDeleteTitle : l10n.bookBulkConfirmTitle,
      body: bulkConfirmText(l10n, plan, delete: delete),
      actions: [
        TextButton(
          key: const ValueKey('bulk-cancel'),
          autofocus: true,
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            plan.changedCount == 0 ? l10n.commonClose : l10n.commonCancel,
          ),
        ),
        if (plan.changedCount > 0)
          TextButton(
            key: const ValueKey('bulk-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(delete ? l10n.commonDelete : l10n.bookBulkApply),
          ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  // The ledger may have moved on while the user chose: plan again from it.
  final current = ref.read(ledgerStoreProvider)?.current.snapshot ?? snapshot;
  final result = delete
      ? await useCase.delete(snapshot: current, ids: ids)
      : await useCase.edit(snapshot: current, ids: ids, change: change!);
  switch (result) {
    case Ok(:final value):
      if (context.mounted) selection.exit();
      say(
        delete
            ? l10n.bookBulkDeleted(value.changedCount)
            : l10n.bookBulkChanged(value.changedCount),
      );
    case Err(:final error):
      say(failureMessage(l10n, error));
  }
}

/// The dialog that asks the note that replaces the notes of the chosen
/// transactions; pops the note, or `null` when cancelled.
class _BulkNoteDialog extends StatefulWidget {
  const new();

  @override
  State<_BulkNoteDialog> createState() => _BulkNoteDialogState();
}

class _BulkNoteDialogState extends State<_BulkNoteDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.bookBulkNoteTitle),
      content: TextField(
        key: const ValueKey('bulk-note-field'),
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: l10n.recordNoteLabel,
          helperText: l10n.bookBulkNoteHint,
          helperMaxLines: 3,
        ),
        onSubmitted: (text) => Navigator.of(context).pop(text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: const ValueKey('bulk-note-next'),
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l10n.bookBulkNext),
        ),
      ],
    );
  }
}
