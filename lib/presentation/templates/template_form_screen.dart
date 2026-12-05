import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart'
    show NameError, validateName;
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/templates/template_use_cases.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_form_layout.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_form_screen.dart'
    show amountToneOf, transactionKindLabel;
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The form of a transaction template (FR-16, Story 3.14): create one when
/// [templateId] is `null`, otherwise edit that template. A root route
/// outside the navigation shell ([FullScreenPage], ✕, no bottom bar or
/// sidebar), laid out by [AmountFormLayout] with the "Lưu" bar stuck to the
/// bottom, behind a [WriteAccessGate] of record_transactions.
///
/// The fields, in order: "Tên Mẫu"; Chi | Thu | Chuyển khoản (locked when
/// editing; a change drops a category of the other kind, as on S11); the
/// amount, "Số tiền (không bắt buộc)", with the numeric keypad while it has
/// the focus; for income and expense "Danh mục" and "Tài khoản tiền", for a
/// transfer "Nguồn", ⇄ and "Đích"; "Ghi chú"; the "Tag" chip. No day, time
/// or fee. The pickers are those of S11.
///
/// While something is missing, "Lưu" is off and says why under it. Saving
/// writes on the device and goes back where the form was opened from,
/// online or not (S31 when there is nothing to pop). Editing adds "Xoá
/// Mẫu", which asks first. Closing with unsaved changes asks "Bỏ thay
/// đổi?" first. A template that is gone shows "Mẫu này không còn".
class TemplateFormScreen extends ConsumerStatefulWidget {
  /// Creates the form for a new template, or for template [templateId].
  const new({super.key, this.templateId});

  /// The template edited, or `null` to create one.
  final String? templateId;

  @override
  ConsumerState<TemplateFormScreen> createState() => _TemplateFormScreenState();
}

/// The values of the form, compared to tell whether something changed.
typedef _Values = ({
  String name,
  TransactionKind kind,
  String expression,
  String? categoryId,
  String? accountId,
  String? toAccountId,
  String note,
  String tags,
});

