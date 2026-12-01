import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_form_layout.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The tone of an amount of a transaction of [kind].
AmountTone amountToneOf(TransactionKind kind) => switch (kind) {
  TransactionKind.income => AmountTone.income,
  TransactionKind.expense => AmountTone.expense,
  TransactionKind.transfer => AmountTone.transfer,
};

/// The name of [kind] ("Chi", "Thu").
String transactionKindLabel(AppLocalizations l10n, TransactionKind kind) =>
    switch (kind) {
      TransactionKind.income => l10n.categoryKindIncome,
      _ => l10n.categoryKindExpense,
    };

/// Whether category [id] is one the category picker offers for [kind].
bool _offersCategory(
  LedgerSnapshot snapshot,
  String id,
  TransactionKind kind, {
  required bool subcategoriesEnabled,
}) {
  final categoryKind = categoryKindOf(kind);
  if (categoryKind == null) return false;
  return pickableCategories(
    snapshot,
    categoryKind,
    subcategoriesEnabled: subcategoriesEnabled,
  ).any(
    (entry) =>
        entry.parent.id == id || entry.children.any((child) => child.id == id),
  );
}

/// S11, the record form of a new income or expense (FR-14, UJ-2).
///
/// On compact and medium windows it is a root route ([FullScreenPage], ✕,
/// no bottom bar) laid out by [AmountFormLayout]: the fields scroll, the
/// "Lưu" bar sticks to the bottom, right above the numeric keypad while it
/// is open. With [panel] (an expanded window, `record-form-panel`) it fills
/// a dialog: a title with ✕, the same fields and the "Lưu" bar, and no
/// numeric keypad.
///
/// The fields, in display and focus order: Chi | Thu, the amount (focused
/// first), "Danh mục", "Tài khoản tiền" (the last account the user used,
/// [lastUsedAccountId]), "Ngày giờ" (now), "Ghi chú", the "Tag" chip, then
/// "Lưu · 392.000 ₫". While something is missing, "Lưu" is off and says why
/// under it. Saving writes through `LedgerWriter` (on the device first,
/// online or not), closes the form and shows a snackbar.
///
/// What the user types is kept on the device as a draft
/// ([RecordDraftRepository]) until the form is saved or discarded, so it
/// survives the app being stopped; a form that opens with a draft is filled
/// from it. Closing a form with data asks "Bỏ Giao dịch này?" first.
class RecordFormScreen extends ConsumerStatefulWidget {
  /// Creates S11 on the tab [kind].
  const new({super.key, required this.kind, this.panel = false});

  /// The tab it opens on (a draft wins over it).
  final TransactionKind kind;

  /// Whether it fills the expanded window's dialog instead of a page.
  final bool panel;

  @override
  ConsumerState<RecordFormScreen> createState() => _RecordFormScreenState();
}

/// The values of the form compared to tell whether it has data.
typedef _Values = ({
  String expression,
  String? categoryId,
  String? accountId,
  DateTime when,
  String note,
  String tags,
});

class _RecordFormScreenState extends ConsumerState<RecordFormScreen> {
  late TransactionKind _kind = widget.kind;
  AmountInputController? _amount;
  final FocusNode _amountFocus = FocusNode(debugLabel: 'RecordForm amount');
  final FocusNode _noteFocus = FocusNode(debugLabel: 'RecordForm note');
  final TextEditingController _note = TextEditingController();
  String? _categoryId;
  String? _accountId;
  DateTime _when = DateTime(2000);
  List<String> _tags = const [];
  bool _keypadOpen = true;
  bool _busy = false;
  bool _canWrite = false;
  Failure? _failure;
  _Values? _initial;
  bool _restored = false;
  bool _closing = false;

