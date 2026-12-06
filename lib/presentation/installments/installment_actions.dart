import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/installments/installment_use_cases.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

String _day(CalendarDay day, AppLanguage language) =>
    formatDay(day.year, day.month, day.day, language);

/// Whether the expense [transactionId] can get a plan: it is on a card that
/// takes one and has none yet ([attachableExpenses]).
bool canAttachInstallment(LedgerSnapshot snapshot, String transactionId) {
  final expense = snapshot.transaction(transactionId);
  if (expense is! Expense) return false;
  final account = snapshot.account(switch (expense.account) {
    Owned(:final accountId) => accountId,
    _ => '',
  });
  return account != null &&
      attachableExpenses(account, snapshot).any((e) => e.id == transactionId);
}

void _fail(BuildContext context, Failure error) {
  final l10n = AppLocalizations.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('installment-failed-snackbar'),
        content: Text(failureMessage(l10n, error)),
      ),
    );
}

/// The dialog of S12 and S27 that asks for the number of months, with a live
/// preview from [previewOf] (`null` while the count is not allowed).
class _MonthsDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.body,
    required this.initial,
    required this.previewOf,
    required this.confirmLabel,
  });

  final String title;
  final String body;
  final int? initial;
  final String? Function(int months) previewOf;
  final String confirmLabel;

  @override
  State<_MonthsDialog> createState() => _MonthsDialogState();
}

