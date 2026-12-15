import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/balance_adjustment.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_form_layout.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// "Điều chỉnh số dư" (FR-8, UX HV-18), the balance adjustment of money
/// account [accountId]: a root route outside the navigation shell
/// ([FullScreenPage], ✕, no bottom bar or sidebar), laid out by
/// [AmountFormLayout]. It sits behind a [WriteAccessGate] of
/// manage_accounts_and_categories for a shared account (the owner), and of
/// manage_own_private_funds for a private fund, which only its owner reads
/// (an editor too; Story 6.2, D-1). Only a member who may manage categories
/// lets [AdjustBalance] create the hidden adjustment category.
///
/// It shows the account's name and "Số dư hiện tại: X", then the amount
/// field "Số dư thực tế" (zero allowed, negative with a `−` first; its
/// result line is the new balance) with its keypad. Once the field holds an
/// amount: "Chênh lệch: +X" (`income-text`) or "Chênh lệch: −X"
/// (`expense-text`), or "Số dư đã khớp, không cần điều chỉnh." with "Lưu"
/// off. The day is always today: no date and no note field.
///
/// "Lưu" records the difference ([AdjustBalance]) and goes back to S26,
/// online or not; a failure shows in a snackbar and the screen stays.
/// Closing after typing asks "Bỏ thay đổi?" first.
class BalanceAdjustmentScreen extends ConsumerStatefulWidget {
  /// Creates the adjustment of account [accountId].
  const new({super.key, required this.accountId});

  /// The ID of the account adjusted.
  final String accountId;

  @override
  ConsumerState<BalanceAdjustmentScreen> createState() =>
      _BalanceAdjustmentScreenState();
}