class _TemplateFormScreenState extends ConsumerState<TemplateFormScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final FocusNode _nameFocus = FocusNode(debugLabel: 'TemplateForm name');
  final FocusNode _noteFocus = FocusNode(debugLabel: 'TemplateForm note');
  final FocusNode _amountFocus = FocusNode(debugLabel: 'TemplateForm amount');
  AmountInputController? _amount;
  TransactionKind _kind = TransactionKind.expense;
  String? _categoryId;
  String? _accountId;
  String? _toAccountId;
  List<String> _tags = const [];
  bool _keypadOpen = false;
  bool _busy = false;
  bool _canWrite = false;
  Failure? _failure;
  _Values? _initial;
  bool _closing = false;

  bool get _editing => widget.templateId != null;

  @override
  void initState() {
    super.initState();
    _name.addListener(_changed);
    _note.addListener(_changed);
    _nameFocus.addListener(_textFieldFocusChanged);
    _noteFocus.addListener(_textFieldFocusChanged);
    _amountFocus.addListener(_amountFocusChanged);
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    _nameFocus.dispose();
    _noteFocus.dispose();
    _amountFocus.dispose();
    _amount?.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// A text field with the platform keyboard takes the focus: the numeric
  /// keypad closes, as on S11.
  void _textFieldFocusChanged() {
    if ((_nameFocus.hasFocus || _noteFocus.hasFocus) && _keypadOpen) {
      setState(() => _keypadOpen = false);
    }
  }

  void _amountFocusChanged() {
    // A keyboard user reaching the amount field opens the keypad; a focus
    // given back after a picker closes does not change it.
    if (_amountFocus.hasFocus &&
        !_keypadOpen &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      setState(() => _keypadOpen = true);
    }
  }

  _Values get _values => (
    name: _name.text,
    kind: _kind,
    expression: _amount?.expression ?? '',
    categoryId: _categoryId,
    accountId: _accountId,
    toAccountId: _toAccountId,
    note: _note.text,
    tags: _tags.join('\n'),
  );

  bool get _dirty => _initial != null && _values != _initial;

  /// The account [id] when the form may show it: in the ledger and not
  /// deleted.
  static String? _liveAccount(LedgerSnapshot snapshot, String? id) {
    if (id == null) return null;
    final account = snapshot.account(id);
    return account == null || account.deletedAt != null ? null : id;
  }

  /// Fills the form once: from [template] when editing (a deleted account
  /// or category is left empty), otherwise empty on "Chi".
  void _load(
    TransactionTemplate? template,
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    AppLanguage language,
  ) {
    Money? amount;
    if (template != null) {
      _kind = template.kind;
      _name.text = template.name;
      final categoryId = template.categoryId;
      final category = categoryId == null
          ? null
          : snapshot.category(categoryId);
      _categoryId = category != null && category.deletedAt == null
          ? categoryId
          : null;
      _accountId = _liveAccount(snapshot, template.accountId);
      _toAccountId = _liveAccount(snapshot, template.toAccountId);
      _note.text = template.note;
      _tags = List.unmodifiable(template.tags);
      amount = template.amount;
    }
    final account = _accountId == null ? null : snapshot.account(_accountId!);
    final currency = account?.currency ?? household.mainCurrency;
    _amount = AmountInputController(
      currency: currency,
      initial: amount?.currency == currency ? amount : null,
    )..addListener(_changed);
    _initial = _values;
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
      context.go(AppRoutes.templates);
    }
  }

  void _setKind(LedgerSnapshot snapshot, TransactionKind kind) {
    if (kind == _kind) return;
    setState(() {
      _kind = kind;
      final categoryId = _categoryId;
      if (categoryId != null &&
          snapshot.category(categoryId)?.kind != categoryKindOf(kind)) {
        _categoryId = null;
      }
      // The destination stays, as in S11; only a transfer saves it.
    });
  }

  void _setAccount(LedgerSnapshot snapshot, String id) {
    final account = snapshot.account(id);
    if (account == null) return;
    setState(() {
      _accountId = id;
      if (_toAccountId == id) _toAccountId = null;
    });
    _amount?.currency = account.currency;
  }

  void _setToAccount(LedgerSnapshot snapshot, String id) {
    if (snapshot.account(id) == null || id == _accountId) return;
    setState(() => _toAccountId = id);
  }

  void _swap(LedgerSnapshot snapshot, CurrentHousehold household) {
    setState(() {
      final from = _accountId;
      _accountId = _toAccountId;
      _toAccountId = from;
    });
    final source = _accountId;
    _amount?.currency =
        (source == null ? null : snapshot.account(source)?.currency) ??
        household.mainCurrency;
  }

  Future<void> _pickCategory(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
  ) async {
    final kind = categoryKindOf(_kind);
    if (kind == null) return;
    final router = GoRouter.of(context);
    final id = await showCategoryPicker(
      context,
      snapshot: snapshot,
      kind: kind,
      subcategoriesEnabled: household.subcategoriesEnabled,
      canManage: household.can(HouseholdPermission.manageAccountsAndCategories),
      selectedId: _categoryId,
      onOpenCategories: () =>
          unawaited(router.push<void>(AppRoutes.categories)),
    );
    if (!mounted || id == null) return;
    setState(() => _categoryId = id);
  }

  Future<void> _pickAccount(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    AppLanguage language, {
    required bool destination,
  }) async {
    final l10n = AppLocalizations.of(context);
    final transfer = _kind == TransactionKind.transfer;
    final id = await showAccountPicker(
      context,
      snapshot: snapshot,
      mainCurrency: household.mainCurrency,
      language: language,
      canCreate: household.can(HouseholdPermission.manageAccountsAndCategories),
      selectedId: destination ? _toAccountId : _accountId,
      title: destination
          ? l10n.recordPickTo
          : transfer
          ? l10n.recordPickFrom
          : null,
      disabledId: destination ? _accountId : null,
      disabledReason: destination ? l10n.recordToIsFrom : null,
    );
    if (!mounted || id == null) return;
    final choose = destination ? _setToAccount : _setAccount;
    if (id != createAccountChoice) {
      choose(snapshot, id);
      return;
    }
    // "Tạo Tài khoản tiền": when exactly one new account is there once S25
    // closes, choose it.
    final known = {
      for (final account in pickableAccounts(snapshot)) account.id,
    };
    await context.push<void>(AppRoutes.newMoneyAccount);
    if (!mounted) return;
    final after = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (after == null) return;
    final added = [
      for (final account in pickableAccounts(after))
        if (!known.contains(account.id)) account.id,
    ];
    if (added.length == 1) choose(after, added.single);
  }

  Future<void> _editTags(LedgerSnapshot snapshot) async {
    final tags = await showRecordTagSheet(
      context,
      tags: _tags,
      suggestions: knownTags(snapshot),
    );
    if (!mounted || tags == null) return;
    setState(() => _tags = List.unmodifiable(tags));
  }

  /// The amount typed: `Ok(null)` when the field is empty (a template may
  /// have no amount), `Ok(money)`, or why it is not an amount.
  Result<Money?, AmountExpressionError> get _typedAmount {
    final amount = _amount;
    if (amount == null) return const Ok(null);
    return switch (amount.evaluation) {
      Err(error: EmptyAmountExpression()) => const Ok(null),
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(value.money),
    };
  }

  /// Why "Lưu" is off, the first that applies; `null` when the form can be
  /// saved: the name, the amount (empty is fine; not 0, above 0 for a
  /// transfer), then the category and the account, or the source, the
  /// destination and a destination in another currency than the source.
  String? _reason(AppLocalizations l10n, LedgerSnapshot snapshot) {
    final amount = _amount;
    if (amount == null) return null;
    switch (validateName(_name.text, templateNameMaxLength)) {
      case NameError.empty:
        return l10n.templateFormNameEmpty;
      case NameError.tooLong:
        return l10n.accountFormNameTooLong(templateNameMaxLength);
      case null:
        break;
    }
    final transfer = _kind == TransactionKind.transfer;
    switch (_typedAmount) {
      case Err(error: ZeroAmount()) when transfer:
        return l10n.recordTransferAmountPositive;
      case Err(:final error):
        return amountExpressionErrorMessage(l10n, error, amount.currency);
      case Ok(value: final money?) when transfer && money.minor <= 0:
        return l10n.recordTransferAmountPositive;
      case Ok():
        break;
    }
    if (!transfer) {
      if (_categoryId == null) return l10n.recordPickCategory;
      if (_accountId == null) return l10n.recordPickAccount;
      return null;
    }
    if (_accountId == null) return l10n.recordPickFrom;
    final toAccountId = _toAccountId;
    if (toAccountId == null) return l10n.recordPickTo;
    if (snapshot.account(toAccountId)?.currency != amount.currency) {
      return l10n.recordTransferSameCurrency;
    }
    return null;
  }

  Future<void> _save() async {
    final accountId = _accountId;
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (_busy ||
        _closing ||
        !_canWrite ||
        accountId == null ||
        snapshot == null ||
        _reason(AppLocalizations.of(context), snapshot) != null) {
      return;
    }
    final amount = switch (_typedAmount) {
      Ok(:final value) => value,
      Err() => null,
    };
    final useCases = ref.read(templateUseCasesProvider);
    if (useCases == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    final transfer = _kind == TransactionKind.transfer;
    setState(() {
      _busy = true;
      _failure = null;
    });
    final result = await useCases.save(
      snapshot: snapshot,
      templateId: widget.templateId,
      draft: TemplateDraft(
        kind: _kind,
        name: _name.text,
        amount: amount,
        accountId: accountId,
        toAccountId: transfer ? _toAccountId : null,
        categoryId: transfer ? null : _categoryId,
        note: _note.text,
        tags: _tags,
      ),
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

  Future<void> _delete() async {
    final id = widget.templateId;
    if (id == null || _busy || _closing || !_canWrite) return;
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.templateDeleteTitle,
        body: l10n.templateDeleteBody,
        actions: [
          TextButton(
            key: const ValueKey('template-delete-cancel'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('template-delete-confirm'),
            style: TextButton.styleFrom(foregroundColor: colors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final useCases = ref.read(templateUseCasesProvider);
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (useCases == null || snapshot == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final result = await useCases.delete(snapshot: snapshot, templateId: id);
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(currentHouseholdProvider).value;
    final ledger = ref.watch(ledgerStateProvider).value;
    final language = ref.watch(appLanguageProvider);
    final id = widget.templateId;
    final template = id == null ? null : ledger?.snapshot.template(id);
    final title = _editing
        ? l10n.templateFormEditTitle
        : l10n.templateFormNewTitle;
    final Widget body;
    if (household == null || ledger == null || !ledger.loaded) {
      body = const Center(child: CircularProgressIndicator());
    } else if (id != null &&
        _initial == null &&
        (template == null || template.deletedAt != null)) {
      body = EmptyState(
        key: const ValueKey('template-form-gone'),
        icon: AppDestination.templates.icon,
        title: l10n.templateNotFoundTitle,
        body: l10n.templateNotFoundBody,
      );
    } else {
      if (_initial == null) {
        _load(template, ledger.snapshot, household, language);
      }
      body = WriteAccessGate(
        permission: HouseholdPermission.recordTransactions,
        builder: (context, canWrite) {
          _canWrite = canWrite;
          return _buildForm(
            context,
            snapshot: ledger.snapshot,
            household: household,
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
      child: FullScreenPage(
        title: title,
        onClose: () => unawaited(_close()),
        child: body,
      ),
    );
  }

  Widget _buildForm(
    BuildContext context, {
    required LedgerSnapshot snapshot,
    required CurrentHousehold household,
    required AppLanguage language,
    required bool canWrite,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final amount = _amount!;
    final enabled = !_busy;
    final transfer = _kind == TransactionKind.transfer;
    final categoryId = _categoryId;
    final accountId = _accountId;
    final toAccountId = _toAccountId;
    final reason = _reason(l10n, snapshot);
    final failure = _failure;
    String? accountName(String? id) =>
        id == null ? null : snapshot.account(id)?.name;

    final fields = FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('template-form-name'),
            controller: _name,
            focusNode: _nameFocus,
            enabled: enabled,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: recordFieldDecoration(l10n.templateFormNameLabel),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          SegmentedButton<TransactionKind>(
            key: const ValueKey('template-form-kind'),
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: colors.primary,
              selectedForegroundColor: colors.onPrimary,
              textStyle: AppTypography.labelMd,
            ),
            segments: [
              for (final kind in const [
                TransactionKind.expense,
                TransactionKind.income,
                TransactionKind.transfer,
              ])
                ButtonSegment(
                  value: kind,
                  label: Text(
                    transactionKindLabel(l10n, kind),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
            selected: {_kind},
            // The kind of a saved template never changes, as for a saved
            // transaction (AD-12).
            onSelectionChanged: enabled && !_editing
                ? (selected) => _setKind(snapshot, selected.first)
                : null,
          ),
          if (_editing) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              l10n.recordEditKindLocked,
              key: const ValueKey('template-form-kind-locked'),
              style: AppTypography.bodySm.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.spaceMd),
          AmountInput(
            key: const ValueKey('template-form-amount'),
            controller: amount,
            language: language,
            tone: amountToneOf(_kind),
            focusNode: _amountFocus,
            label: l10n.templateFormAmountLabel,
            onTap: () {
              if (!_keypadOpen) setState(() => _keypadOpen = true);
            },
            onSubmitted: () => unawaited(_save()),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          if (transfer) ...[
            RecordPickerField(
              key: const ValueKey('template-form-from'),
              label: l10n.recordFromLabel,
              value: accountName(accountId),
              placeholder: l10n.recordPickFrom,
              onTap: enabled
                  ? () => unawaited(
                      _pickAccount(
                        snapshot,
                        household,
                        language,
                        destination: false,
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            RecordSwapButton(
              key: const ValueKey('template-form-swap'),
              onPressed: enabled ? () => _swap(snapshot, household) : null,
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            RecordPickerField(
              key: const ValueKey('template-form-to'),
              label: l10n.recordToLabel,
              value: accountName(toAccountId),
              placeholder: l10n.recordPickTo,
              onTap: enabled
                  ? () => unawaited(
                      _pickAccount(
                        snapshot,
                        household,
                        language,
                        destination: true,
                      ),
                    )
                  : null,
            ),
          ] else ...[
            RecordPickerField(
              key: const ValueKey('template-form-category'),
              label: l10n.recordCategoryLabel,
              value: categoryId == null
                  ? null
                  : categoryLabel(snapshot, categoryId),
              placeholder: l10n.recordPickCategory,
              onTap: enabled
                  ? () => unawaited(_pickCategory(snapshot, household))
                  : null,
            ),
            const SizedBox(height: AppSpacing.spaceMd),
            RecordPickerField(
              key: const ValueKey('template-form-account'),
              label: l10n.recordAccountLabel,
              value: accountName(accountId),
              placeholder: l10n.recordPickAccount,
              onTap: enabled
                  ? () => unawaited(
                      _pickAccount(
                        snapshot,
                        household,
                        language,
                        destination: false,
                      ),
                    )
                  : null,
            ),
          ],
          const SizedBox(height: AppSpacing.spaceMd),
          TextField(
            key: const ValueKey('template-form-note'),
            controller: _note,
            focusNode: _noteFocus,
            enabled: enabled,
            inputFormatters: [LengthLimitingTextInputFormatter(maxNoteLength)],
            minLines: 1,
            maxLines: 3,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            textCapitalization: TextCapitalization.sentences,
            decoration: recordFieldDecoration(l10n.recordNoteLabel),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: RecordTagChip(
              key: const ValueKey('template-form-tags'),
              count: _tags.length,
              onPressed: enabled ? () => unawaited(_editTags(snapshot)) : null,
            ),
          ),
          if (_editing) ...[
            const SizedBox(height: AppSpacing.spaceLg),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                key: const ValueKey('template-form-delete'),
                style: OutlinedButton.styleFrom(foregroundColor: colors.error),
                onPressed: canWrite && enabled
                    ? () => unawaited(_delete())
                    : null,
                icon: const Icon(Symbols.delete_rounded),
                label: Text(l10n.templateDelete),
              ),
            ),
          ],
          if (failure != null) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            Semantics(
              liveRegion: true,
              child: FieldError(
                key: const ValueKey('template-form-failure'),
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
              key: const ValueKey('template-form-save'),
              onPressed: canWrite && enabled && reason == null
                  ? () => unawaited(_save())
                  : null,
              child: Text(l10n.commonSave, textAlign: TextAlign.center),
            ),
          ),
        ),
        if (reason != null && canWrite)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: ExcludeSemantics(
              child: Text(
                reason,
                key: const ValueKey('template-form-save-reason'),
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
                      key: const ValueKey('template-form-hide-keypad'),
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