class _MonthsDialogState extends State<_MonthsDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial?.toString() ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final months = int.tryParse(_controller.text);
    final preview = months == null ? null : widget.previewOf(months);
    return ConfirmDialog(
      title: widget.title,
      body: widget.body,
      status: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const ValueKey('installment-dialog-months'),
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: l10n.installmentMonthsField),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            preview ?? l10n.installmentDialogInvalid,
            key: const ValueKey('installment-dialog-preview'),
            style: AppTypography.bodyMd.copyWith(
              color: preview == null ? colors.error : colors.onSurface,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('installment-dialog-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: const ValueKey('installment-dialog-confirm'),
          onPressed: preview == null
              ? null
              : () => Navigator.of(context).pop(months),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// "Gắn Trả góp" for the expense [transactionId] (S12, or S27 after the
/// expense is picked): asks for the months, shows "đã trả x/n" worked out by
/// the app, and writes the plan (`AttachInstallment`).
Future<void> attachInstallmentFlow(
  BuildContext context,
  WidgetRef ref, {
  required String transactionId,
}) async {
  final l10n = AppLocalizations.of(context);
  final language = ref.read(appLanguageProvider);
  final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
  final expense = snapshot?.transaction(transactionId);
  final card = switch (expense) {
    Expense(account: Owned(:final accountId)) => snapshot?.account(accountId),
    _ => null,
  };
  if (snapshot == null || expense is! Expense || card == null) return;
  final today = todayOf(ref);
  final months = await showDialog<int>(
    context: context,
    builder: (context) => _MonthsDialog(
      title: l10n.installmentAttachTitle,
      body: l10n.installmentAttachBody,
      initial: null,
      confirmLabel: l10n.installmentAttach,
      previewOf: (n) {
        if (!isValidInstallmentCount(n)) return null;
        final plan = draftInstallmentPlan(
          id: '',
          expense: expense,
          card: card,
          n: n,
        );
        final progress = installmentProgress(
          plan,
          expense.amount,
          card.statementDay!,
          today,
        );
        return l10n.installmentDialogPreview(
          n,
          formatMoney(plan.partAmount, language),
          progress.paid,
        );
      },
    ),
  );
  if (months == null || !context.mounted) return;
  final useCases = ref.read(installmentUseCasesProvider);
  final now = ref.read(ledgerStateProvider).value?.snapshot;
  final result = useCases == null || now == null
      ? const Err<InstallmentPlan, Failure>(NotFoundFailure())
      : await useCases.attach(
          snapshot: now,
          transactionId: transactionId,
          n: months,
        );
  if (!context.mounted) return;
  if (result case Err(:final error)) _fail(context, error);
}

/// "Sửa" on the plan [planId]: asks for the new number of months and writes
/// it (`ChangeInstallmentCount`).
Future<void> editInstallmentFlow(
  BuildContext context,
  WidgetRef ref, {
  required String planId,
}) async {
  final l10n = AppLocalizations.of(context);
  final language = ref.read(appLanguageProvider);
  final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
  final plan = snapshot?.installmentPlan(planId);
  if (snapshot == null || plan == null) return;
  final today = todayOf(ref);
  final entry = cardInstallmentOf(plan, snapshot, today);
  final statementDay = snapshot.account(plan.cardAccountId)?.statementDay;
  if (entry == null || statementDay == null) return;
  final months = await showDialog<int>(
    context: context,
    builder: (context) => _MonthsDialog(
      title: l10n.installmentEditTitle,
      body: l10n.installmentEditBody,
      initial: plan.n,
      confirmLabel: l10n.commonSave,
      previewOf: (n) {
        if (!isValidInstallmentCount(n) ||
            n == plan.n ||
            n <= entry.progress.paid) {
          return null;
        }
        final changed = plan.withSchedule(
          n: n,
          partAmount: installmentPartAmount(entry.expense.amount, n),
        );
        final progress = installmentProgress(
          changed,
          entry.expense.amount,
          statementDay,
          today,
        );
        return l10n.installmentDialogPreview(
          n,
          formatMoney(changed.partAmount, language),
          progress.paid,
        );
      },
    ),
  );
  if (months == null || !context.mounted) return;
  final useCases = ref.read(installmentUseCasesProvider);
  final now = ref.read(ledgerStateProvider).value?.snapshot;
  final result = useCases == null || now == null
      ? const Err<InstallmentPlan, Failure>(NotFoundFailure())
      : await useCases.change(
          snapshot: now,
          planId: planId,
          n: months,
          today: today,
        );
  if (!context.mounted) return;
  if (result case Err(:final error)) _fail(context, error);
}

/// "Tất toán sớm" on the plan [planId]: says what happens to the part not yet
/// due, then writes the settlement (`SettleInstallmentEarly`).
Future<void> settleInstallmentFlow(
  BuildContext context,
  WidgetRef ref, {
  required String planId,
}) async {
  final l10n = AppLocalizations.of(context);
  final language = ref.read(appLanguageProvider);
  final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
  final plan = snapshot?.installmentPlan(planId);
  if (snapshot == null || plan == null) return;
  final today = todayOf(ref);
  final entry = cardInstallmentOf(plan, snapshot, today);
  final statementDay = snapshot.account(plan.cardAccountId)?.statementDay;
  if (entry == null || statementDay == null) return;
  final next = installmentNextCycle(statementDay, today);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => ConfirmDialog(
      title: l10n.installmentSettleTitle,
      body: l10n.installmentSettleBody(
        formatMoney(entry.progress.remaining, language),
        _day(next, language),
      ),
      actions: [
        TextButton(
          key: const ValueKey('installment-settle-cancel'),
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: const ValueKey('installment-settle-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.installmentSettle),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final useCases = ref.read(installmentUseCasesProvider);
  final now = ref.read(ledgerStateProvider).value?.snapshot;
  final result = useCases == null || now == null
      ? const Err<InstallmentPlan, Failure>(NotFoundFailure())
      : await useCases.settle(snapshot: now, planId: planId, today: today);
  if (!context.mounted) return;
  if (result case Err(:final error)) _fail(context, error);
}

/// "Gắn Trả góp" on S27: lists the expenses of [card] without a plan and
/// goes on with [attachInstallmentFlow] for the one picked.
Future<void> pickAttachInstallmentExpense(
  BuildContext context,
  WidgetRef ref, {
  required Account card,
}) async {
  final l10n = AppLocalizations.of(context);
  final language = ref.read(appLanguageProvider);
  final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
  if (snapshot == null) return;
  final expenses = attachableExpenses(card, snapshot);
  final picked = await showDialog<String>(
    context: context,
    builder: (context) => ConfirmDialog(
      title: l10n.installmentPickExpenseTitle,
      body: expenses.isEmpty ? l10n.installmentPickExpenseEmpty : '',
      status: expenses.isEmpty
          ? null
          : SizedBox(
              width: double.maxFinite,
              height: 280,
              // The dialog paints a background; ListTile needs a Material
              // of its own to show ink on.
              child: Material(
                type: MaterialType.transparency,
                child: ListView(
                  key: const ValueKey('installment-pick-list'),
                  children: [
                    for (final expense in expenses)
                      ListTile(
                        key: ValueKey('installment-pick-${expense.id}'),
                        title: Text(
                          l10n.installmentPickExpenseRow(
                            _day(expense.occurredOn, language),
                            formatMoney(expense.amount, language),
                          ),
                        ),
                        subtitle: expense.note.isEmpty
                            ? null
                            : Text(expense.note),
                        onTap: () => Navigator.of(context).pop(expense.id),
                      ),
                  ],
                ),
              ),
            ),
      actions: [
        TextButton(
          key: const ValueKey('installment-pick-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
      ],
    ),
  );
  if (picked == null || !context.mounted) return;
  await attachInstallmentFlow(context, ref, transactionId: picked);
}

/// The "Sửa" and "Tất toán sớm" buttons of the plan `planId` (S12, S27).
/// "Tất toán sớm" shows only while some part is still due after the next
/// statement cycle.
class InstallmentActions extends ConsumerWidget {
  /// Creates the buttons for [entry].
  const new({super.key, required this.entry});

  /// The plan and its progress.
  final CardInstallment entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final snapshot = ref.watch(ledgerStateProvider).value?.snapshot;
    final statementDay = snapshot
        ?.account(entry.plan.cardAccountId)
        ?.statementDay;
    final canSettle =
        statementDay != null &&
        !entry.progress.isDone &&
        canSettleInstallmentEarly(entry.plan, statementDay, todayOf(ref));
    final id = entry.plan.id;
    return Wrap(
      spacing: AppSpacing.spaceSm,
      runSpacing: AppSpacing.spaceXs,
      children: [
        if (!entry.progress.isDone)
          TextButton(
            key: ValueKey('installment-edit-$id'),
            onPressed: () =>
                unawaited(editInstallmentFlow(context, ref, planId: id)),
            child: Text(l10n.installmentEdit),
          ),
        if (canSettle)
          TextButton(
            key: ValueKey('installment-settle-$id'),
            onPressed: () =>
                unawaited(settleInstallmentFlow(context, ref, planId: id)),
            child: Text(l10n.installmentSettle),
          ),
      ],
    );
  }
}