class _BalanceAdjustmentScreenState
    extends ConsumerState<BalanceAdjustmentScreen> {
  AmountInputController? _amount;
  bool _busy = false;
  bool _closing = false;

  bool get _dirty => _amount?.expression.isNotEmpty ?? false;

  @override
  void dispose() {
    _amount?.dispose();
    super.dispose();
  }

  AmountInputController _controllerFor(String currency) {
    final controller = _amount;
    if (controller != null) {
      controller.currency = currency;
      return controller;
    }
    return _amount = AmountInputController(currency: currency, allowZero: true)
      ..addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _close() async {
    if (_closing) return;
    if (_dirty) {
      final l10n = AppLocalizations.of(context);
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => ConfirmDialog(
          title: l10n.discardChangesTitle,
          body: l10n.discardChangesBody,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.discardChangesKeepEditing),
            ),
            TextButton(
              key: const ValueKey('balance-adjustment-discard'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.discardChangesDiscard),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    _leave();
  }

  void _leave() {
    setState(() => _closing = true);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(
        AppRoutes.accountDetail(AppDestination.accounts, widget.accountId),
      );
    }
  }

  Future<void> _save(Money actual) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final useCases = ref.read(transactionUseCasesProvider);
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    final household = ref.read(currentHouseholdProvider).value;
    final account = snapshot?.account(widget.accountId);
    final messenger = ScaffoldMessenger.of(context);
    final Result<void, Failure> result;
    if (useCases == null || snapshot == null || household == null) {
      result = const Err(NotFoundFailure());
    } else {
      setState(() => _busy = true);
      final now = ref.read(appClockProvider)();
      result = await useCases.adjustBalance(
        snapshot: snapshot,
        householdId: household.id,
        accountId: widget.accountId,
        actual: actual,
        today: CalendarDay.localDateOf(now),
        now: now,
        categoryName: l10n.balanceAdjustmentCategoryName,
        mainCurrency: household.mainCurrency,
        fxToMain: account != null && account.currency != household.mainCurrency
            ? (ref.read(goldTypesByCodeProvider)[account.currency]?.fxToMain ??
                  ref.read(currencyRatesProvider).value?[account.currency])
            : null,
        canManageCategories: household.can(
          HouseholdPermission.manageAccountsAndCategories,
        ),
      );
      if (!mounted) return;
      setState(() => _busy = false);
    }
    switch (result) {
      case Ok():
        _leave();
      case Err(:final error):
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const ValueKey('balance-adjustment-failure'),
              content: Text(failureMessage(l10n, error)),
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(currentHouseholdProvider).value;
    final ledger = ref.watch(ledgerStateProvider).value;
    final language = ref.watch(appLanguageProvider);
    final account = ledger?.snapshot.account(widget.accountId);
    Widget body;
    if (household == null || ledger == null || !ledger.loaded) {
      body = const Center(child: CircularProgressIndicator());
    } else if (account == null ||
        account.deletedAt != null ||
        account.type == AccountType.debitCard) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceLg),
          child: Text(
            l10n.failureNotFound,
            key: const ValueKey('balance-adjustment-not-found'),
            textAlign: TextAlign.center,
            style: AppTypography.bodyLg.copyWith(
              color: context.appColors.onSurfaceVariant,
            ),
          ),
        ),
      );
    } else {
      final amount = _controllerFor(account.currency);
      body = WriteAccessGate(
        permission: account.visibility is PrivateVisibility
            ? HouseholdPermission.manageOwnPrivateFunds
            : HouseholdPermission.manageAccountsAndCategories,
        builder: (context, canWrite) => _buildForm(
          context,
          account: account,
          snapshot: ledger.snapshot,
          amount: amount,
          language: language,
          canWrite: canWrite,
        ),
      );
    }
    return PopScope(
      canPop: !_dirty || _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: FullScreenPage(
        title: l10n.balanceAdjustmentTitle,
        onClose: () => unawaited(_close()),
        child: body,
      ),
    );
  }

  Widget _buildForm(
    BuildContext context, {
    required Account account,
    required LedgerSnapshot snapshot,
    required AmountInputController amount,
    required AppLanguage language,
    required bool canWrite,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final balance = accountBalance(account, snapshot);
    final actual = switch (amount.evaluation) {
      Ok(:final value) => value.money,
      Err() => null,
    };
    final difference = actual == null
        ? null
        : adjustmentDifference(snapshot, account, actual);
    final Widget? outcome;
    if (difference == null) {
      outcome = null;
    } else if (difference.minor == 0) {
      outcome = Text(
        l10n.balanceAdjustmentMatches,
        key: const ValueKey('balance-adjustment-matches'),
        style: AppTypography.bodyLg.copyWith(color: colors.onSurfaceVariant),
      );
    } else {
      final up = difference.minor > 0;
      final spoken = spokenMoney(
        l10n,
        language,
        Money(difference.minor.abs(), difference.currency),
      );
      outcome = Text(
        l10n.balanceAdjustmentDifference(
          formatSignedMoney(difference, AmountTone.income, language),
        ),
        key: const ValueKey('balance-adjustment-difference'),
        semanticsLabel: up
            ? l10n.balanceAdjustmentDifferenceUpSpoken(spoken)
            : l10n.balanceAdjustmentDifferenceDownSpoken(spoken),
        style: AppTypography.labelLg.copyWith(
          color: up ? colors.incomeText : colors.expenseText,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    }
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          account.name,
          style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        Text(
          l10n.balanceAdjustmentCurrent(
            formatSignedMoney(balance, AmountTone.neutral, language),
          ),
          key: const ValueKey('balance-adjustment-current'),
          semanticsLabel: l10n.balanceAdjustmentCurrent(
            spokenMoney(l10n, language, balance),
          ),
          style: AppTypography.bodyLg.copyWith(
            // A negative balance has its `−` in `expense-text`.
            color: moneyColor(
              colors,
              balance,
              AmountTone.neutral,
              neutral: colors.onSurfaceVariant,
            ),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        AmountInput(
          key: const ValueKey('balance-adjustment-amount'),
          controller: amount,
          language: language,
          label: l10n.balanceAdjustmentActualLabel,
          autofocus: true,
          onSubmitted: canWrite && difference != null && difference.minor != 0
              ? () => unawaited(_save(actual!))
              : null,
        ),
        if (outcome != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          outcome,
        ],
      ],
    );
    final canSave =
        canWrite &&
        !_busy &&
        actual != null &&
        difference != null &&
        difference.minor != 0;
    return AmountFormLayout(
      fields: fields,
      saveButton: FilledButton(
        key: const ValueKey('balance-adjustment-save'),
        onPressed: canSave ? () => unawaited(_save(actual)) : null,
        child: Text(l10n.commonSave),
      ),
      keypad: AmountKeypad(controller: amount, language: language),
    );
  }
}