  LedgerScope? _scope;
  bool _draftLoaded = false;
  RecordDraft? _draft;
  bool _draftStored = false;
  RecordDraft? _lastSaved;
  Future<void> _draftQueue = Future.value();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _noteFocus.addListener(_noteFocusChanged);
    _amountFocus.addListener(_amountFocusChanged);
    _lifecycle = AppLifecycleListener(onStateChange: _lifecycleChanged);
    // A form open in this run: no draft is opened again by itself.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(recordDraftCheckedProvider.notifier).markChecked();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _amount?.dispose();
    _amountFocus.dispose();
    _noteFocus.dispose();
    _note.dispose();
    super.dispose();
  }

  void _noteFocusChanged() {
    if (_noteFocus.hasFocus && _keypadOpen) {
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

  void _lifecycleChanged(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _persistDraft(force: true);
    }
  }

  Future<void> _readDraft(LedgerScope scope) async {
    final draft = await ref
        .read(recordDraftRepositoryProvider)
        .read(scope.uid, scope.householdId);
    if (!mounted) return;
    setState(() {
      _draft = draft;
      _draftLoaded = true;
    });
  }

  _Values get _values => (
    expression: _amount?.expression ?? '',
    categoryId: _categoryId,
    accountId: _accountId,
    when: _when,
    note: _note.text,
    tags: _tags.join('\n'),
  );

  /// Whether the form has data: something differs from when it opened, or
  /// it opened from a draft.
  bool get _dirty => _initial != null && (_restored || _values != _initial);

  /// Fills the form once the household, the ledger and the draft are read.
  void _initialize(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    LedgerScope scope,
    AppLanguage language,
  ) {
    final draft = _draft;
    var expression = '';
    var note = '';
    var tags = const <String>[];
    String? categoryId;
    String? accountId;
    DateTime when;
    if (draft != null) {
      _kind = draft.kind;
      final draftCategory = draft.categoryId;
      if (draftCategory != null &&
          _offersCategory(
            snapshot,
            draftCategory,
            _kind,
            subcategoriesEnabled: household.subcategoriesEnabled,
          )) {
        categoryId = draftCategory;
      }
      final draftAccount = draft.accountId;
      if (draftAccount != null &&
          pickableAccount(snapshot, draftAccount) != null) {
        accountId = draftAccount;
      }
      final day = draft.occurredOn;
      when = DateTime(
        day.year,
        day.month,
        day.day,
        draft.minuteOfDay ~/ 60,
        draft.minuteOfDay % 60,
      );
      expression = draft.expression;
      note = draft.note;
      tags = [...draft.tags];
      _restored = true;
      _draftStored = true;
    } else {
      accountId = lastUsedAccountId(snapshot, scope.uid);
      when = ref.read(appClockProvider)();
    }
    final account = accountId == null ? null : snapshot.account(accountId);
    final controller = AmountInputController(
      currency: account?.currency ?? household.mainCurrency,
    );
    if (expression.isNotEmpty) {
      controller.replaceText(
        expression.replaceAll(expressionDecimalMark, decimalMarkOf(language)),
        language,
      );
    }
    controller.addListener(_amountChanged);
    _amount = controller;
    _categoryId = categoryId;
    _accountId = accountId;
    _when = when;
    _tags = tags;
    _note.text = note;
    _note.addListener(_noteChanged);
    _initial = _values;
  }

  void _amountChanged() {
    setState(() {});
    _persistDraft();
  }

  void _noteChanged() {
    setState(() {});
    _persistDraft();
  }

  /// Changes the form with [change], then keeps the draft.
  void _update(VoidCallback change) {
    setState(change);
    _persistDraft();
  }

  RecordDraft _currentDraft() => RecordDraft(
    kind: _kind,
    expression: _amount?.expression ?? '',
    categoryId: _categoryId,
    accountId: _accountId,
    occurredOn: CalendarDay(_when.year, _when.month, _when.day),
    minuteOfDay: _when.hour * 60 + _when.minute,
    note: _note.text,
    tags: List.unmodifiable(_tags),
  );

  void _enqueue(Future<void> Function() step) {
    // One after the other, so a late save never overwrites a clear.
    _draftQueue = _draftQueue.then((_) async {
      try {
        await step();
      } on Object {
        // The repository never throws; a draft not kept is no failure.
      }
    });
  }

  /// Keeps the draft when the form has data, drops it when not.
  void _persistDraft({bool force = false}) {
    final scope = _scope;
    if (scope == null || _initial == null || _closing) return;
    final repository = ref.read(recordDraftRepositoryProvider);
    if (_dirty) {
      final draft = _currentDraft();
      if (!force && draft == _lastSaved) return;
      _lastSaved = draft;
      _draftStored = true;
      _enqueue(() => repository.save(scope.uid, scope.householdId, draft));
    } else if (_draftStored) {
      _draftStored = false;
      _lastSaved = null;
      _enqueue(() => repository.clear(scope.uid, scope.householdId));
    }
  }

  void _clearDraft() {
    final scope = _scope;
    if (scope == null) return;
    final repository = ref.read(recordDraftRepositoryProvider);
    _draftStored = false;
    _lastSaved = null;
    _enqueue(() => repository.clear(scope.uid, scope.householdId));
  }

  Future<void> _close() async {
    if (_closing) return;
    if (_dirty) {
      final l10n = AppLocalizations.of(context);
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => ConfirmDialog(
          title: l10n.recordDiscardTitle,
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
      _clearDraft();
    }
    _leave();
  }

  void _leave() {
    _closing = true;
    if (widget.panel) {
      Navigator.of(context).pop();
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  void _setKind(TransactionKind kind) {
    if (kind == _kind) return;
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    _update(() {
      _kind = kind;
      final categoryId = _categoryId;
      if (categoryId != null &&
          snapshot?.category(categoryId)?.kind != categoryKindOf(kind)) {
        _categoryId = null;
      }
    });
  }

  void _setAccount(LedgerSnapshot snapshot, String id) {
    final account = snapshot.account(id);
    if (account == null) return;
    _update(() => _accountId = id);
    _amount?.currency = account.currency;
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
    _update(() => _categoryId = id);
  }

  Future<void> _pickAccount(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    AppLanguage language,
  ) async {
    final id = await showAccountPicker(
      context,
      snapshot: snapshot,
      mainCurrency: household.mainCurrency,
      language: language,
      canCreate: household.can(HouseholdPermission.manageAccountsAndCategories),
      selectedId: _accountId,
    );
    if (!mounted || id == null) return;
    if (id == createAccountChoice) {
      await _createAccount(snapshot);
    } else {
      _setAccount(snapshot, id);
    }
  }

  /// Opens S25; when exactly one new account a transaction may use exists
  /// once it closes, chooses it.
  Future<void> _createAccount(LedgerSnapshot before) async {
    final known = {for (final account in pickableAccounts(before)) account.id};
    await context.push<void>(AppRoutes.newMoneyAccount);
    if (!mounted) return;
    // The store itself: the account written a moment ago is in it already.
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (snapshot == null) return;
    final added = [
      for (final account in pickableAccounts(snapshot))
        if (!known.contains(account.id)) account.id,
    ];
    if (added.length == 1) _setAccount(snapshot, added.single);
  }

  Future<void> _pickDateTime() async {
    final value = await pickRecordDateTime(context, _when);
    if (!mounted || value == null) return;
    _update(() => _when = value);
  }

  void _moveDay(int days) => _update(
    () => _when = DateTime(
      _when.year,
      _when.month,
      _when.day + days,
      _when.hour,
      _when.minute,
      _when.second,
    ),
  );

  Future<void> _editTags(LedgerSnapshot snapshot) async {
    final tags = await showRecordTagSheet(
      context,
      tags: _tags,
      suggestions: knownTags(snapshot),
    );
    if (!mounted || tags == null) return;
    _update(() => _tags = List.unmodifiable(tags));
  }

  /// The amount worked out, or `null` while it is not one.
  Money? get _money => switch (_amount?.evaluation) {
    Ok(:final value) => value.money,
    _ => null,
  };

  /// Why "Lưu" is off, the first that applies: the amount, the category,
  /// the account; `null` when the form can be saved.
  String? _reason(AppLocalizations l10n) {
    final amount = _amount;
    if (amount == null) return null;
    if (amount.evaluation case Err(:final error)) {
      return amountExpressionErrorMessage(l10n, error, amount.currency);
    }
    if (_categoryId == null) return l10n.recordPickCategory;
    if (_accountId == null) return l10n.recordPickAccount;
    return null;
  }

  Future<void> _save() async {
    final money = _money;
    final categoryId = _categoryId;
    final accountId = _accountId;
    if (_busy ||
        _closing ||
        !_canWrite ||
        money == null ||
        categoryId == null ||
        accountId == null) {
      return;
    }
    final useCases = ref.read(transactionUseCasesProvider);
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (useCases == null || snapshot == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final when = _when;
    final result = await useCases.record(
      snapshot: snapshot,
      draft: TransactionDraft(
        kind: _kind,
        amount: money,
        categoryId: categoryId,
        accountId: accountId,
        occurredOn: CalendarDay(when.year, when.month, when.day),
        occurredAt: when.toUtc(),
        note: _note.text,
        tags: _tags,
      ),
    );
    if (!mounted) return;
    switch (result) {
      case Ok():
        _saved(money);
      case Err(:final error):
        setState(() {
          _busy = false;
          _failure = error;
        });
    }
  }

  /// Closes the form after a save and says so: the amount when online, that
  /// it waits to sync when offline.
  void _saved(Money money) {
    final l10n = AppLocalizations.of(context);
    final language = ref.read(appLanguageProvider);
    final spoken = amountSpokenLabel(
      l10n,
      language,
      money,
      amountToneOf(_kind),
    );
    final online = ref.read(isOnlineProvider).value != false;
    final text = online
        ? l10n.recordSaved(
            transactionKindLabel(l10n, _kind),
            formatMoney(money, language),
          )
        : l10n.recordSavedOffline;
    final label = online
        ? l10n.recordSavedSpoken(spoken)
        : l10n.recordSavedOfflineSpoken(spoken);
    final messenger = ScaffoldMessenger.of(context);
    _clearDraft();
    _leave();
    // A SnackBar is a live region: screen readers read [label] by itself.
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('record-saved-snackbar'),
          // Hides after the default 4 seconds (EXPERIENCE `snackbar`).
          content: Text(text, semanticsLabel: label),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(currentHouseholdProvider).value;
    final ledger = ref.watch(ledgerStateProvider).value;
    final scope = ref.watch(ledgerScopeProvider);
    final language = ref.watch(appLanguageProvider);
    if (scope != null && _scope == null) {
      _scope = scope;
      unawaited(_readDraft(scope));
    }
    final Widget body;
    if (household == null ||
        ledger == null ||
        !ledger.loaded ||
        !_draftLoaded ||
        _scope == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      if (_initial == null) {
        _initialize(ledger.snapshot, household, _scope!, language);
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
    final title = l10n.recordFormTitle;
    return PopScope(
      canPop: !_dirty || _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              unawaited(_close()),
        },
        child: widget.panel
            ? _PanelFrame(
                title: title,
                onClose: () => unawaited(_close()),
                child: body,
              )
            : FullScreenPage(
                title: title,
                onClose: () => unawaited(_close()),
                child: body,
              ),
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
    final tone = amountToneOf(_kind);
    final categoryId = _categoryId;
    final accountId = _accountId;
    final failure = _failure;
    final money = _money;
    final reason = _reason(l10n);
    final enabled = !_busy;

    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_restored) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.recordDraftRestored,
              key: const ValueKey('record-form-restored'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SegmentedButton<TransactionKind>(
            key: const ValueKey('record-form-kind'),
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
              ])
                ButtonSegment(
                  value: kind,
                  label: Text(transactionKindLabel(l10n, kind)),
                ),
            ],
            selected: {_kind},
            onSelectionChanged: enabled
                ? (selected) => _setKind(selected.first)
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        AmountInput(
          key: const ValueKey('record-form-amount'),
          controller: amount,
          language: language,
          tone: tone,
          focusNode: _amountFocus,
          autofocus: true,
          onTap: () {
            if (!_keypadOpen) setState(() => _keypadOpen = true);
          },
          onSubmitted: () => unawaited(_save()),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        RecordPickerField(
          key: const ValueKey('record-form-category'),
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
          key: const ValueKey('record-form-account'),
          label: l10n.recordAccountLabel,
          value: accountId == null ? null : snapshot.account(accountId)?.name,
          placeholder: l10n.recordPickAccount,
          onTap: enabled
              ? () => unawaited(_pickAccount(snapshot, household, language))
              : null,
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        RecordDateTimeField(
          text: recordDateTimeText(
            l10n,
            language,
            value: _when,
            today: ref.read(appClockProvider)(),
            time: MaterialLocalizations.of(context).formatTimeOfDay(
              TimeOfDay.fromDateTime(_when),
              alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(
                context,
              ),
            ),
          ),
          onPrevious: enabled ? () => _moveDay(-1) : null,
          onNext: enabled ? () => _moveDay(1) : null,
          onPick: enabled ? () => unawaited(_pickDateTime()) : null,
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        TextField(
          key: const ValueKey('record-form-note'),
          controller: _note,
          focusNode: _noteFocus,
          enabled: enabled,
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
            key: const ValueKey('record-form-tags'),
            count: _tags.length,
            onPressed: enabled ? () => unawaited(_editTags(snapshot)) : null,
          ),
        ),
        if (failure != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          Semantics(
            liveRegion: true,
            child: FieldError(
              key: const ValueKey('record-form-failure'),
              message: failureMessage(l10n, failure),
            ),
          ),
        ],
      ],
    );

    final bigText = amountTextScaleOf(context) >= amountLargeTextScale;
    final saveLabel = money == null || bigText
        ? l10n.commonSave
        : l10n.recordSaveAmount(formatMoney(money, language));
    final saveSpoken = money == null
        ? l10n.commonSave
        : l10n.recordSaveSpoken(amountSpokenLabel(l10n, language, money, tone));
    final saveButton = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            hint: reason,
            child: FilledButton(
              key: const ValueKey('record-form-save'),
              onPressed: canWrite && enabled && reason == null
                  ? () => unawaited(_save())
                  : null,
              child: Text(
                saveLabel,
                semanticsLabel: saveSpoken,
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
                key: const ValueKey('record-form-save-reason'),
                textAlign: TextAlign.center,
                style: AppTypography.bodySm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );

    if (widget.panel) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
              child: fields,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          saveButton,
        ],
      );
    }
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
                      key: const ValueKey('record-form-hide-keypad'),
                      onPressed: () => setState(() => _keypadOpen = false),
                      icon: const Icon(Icons.keyboard_hide),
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

/// The inside of the `record-form-panel` dialog: the [title]
/// (`headline-sm`, a heading) with ✕, over [child].
class _PanelFrame extends StatelessWidget {
  const new({required this.title, required this.onClose, required this.child});

  final String title;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: AppTypography.headlineSm.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            IconButton(
              key: const ValueKey('record-form-panel-close'),
              onPressed: onClose,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              icon: const Icon(Icons.close),
              color: colors.onSurfaceVariant,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Expanded(child: child),
      ],
    );
  }
}
