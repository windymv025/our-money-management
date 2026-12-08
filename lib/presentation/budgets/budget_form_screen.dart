import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/budgets/budget_use_cases.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_form_layout.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/budgets/budget_labels.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The form of the budget of one expense category for one period (Story
/// 10.1): a full-screen child page, a root route outside the navigation
/// shell (a back arrow, no bottom bar or sidebar), behind a
/// [WriteAccessGate] of manage_accounts_and_categories (the owner only).
///
/// The title is "Ngân sách {Danh mục}". The fields, in order: "Danh mục" and
/// "Kỳ" (both fixed here), the limit ([AmountInput] with the numeric
/// keypad while it has the focus) and, while the period has no limit of its
/// own and an earlier one has, "Sao từ Kỳ trước: X", a button that fills the
/// field. "Lưu · X" is off until the limit is above 0 and says why under it.
/// Saving writes on the device, in the household's main currency, and goes
/// back. Closing with unsaved changes asks "Bỏ thay đổi?" first. A category
/// that is gone, or is not an expense category, shows "Danh mục này không
/// còn".
class BudgetFormScreen extends ConsumerStatefulWidget {
  /// Creates the form of [categoryId] for the period labelled [periodLabel].
  const new({super.key, required this.categoryId, required this.periodLabel});

  /// The expense category.
  final String categoryId;

  /// The period, `YYYY-MM`.
  final String periodLabel;

  @override
  ConsumerState<BudgetFormScreen> createState() => _BudgetFormScreenState();
}

class _BudgetFormScreenState extends ConsumerState<BudgetFormScreen> {
  final FocusNode _amountFocus = FocusNode(debugLabel: 'BudgetForm amount');
  AmountInputController? _amount;
  String? _initialExpression;
  bool _keypadOpen = false;
  bool _busy = false;
  bool _canWrite = false;
  bool _closing = false;
  Failure? _failure;

  @override
  void initState() {
    super.initState();
    _amountFocus.addListener(_amountFocusChanged);
  }

  @override
  void dispose() {
    _amountFocus.dispose();
    _amount?.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _amountFocusChanged() {
    // A keyboard user reaching the amount field opens the keypad.
    if (_amountFocus.hasFocus &&
        !_keypadOpen &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      setState(() => _keypadOpen = true);
    }
  }

  bool get _dirty =>
      _initialExpression != null && _amount?.expression != _initialExpression;

  /// Fills the form once: with the limit of the period when it has its own,
  /// otherwise empty.
  void _load(LedgerSnapshot snapshot, String currency) {
    final own = ownBudget(snapshot, widget.categoryId, widget.periodLabel);
    _amount = AmountInputController(
      currency: currency,
      initial: own != null && own.amount.currency == currency
          ? own.amount
          : null,
    )..addListener(_changed);
    _initialExpression = _amount!.expression;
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
    _closing = true;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.reports);
    }
  }

  /// The limit typed when it is above 0, otherwise `null`.
  Money? get _typedAmount {
    final amount = _amount;
    if (amount == null) return null;
    return switch (amount.evaluation) {
      Ok(:final value) when value.money.minor > 0 => value.money,
      _ => null,
    };
  }

  /// Why "Lưu" is off, or `null` when the form can be saved.
  String? _reason(AppLocalizations l10n) {
    final amount = _amount;
    if (amount == null || _typedAmount != null) return null;
    return switch (amount.evaluation) {
      Err(error: EmptyAmountExpression() || ZeroAmount()) ||
      Ok() => l10n.budgetAmountRequired,
      Err(:final error) => amountExpressionErrorMessage(
        l10n,
        error,
        amount.currency,
      ),
    };
  }

  Future<void> _save() async {
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    final amount = _typedAmount;
    if (_busy || _closing || !_canWrite || snapshot == null || amount == null) {
      return;
    }
    final useCases = ref.read(budgetUseCasesProvider);
    if (useCases == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final result = await useCases.set(
      snapshot: snapshot,
      categoryId: widget.categoryId,
      periodLabel: widget.periodLabel,
      amount: amount,
    );
    if (!mounted) return;
    switch (result) {
      case Ok():
        _leave();
      case Err(:final error):
        setState(() {
          _busy = false;
          _failure = error;
        });
    }
  }

  /// Puts [copied] in the limit field.
  void _fillWith(Money copied) {
    _amount?.replaceText(amountExpressionOf(copied), AppLanguage.en);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(currentHouseholdProvider).value;
    final ledger = ref.watch(ledgerStateProvider).value;
    final language = ref.watch(appLanguageProvider);
    final category = ledger?.snapshot.category(widget.categoryId);
    final usable =
        category != null &&
        category.deletedAt == null &&
        category.kind == CategoryKind.expense;
    final title = l10n.budgetFormTitle(category?.name ?? '');
    final Widget body;
    if (household == null || ledger == null || !ledger.loaded) {
      body = const Center(child: CircularProgressIndicator());
    } else if (!usable && _initialExpression == null) {
      body = EmptyState(
        key: const ValueKey('budget-form-gone'),
        icon: AppDestination.reports.icon,
        title: l10n.budgetCategoryGoneTitle,
        body: l10n.budgetCategoryGoneBody,
      );
    } else {
      if (_initialExpression == null) {
        _load(ledger.snapshot, household.mainCurrency);
      }
      body = WriteAccessGate(
        permission: HouseholdPermission.manageAccountsAndCategories,
        builder: (context, canWrite) {
          _canWrite = canWrite;
          return _buildForm(
            context,
            snapshot: ledger.snapshot,
            language: language,
            canWrite: canWrite,
          );
        },
      );
    }
    return PopScope(
      canPop: !_dirty || _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: Scaffold(
        appBar: AppTopBar(
          title: title,
          leading: AppTopBarLeading.back,
          onLeadingPressed: () => unawaited(_close()),
        ),
        body: body,
      ),
    );
  }

  /// A box with a fixed [value] under [label], not a button.
  Widget _readOnlyField(String label, String value, Key key) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      label: l10n.recordFieldSemantics(label, value),
      excludeSemantics: true,
      child: InputDecorator(
        key: key,
        decoration: recordFieldDecoration(label, alwaysFloating: true),
        child: Text(
          value,
          style: AppTypography.bodyLg.copyWith(
            color: context.appColors.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _buildForm(
    BuildContext context, {
    required LedgerSnapshot snapshot,
    required AppLanguage language,
    required bool canWrite,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final amount = _amount!;
    final enabled = !_busy;
    final reason = _reason(l10n);
    final failure = _failure;
    final typed = _typedAmount;
    final own = ownBudget(snapshot, widget.categoryId, widget.periodLabel);
    final copied = own == null
        ? effectiveBudget(snapshot, widget.categoryId, widget.periodLabel)
        : null;
    final copiedText = copied == null
        ? null
        : l10n.budgetCopiedFrom(formatMoney(copied.amount, language));

    final fields = FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _readOnlyField(
            l10n.budgetFormCategoryLabel,
            categoryLabel(snapshot, widget.categoryId) ?? '',
            const ValueKey('budget-form-category'),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          _readOnlyField(
            l10n.budgetFormPeriodLabel,
            budgetPeriodText(l10n, widget.periodLabel),
            const ValueKey('budget-form-period'),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          AmountInput(
            key: const ValueKey('budget-form-amount'),
            controller: amount,
            language: language,
            focusNode: _amountFocus,
            label: l10n.budgetFormAmountLabel,
            onTap: () {
              if (!_keypadOpen) setState(() => _keypadOpen = true);
            },
            onSubmitted: () => unawaited(_save()),
          ),
          if (copied != null && copiedText != null) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            Semantics(
              button: true,
              container: true,
              hint: l10n.budgetCopiedFill,
              label: copiedText,
              excludeSemantics: true,
              onTap: canWrite && enabled
                  ? () => _fillWith(copied.amount)
                  : null,
              child: InkWell(
                key: const ValueKey('budget-form-copied'),
                onTap: canWrite && enabled
                    ? () => _fillWith(copied.amount)
                    : null,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadius.md),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Symbols.content_copy_rounded,
                        size: 18,
                        color: colors.primary,
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: Text(
                          copiedText,
                          style: AppTypography.bodyMd.copyWith(
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (failure != null) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            Semantics(
              liveRegion: true,
              child: FieldError(
                key: const ValueKey('budget-form-failure'),
                message: failureMessage(l10n, failure),
              ),
            ),
          ],
        ],
      ),
    );

    final saveButton = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            hint: reason,
            child: FilledButton(
              key: const ValueKey('budget-form-save'),
              onPressed: canWrite && enabled && reason == null
                  ? () => unawaited(_save())
                  : null,
              child: Text(
                typed == null
                    ? l10n.commonSave
                    : l10n.budgetSave(formatMoney(typed, language)),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
        if (reason != null && canWrite)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: ExcludeSemantics(
              child: Text(
                reason,
                key: const ValueKey('budget-form-save-reason'),
                textAlign: TextAlign.center,
                style: AppTypography.bodySm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );

    return AmountFormLayout(
      fields: fields,
      saveButton: saveButton,
      keypad: _keypadOpen
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.spaceSm,
                    ),
                    child: TextButton.icon(
                      key: const ValueKey('budget-form-hide-keypad'),
                      onPressed: () => setState(() => _keypadOpen = false),
                      icon: const Icon(Symbols.keyboard_hide_rounded),
                      label: Text(l10n.recordHideKeypad),
                    ),
                  ),
                ),
                AmountKeypad(controller: amount, language: language),
              ],
            )
          : null,
    );
  }
}
