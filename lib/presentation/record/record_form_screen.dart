import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/ads/interstitial_rules.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/attachments/attachment_edit.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart' as ids;
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_link.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/household/private_fund_targets.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/money/cross_currency.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/templates/template_layout.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transaction_zone.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/ads/interstitial_providers.dart';
import 'package:our_money/presentation/amount/amount_error_message.dart';
import 'package:our_money/presentation/amount/amount_form_layout.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/attachments/record_photos.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/household/members_providers.dart';
import 'package:our_money/presentation/record/note_suggestion_field.dart';
import 'package:our_money/presentation/record/record_event_picker.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_market_price_chip.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/record/record_template_row.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/shell/keyboard_hub.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The tone of an amount of a transaction of [kind].
AmountTone amountToneOf(TransactionKind kind) => switch (kind) {
  TransactionKind.income => AmountTone.income,
  TransactionKind.expense => AmountTone.expense,
  TransactionKind.transfer => AmountTone.transfer,
};

/// The name of [kind] ("Chi", "Thu", "Chuyển khoản").
String transactionKindLabel(AppLocalizations l10n, TransactionKind kind) =>
    switch (kind) {
      TransactionKind.income => l10n.categoryKindIncome,
      TransactionKind.expense => l10n.categoryKindExpense,
      TransactionKind.transfer => l10n.recordKindTransfer,
    };

/// S11, the record form of a new income, expense or internal transfer
/// (FR-14, UJ-2, UJ-3).
///
/// On compact and medium windows it is a root route ([FullScreenPage], ✕,
/// no bottom bar) laid out by [AmountFormLayout]: the fields scroll, the
/// "Lưu" bar sticks to the bottom, right above the numeric keypad while it
/// is open. With [panel] (an expanded window, `record-form-panel`) it fills
/// a dialog: a title with ✕, the same fields and the "Lưu" bar, and no
/// numeric keypad.
///
/// The fields, in display and focus order: Chi | Thu | Chuyển khoản, the
/// amount (focused first), "Danh mục", "Tài khoản tiền" (the last account
/// the user used, [lastUsedAccountId]), "Ghi chú", the "Tag" chip, "Ngày
/// giờ" (now), then "Lưu · 392.000 ₫". A transfer has no category: after
/// the amount come "Nguồn" (the last account used), ⇄, "Đích" (empty; the
/// source shows off in its picker), "Ghi chú", the "Tag" chip, "Ngày giờ",
/// the collapsed "Phí" (an expense of the source, in the default fee
/// category, [defaultFeeCategoryId]) and, across currencies, the rate and
/// the amount received.
///
/// Once the amount is typed ("Xong" above the keypad, or Enter or Tab in the
/// amount field) in a new income or expense with no category, the category
/// picker opens by itself, once (Story 4.17); never with a screen reader on
/// (`MediaQuery.accessibleNavigation`), after another field was used, for a
/// transfer, an amount of 0, a template or an edit. Choosing a category
/// moves the focus to the next empty required field, or "Lưu"; closing the
/// picker moves it to "Danh mục". While something is missing, "Lưu" is
/// off and says why under it. Saving writes through `LedgerWriter` (on the
/// device first, online or not; a transfer and its fee in one batch),
/// closes the form and shows a snackbar.
///
/// What the user types is kept on the device as a draft
/// ([RecordDraftRepository]) until the form is saved or discarded, so it
/// survives the app being stopped; a form that opens with a draft is filled
/// from it. Closing a form with data asks "Bỏ Giao dịch này?" first.
///
/// With [transactionId] it edits that saved transaction ("Sửa Giao dịch",
/// Story 3.11): the fields start with its values (a hidden category or
/// account it is on stays), the kind is shown but locked, nothing is read
/// from or kept as a draft (the draft of a new transaction stays as it is),
/// and "Lưu" writes an update ([UpdateTransaction], [UpdateTransfer]); a
/// day and time left as they were keep the stored `occurredOn` and
/// `occurredAt`. Closing with changes asks "Bỏ thay đổi?". The account
/// pickers of an edit list only the accounts the writer takes for it
/// ([zoneEditOf]): those that keep where the transaction is stored (Story
/// 6.2), and, for a transaction the signed-in user created, those that move
/// it between the shared book and their private funds (Story 6.5); ⇄ is
/// off, saying why, when swapping would be neither.
///
/// With [copyOfId] (Story 11.1) it records a new transaction filled from that
/// saved one, titled "Sao chép Giao dịch": kind,
/// amount, category, accounts, note, tags, the live fee and what the other
/// currency receives, each only while a new transaction may use it; never the
/// rate, photos, history, recurring link or installment. A side in a private
/// fund stays blank. The day and time are the original's with
/// [copyKeepDate], otherwise now. No draft on the device is opened. A source
/// that is gone opens the usual new form.
///
/// With [templateId] of a live template (Story 3.14) it records a new
/// transaction from that template, titled "Mẫu: (name)": the fields start
/// with what [templatePrefill] keeps of it (kind, amount, category,
/// account or source and destination, note, tags) and the day and time of
/// now. Those are the values it opened with, so ✕ without a change closes
/// at once. A draft kept on the device is not opened (this form's draft
/// replaces it). Without an amount the amount field takes the focus with
/// the keypad open; with one, nothing takes the focus and the keypad stays
/// closed, so "Lưu" may be the next tap. A template that is gone opens
/// the usual new form of [kind].
class RecordFormScreen extends ConsumerStatefulWidget {
  /// Creates S11 on the tab [kind], editing [transactionId], or from
  /// template [templateId].
  const new({
    super.key,
    required this.kind,
    this.panel = false,
    this.transactionId,
    this.templateId,
    this.transferPrefill,
    this.date,
    this.accountId,
    this.copyOfId,
    this.copyKeepDate = false,
    this.eventId,
    this.eventPrefill,
    this.outsideEntry = false,
  });

  /// Whether a surface outside the app opened the form (widget, notification,
  /// tile, shortcut, reminder; AD-28): a save from it never gets an
  /// interstitial (Story 17.4).
  final bool outsideEntry;

  /// The event (Đám tiệc, Story 15.3) a new income or expense starts linked
  /// to, while it is not deleted; or `null`. Ignored when editing, copying or
  /// from a template.
  final String? eventId;

  /// What S49 "Ghi vào sổ" fills in for a new transaction of [eventId]: the
  /// note, category and amount of a planned cost; or `null`.
  final EventCostPrefill? eventPrefill;

  /// The saved transaction a new one is copied from (Story 11.1), or
  /// `null`; ignored when editing.
  final String? copyOfId;

  /// Whether the copy keeps the day and time of the original, otherwise it
  /// takes now.
  final bool copyKeepDate;

  /// The tab it opens on (a draft wins over it); ignored when editing.
  final TransactionKind kind;

  /// Whether it fills the expanded window's dialog instead of a page.
  final bool panel;

  /// The saved transaction it edits, or `null` for a new one.
  final String? transactionId;

  /// The template a new transaction starts from, or `null`; ignored when
  /// editing.
  final String? templateId;

  /// The sides and amount a new transfer starts with (Story 7.2, paying a
  /// credit card), or `null`; ignored when editing or from a template.
  final TransferPrefill? transferPrefill;

  /// The day a new transaction starts on (Story 4.12, a day heading), with
  /// the hour and minute of now; or `null` for today.
  final CalendarDay? date;

  /// The account a new transaction starts with (Story 4.12, money account
  /// details), while a new transaction may use it; or `null`.
  final String? accountId;

  @override
  ConsumerState<RecordFormScreen> createState() => _RecordFormScreenState();
}

/// What a new transaction of an event starts with when S11 opens from a
/// planned cost of S49 (Story 15.3): the name as the note, the category and an
/// amount in minor units of the account's currency. Each stays editable; one
/// that cannot be used is left out.
@immutable
final class EventCostPrefill {
  /// Creates the prefill.
  const new({
    this.note = '',
    this.categoryId,
    this.amountMinor,
    this.accountId,
  });

  /// The note, the name of the planned cost.
  final String note;

  /// The category of the planned cost, or `null`.
  final String? categoryId;

  /// The planned amount in minor units, or `null`. It is in the currency of
  /// [accountId] when that is given and usable, otherwise in the main
  /// currency.
  final int? amountMinor;

  /// The account the form starts with (the gold account of the gold
  /// difference of S49, Story 16.5), or `null` for the one used last. Left
  /// out when a new transaction may not use it.
  final String? accountId;
}

/// What a new transfer starts with when S11 opens to pay a credit card
/// (Story 7.2): the paying account, the card and an amount in minor units
/// that stays editable. A side or amount that cannot be used is left out.
@immutable
final class TransferPrefill {
  /// Creates the prefill.
  const new({this.fromAccountId, this.toAccountId, this.amountMinor});

  /// The source account, or `null`.
  final String? fromAccountId;

  /// The destination account, or `null`.
  final String? toAccountId;

  /// The amount in the minor unit of the source's currency, or `null`.
  final int? amountMinor;
}

/// The values of the form compared to tell whether it has data.
typedef _Values = ({
  String expression,
  String? categoryId,
  String? accountId,
  DateTime when,
  String note,
  String tags,
  String? toAccountId,
  String? toMemberFund,
  String feeText,
  String? feeCategoryId,
  String? eventId,
});

/// The two editable fields of a transfer across currencies.
enum _FxField { rate, toAmount }

class _RecordFormScreenState extends ConsumerState<RecordFormScreen> {
  late TransactionKind _kind = widget.kind;
  AmountInputController? _amount;
  final FocusNode _amountFocus = FocusNode(debugLabel: 'RecordForm amount');
  final FocusNode _noteFocus = FocusNode(debugLabel: 'RecordForm note');
  final FocusNode _feeFocus = FocusNode(debugLabel: 'RecordForm fee');
  final FocusNode _categoryFocus = FocusNode(debugLabel: 'RecordForm category');
  final FocusNode _accountFocus = FocusNode(debugLabel: 'RecordForm account');
  final FocusNode _saveFocus = FocusNode(debugLabel: 'RecordForm save');
  final TextEditingController _note = TextEditingController();
  final TextEditingController _fee = TextEditingController();
  String? _categoryId;

  /// The account of an income or expense, and the source of a transfer.
  String? _accountId;

  /// The destination of a transfer.
  String? _toAccountId;

  /// The destination of a transfer when it is the private funds of another
  /// member (Story 6.3): their membership. Never set with [_toAccountId].
  String? _toMemberFund;
  String? _feeCategoryId;
  bool _feeExpanded = false;

  /// The rate of an income or expense on a secondary-currency account (Story
  /// 7.9), or the rate between the two sides of a transfer across
  /// currencies, as typed.
  final TextEditingController _fxRate = TextEditingController();

  /// What the destination of a transfer across currencies receives, as typed.
  final TextEditingController _toAmountText = TextEditingController();
  bool _rateExpanded = false;

  /// Whether the rate of an income or expense is the person's (typed, or
  /// the one of the saved transaction) and not the current one.
  bool _rateEdited = false;

  /// The field of a transfer across currencies the person changed last: the
  /// other one follows it.
  _FxField _fxLast = _FxField.rate;

  /// The field recalculated after the person changed the other one, or
  /// `null`.
  _FxField? _recalculated;

  /// The currencies (`FROM>TO`) the fields of a transfer across currencies
  /// are for; a new pair starts again from the current rates.
  String? _fxPair;

  /// The number of months of "Trả góp" as typed (Story 7.3).
  final TextEditingController _installments = TextEditingController();
  bool _installmentExpanded = false;
  DateTime _when = DateTime(2000);
  List<String> _tags = const [];

  /// The event (Đám tiệc) the income or expense is linked to, or `null`.
  String? _eventId;

  /// The receipt photos added in this form (Story 11.4), compressed.
  List<NewPhoto> _photos = const [];

  /// The IDs of the stored photos of the transaction being edited that were
  /// removed in this form.
  Set<String> _removedPhotos = const {};
  bool _keypadOpen = true;

  /// Whether the category picker already opened by itself once (Story 4.17):
  /// it never opens by itself again for this form.
  bool _categoryAutoOpened = false;

  /// Whether the person used a field other than the amount, so the category
  /// picker does not open by itself.
  bool _touchedOtherField = false;

  /// Whether the amount field takes the focus when the form shows: not
  /// when a template filled the amount in.
  bool _focusAmount = true;

  /// The name of the template the form was filled from, or `null`.
  String? _templateName;
  bool _busy = false;

  /// The kind of the transaction the form was filled from as a copy (Story
  /// 11.1), or `null`; a transaction of another kind (the tab was changed)
  /// is no copy.
  TransactionKind? _copiedKind;
  bool get _copying => _copiedKind == _kind;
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
    // A video that waits behind an earlier save's snackbar is dropped.
    ref.read(interstitialAfterSaveProvider).cancel();
    _noteFocus.addListener(_textFieldFocusChanged);
    _feeFocus.addListener(_textFieldFocusChanged);
    _installments.addListener(_rebuild);
    _amountFocus.addListener(_amountFocusChanged);
    _lifecycle = AppLifecycleListener(onStateChange: _lifecycleChanged);
    // Editing leaves the draft of a new transaction alone.
    if (_editing) return;
    // A form open in this run: no draft is opened again by itself.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(recordDraftCheckedProvider.notifier).markChecked();
    });
  }

  /// The credit card the new expense is on when the "Trả góp" field shows
  /// (Story 7.3): a new expense on a shared card with a statement day;
  /// `null` for anything else.
  Account? _installmentCard(LedgerSnapshot snapshot) {
    final accountId = _accountId;
    if (_editing || _kind != TransactionKind.expense || accountId == null) {
      return null;
    }
    final account = snapshot.account(accountId);
    if (account == null ||
        account.type != AccountType.creditCard ||
        account.visibility is! SharedVisibility ||
        !isValidCreditCardDay(account.statementDay)) {
      return null;
    }
    return account;
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  /// The months typed in "Trả góp", or `null` when nothing is typed.
  int? get _installmentCount {
    final text = _installments.text.trim();
    return text.isEmpty ? null : int.tryParse(text) ?? 0;
  }

  /// Whether the form edits a saved transaction.
  bool get _editing => widget.transactionId != null;

  /// The transaction being edited as stored now, or `null` when it is not
  /// in [snapshot] (or the form records a new one).
  Transaction? _stored(LedgerSnapshot snapshot) {
    final id = widget.transactionId;
    return id == null ? null : snapshot.transaction(id);
  }

  /// Whether the writer takes the transaction being edited on [accountId]
  /// (the source of a transfer) and [toAccountId] ([zoneEditOf]): it keeps
  /// where it is stored, or the signed-in user moves it between the shared
  /// book and their private funds (Story 6.5); always `true` for a new
  /// transaction or one no longer in [snapshot].
  bool _takesEdit(
    LedgerSnapshot snapshot, {
    required String? accountId,
    String? toAccountId,
  }) {
    final stored = _stored(snapshot);
    return stored == null ||
        zoneEditOf(
              snapshot,
              stored,
              uid: _scope?.uid,
              accountId: accountId,
              toAccountId: toAccountId,
            ) !=
            ZoneEdit.refused;
  }

  /// Whether a picker of the transfer being edited offers [accountId] as
  /// its source (or [toAccountId] as its destination): the writer takes
  /// it with the other side as it is now ([_takesEdit]), or, for a
  /// transfer stored between two shared accounts, with some other account
  /// on that side. Such a transfer moves into the private zone only with
  /// an own private fund on each side, so the first one picked makes a
  /// pair the writer refuses until the second one is ([_reason] keeps
  /// "Lưu" off meanwhile).
  bool _offersForTransfer(
    LedgerSnapshot snapshot, {
    String? accountId,
    String? toAccountId,
  }) {
    final source = accountId;
    final destination = toAccountId;
    bool shared(AccountRef side) =>
        side is Owned && !isOwnPrivate(snapshot, side.accountId);
    final betweenShared = switch (_stored(snapshot)) {
      Transfer(:final from, :final to) => shared(from) && shared(to),
      _ => false,
    };
    if (source != null) {
      return _takesEdit(
            snapshot,
            accountId: source,
            toAccountId: _toAccountId,
          ) ||
          betweenShared &&
              pickableAccounts(snapshot).any(
                (other) =>
                    other.id != source &&
                    _takesEdit(
                      snapshot,
                      accountId: source,
                      toAccountId: other.id,
                    ),
              );
    }
    return _takesEdit(
          snapshot,
          accountId: _accountId,
          toAccountId: destination,
        ) ||
        betweenShared &&
            pickableAccounts(snapshot).any(
              (other) =>
                  other.id != destination &&
                  _takesEdit(
                    snapshot,
                    accountId: other.id,
                    toAccountId: destination,
                  ),
            );
  }

  /// "Điều chỉnh số dư" when [categoryId] is the category of the balance
  /// adjustment being edited: an editor's adjustment of their own private
  /// fund has no category document (Story 6.2). Otherwise `null`.
  String? _adjustmentLabel(
    AppLocalizations l10n,
    LedgerSnapshot snapshot,
    String categoryId,
  ) => switch (_stored(snapshot)) {
    Income(origin: TransactionOrigin.adjustment, categoryId: final id) ||
    Expense(
      origin: TransactionOrigin.adjustment,
      categoryId: final id,
    ) when id == categoryId => l10n.balanceAdjustmentCategoryName,
    _ => null,
  };

  @override
  void dispose() {
    _lifecycle.dispose();
    _amount?.dispose();
    _amountFocus.dispose();
    _noteFocus.dispose();
    _feeFocus.dispose();
    _categoryFocus.dispose();
    _accountFocus.dispose();
    _saveFocus.dispose();
    _note.dispose();
    _fee.dispose();
    _fxRate.dispose();
    _toAmountText.dispose();
    _installments.dispose();
    super.dispose();
  }

  /// A text field with the platform keyboard ("Ghi chú", "Số tiền phí")
  /// takes the focus: the numeric keypad closes.
  void _textFieldFocusChanged() {
    if (_noteFocus.hasFocus || _feeFocus.hasFocus) {
      _touchedOtherField = true;
      if (_keypadOpen) setState(() => _keypadOpen = false);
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
    toAccountId: _toAccountId,
    toMemberFund: _toMemberFund,
    feeText: _fee.text,
    feeCategoryId: _feeCategoryId,
    eventId: _eventId,
  );

  /// The other members whose private funds a new transfer may go to
  /// ([privateFundTargets], Story 6.3): empty while the members load.
  List<PrivateFundTarget> _memberFunds() => privateFundTargets(
    ref.read(householdMembersProvider).value ?? const [],
    ownMembershipId: _scope?.membershipId,
  );

  /// Whether the form has data: something differs from when it opened, or
  /// it opened from a draft.
  bool get _dirty =>
      _initial != null &&
      (_restored ||
          _values != _initial ||
          _photos.isNotEmpty ||
          _removedPhotos.isNotEmpty);

  /// Fills the form once the household, the ledger and the draft are read.
  void _initialize(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    LedgerScope scope,
    AppLanguage language,
  ) {
    if (_editing) {
      _initializeEdit(snapshot, household, language);
      return;
    }
    final source = _copySource(snapshot);
    if (source != null) {
      _initializeFromCopy(snapshot, household, language, source);
      return;
    }
    final template = _liveTemplate(snapshot);
    if (template != null) {
      _initializeFromTemplate(snapshot, household, template);
      return;
    }
    final transferPrefill = widget.transferPrefill;
    if (transferPrefill != null) {
      _initializeFromTransferPrefill(snapshot, household, transferPrefill);
      return;
    }
    final linkedEvent = widget.eventId;
    if (linkedEvent != null && _liveEvent(snapshot, linkedEvent) != null) {
      _initializeFromEvent(snapshot, household, scope, linkedEvent);
      return;
    }
    final prefillAccount = widget.accountId;
    if (widget.date != null ||
        (prefillAccount != null &&
            pickableAccount(snapshot, prefillAccount) != null)) {
      _initializeFromDayAccount(snapshot, household, scope);
      return;
    }
    final draft = _draft;
    var expression = '';
    var note = '';
    var tags = const <String>[];
    var feeText = '';
    String? categoryId;
    String? accountId;
    String? toAccountId;
    String? toMemberFund;
    String? feeCategoryId;
    String? eventId;
    DateTime when;
    if (draft != null) {
      _kind = draft.kind;
      final draftCategory = draft.categoryId;
      if (draftCategory != null &&
          offersCategory(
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
      final draftTo = draft.toAccountId;
      final draftMemberFund = memberFundOf(draftTo);
      if (draftMemberFund != null) {
        // Only while that member still takes transfers; kept while the
        // members load (the rules check it again when it syncs).
        final membersLoaded = ref.read(householdMembersProvider).hasValue;
        if (!membersLoaded ||
            _memberFunds().any(
              (target) => target.membershipId == draftMemberFund,
            )) {
          toMemberFund = draftMemberFund;
        }
      } else if (draftTo != null &&
          draftTo != accountId &&
          pickableAccount(snapshot, draftTo) != null) {
        toAccountId = draftTo;
      }
      final draftFeeCategory = draft.feeCategoryId;
      if (draftFeeCategory != null &&
          offersCategoryOf(
            snapshot,
            draftFeeCategory,
            CategoryKind.expense,
            subcategoriesEnabled: household.subcategoriesEnabled,
          )) {
        feeCategoryId = draftFeeCategory;
      }
      if (_kind != TransactionKind.transfer &&
          _liveEvent(snapshot, draft.eventId) != null) {
        eventId = draft.eventId;
      }
      expression = draft.expression;
      note = draft.note;
      tags = [...draft.tags];
      feeText = draft.feeText;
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
    _toAccountId = toAccountId;
    _toMemberFund = toMemberFund;
    _feeCategoryId =
        feeCategoryId ??
        defaultFeeCategoryId(
          snapshot,
          subcategoriesEnabled: household.subcategoriesEnabled,
        );
    _feeExpanded = feeText.isNotEmpty;
    _when = when;
    _tags = tags;
    _eventId = eventId;
    _note.text = note;
    _note.addListener(_textChanged);
    _fee.text = feeText;
    _fee.addListener(_textChanged);
    _syncFx();
    _initial = _values;
  }

  /// The live event [id] of [snapshot], or `null` when [id] is `null`, the
  /// event is gone or deleted.
  Event? _liveEvent(LedgerSnapshot snapshot, String? id) {
    if (id == null) return null;
    final event = snapshot.event(id);
    return event == null || event.deletedAt != null ? null : event;
  }

  /// The saved transaction [RecordFormScreen.copyOfId] of [snapshot] that may
  /// be copied, or `null`: none, gone, deleted, a transfer fee or a balance
  /// adjustment, or the form edits.
  Transaction? _copySource(LedgerSnapshot snapshot) {
    final id = widget.copyOfId;
    if (id == null || _editing) return null;
    final tx = snapshot.transaction(id);
    if (tx == null ||
        tx.deletedAt != null ||
        tx.origin == TransactionOrigin.fee ||
        tx.origin == TransactionOrigin.adjustment) {
      return null;
    }
    return tx;
  }

  /// Fills the form from [source], once (Story 11.1): its kind, amount,
  /// category, accounts, note, tags, live fee and the amount the other
  /// currency receives. A category, account or fee category is kept only
  /// while a new transaction may use it, and a side in a private fund stays
  /// blank. The rate is not copied (the current one applies). The day and
  /// time are the original's with [RecordFormScreen.copyKeepDate], otherwise
  /// now. Nothing is saved until "Lưu"; these are the values it opens with.
  void _initializeFromCopy(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    AppLanguage language,
    Transaction source,
  ) {
    _kind = source.kind;
    _copiedKind = source.kind;
    String? ownedPickable(AccountRef side) => switch (side) {
      Owned(:final accountId)
          when pickableAccount(snapshot, accountId) != null =>
        accountId,
      _ => null,
    };
    String? categoryId;
    String? accountId;
    String? toAccountId;
    String? feeCategoryId;
    var feeText = '';
    switch (source) {
      case Income(:final account, categoryId: final category) ||
          Expense(:final account, categoryId: final category):
        if (offersCategory(
          snapshot,
          category,
          source.kind,
          subcategoriesEnabled: household.subcategoriesEnabled,
        )) {
          categoryId = category;
        }
        accountId = ownedPickable(account);
      case Transfer(:final from, :final to):
        accountId = ownedPickable(from);
        toAccountId = ownedPickable(to);
        if (toAccountId == accountId) toAccountId = null;
        final fee = storedTransferFee(snapshot, source.id);
        if (fee != null && fee.deletedAt == null) {
          feeText = formatMoneyNumber(fee.amount, language);
          if (offersCategoryOf(
            snapshot,
            fee.categoryId,
            CategoryKind.expense,
            subcategoriesEnabled: household.subcategoriesEnabled,
          )) {
            feeCategoryId = fee.categoryId;
          }
        }
    }
    _amount = AmountInputController(
      currency: source.amount.currency,
      initial: source.amount,
    )..addListener(_amountChanged);
    _focusAmount = false;
    _keypadOpen = false;
    _categoryId = categoryId;
    _accountId = accountId;
    _toAccountId = toAccountId;
    _feeCategoryId =
        feeCategoryId ??
        defaultFeeCategoryId(
          snapshot,
          subcategoriesEnabled: household.subcategoriesEnabled,
        );
    _feeExpanded = feeText.isNotEmpty;
    if (widget.copyKeepDate) {
      final day = source.occurredOn;
      final local = source.occurredAt.toLocal();
      _when = DateTime(day.year, day.month, day.day, local.hour, local.minute);
    } else {
      _when = ref.read(appClockProvider)();
    }
    _tags = List.unmodifiable(source.tags);
    // A copy keeps the event while it is not deleted (Story 15.3).
    _eventId = _liveEvent(snapshot, eventIdOf(source)) == null
        ? null
        : eventIdOf(source);
    _note.text = source.note;
    _note.addListener(_textChanged);
    _fee.text = feeText;
    _fee.addListener(_textChanged);
    if (source case Transfer(:final amount, :final toAmount?)) {
      final from = accountId == null ? null : snapshot.account(accountId);
      final to = toAccountId == null ? null : snapshot.account(toAccountId);
      if (from != null &&
          to != null &&
          from.currency == amount.currency &&
          to.currency == toAmount.currency) {
        _toAmountText.text = formatMoneyNumber(toAmount, language);
        _fxLast = _FxField.toAmount;
        _fxPair = '${amount.currency}>${toAmount.currency}';
      }
    }
    _syncFx();
    _initial = _values;
  }

  /// The live template [RecordFormScreen.templateId] of [snapshot], or
  /// `null` (no template, or one that is gone, or the form edits).
  TransactionTemplate? _liveTemplate(LedgerSnapshot snapshot) {
    final id = widget.templateId;
    if (id == null || _editing) return null;
    final template = snapshot.template(id);
    return template == null || template.deletedAt != null ? null : template;
  }

  /// Fills the form from [template], once ([templatePrefill]): its kind,
  /// amount, category, account (the sides of a transfer), note and tags,
  /// each only while a new transaction may use it; the day and time of
  /// now. These are the values it opens with. Without an amount, the
  /// amount field takes the focus with the keypad open; with one, nothing
  /// takes the focus and the keypad stays closed.
  void _initializeFromTemplate(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    TransactionTemplate template,
  ) {
    final prefill = templatePrefill(
      snapshot,
      template,
      subcategoriesEnabled: household.subcategoriesEnabled,
    );
    _templateName = template.name;
    _kind = prefill.kind;
    final accountId = prefill.accountId;
    final account = accountId == null ? null : snapshot.account(accountId);
    _amount = AmountInputController(
      currency: account?.currency ?? household.mainCurrency,
      initial: prefill.amount,
    )..addListener(_amountChanged);
    _focusAmount = prefill.amount == null;
    _keypadOpen = _focusAmount;
    _categoryId = prefill.categoryId;
    _accountId = accountId;
    _toAccountId = prefill.toAccountId;
    _feeCategoryId = defaultFeeCategoryId(
      snapshot,
      subcategoriesEnabled: household.subcategoriesEnabled,
    );
    _when = ref.read(appClockProvider)();
    _tags = prefill.tags;
    _note.text = prefill.note;
    _note.addListener(_textChanged);
    _fee.addListener(_textChanged);
    _syncFx();
    _initial = _values;
  }

  /// Fills the form as a new transaction on [RecordFormScreen.date] (with
  /// the hour and minute of now) and for [RecordFormScreen.accountId], once
  /// (Story 4.12): the account only while a new transaction may use it,
  /// otherwise the one used last, as without a prefill. A draft on the
  /// device is not opened (this form's draft replaces it). These are the
  /// values it opens with, so ✕ without a change closes at once.
  void _initializeFromDayAccount(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    LedgerScope scope,
  ) {
    final accountId = widget.accountId;
    final account = accountId == null
        ? null
        : pickableAccount(snapshot, accountId);
    final id = account?.id ?? lastUsedAccountId(snapshot, scope.uid);
    final used = id == null ? null : snapshot.account(id);
    _amount = AmountInputController(
      currency: used?.currency ?? household.mainCurrency,
    )..addListener(_amountChanged);
    _accountId = id;
    _feeCategoryId = defaultFeeCategoryId(
      snapshot,
      subcategoriesEnabled: household.subcategoriesEnabled,
    );
    final now = ref.read(appClockProvider)();
    final day = widget.date;
    _when = day == null
        ? now
        : DateTime(day.year, day.month, day.day, now.hour, now.minute);
    _note.addListener(_textChanged);
    _fee.addListener(_textChanged);
    _syncFx();
    _initial = _values;
  }

  /// Fills the form as a new income or expense of event [eventId] (Story
  /// 15.3, S49), once: the tab of [RecordFormScreen.kind] (an expense for a
  /// transfer), the event chosen, the account used last, and what
  /// [RecordFormScreen.eventPrefill] holds (note, category, amount), each only
  /// while a new transaction may use it. A draft on the device is not opened
  /// (this form's draft replaces it). With an amount, nothing takes the focus
  /// and the keypad stays closed.
  void _initializeFromEvent(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    LedgerScope scope,
    String eventId,
  ) {
    final prefill = widget.eventPrefill;
    _kind = widget.kind == TransactionKind.transfer
        ? TransactionKind.expense
        : widget.kind;
    final prefillAccountId = prefill?.accountId;
    final prefillAccount = prefillAccountId == null
        ? null
        : pickableAccount(snapshot, prefillAccountId);
    final id = prefillAccount?.id ?? lastUsedAccountId(snapshot, scope.uid);
    final used = id == null ? null : snapshot.account(id);
    final currency = used?.currency ?? household.mainCurrency;
    final minor = prefill?.amountMinor;
    _amount = AmountInputController(
      currency: currency,
      initial:
          minor != null &&
              minor > 0 &&
              (prefillAccountId != null
                  ? prefillAccount != null
                  : currency == household.mainCurrency)
          ? Money(minor, currency)
          : null,
    )..addListener(_amountChanged);
    _focusAmount = _amount!.expression.isEmpty;
    _keypadOpen = _focusAmount;
    final category = prefill?.categoryId;
    if (category != null &&
        offersCategory(
          snapshot,
          category,
          _kind,
          subcategoriesEnabled: household.subcategoriesEnabled,
        )) {
      _categoryId = category;
    }
    _accountId = id;
    _eventId = eventId;
    _feeCategoryId = defaultFeeCategoryId(
      snapshot,
      subcategoriesEnabled: household.subcategoriesEnabled,
    );
    _when = ref.read(appClockProvider)();
    _note.text = prefill?.note ?? '';
    _note.addListener(_textChanged);
    _fee.addListener(_textChanged);
    _syncFx();
    _initial = _values;
  }

  /// Fills the form as a new transfer from [prefill] (Story 7.2), once: the
  /// source and destination while a new transaction may use them, the amount
  /// while the source has one and it is above 0; the day and time of now.
  /// The amount stays editable. With an amount, nothing takes the focus and
  /// the keypad stays closed.
  void _initializeFromTransferPrefill(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    TransferPrefill prefill,
  ) {
    _kind = TransactionKind.transfer;
    final fromId = prefill.fromAccountId;
    final from = fromId == null ? null : pickableAccount(snapshot, fromId);
    final toId = prefill.toAccountId;
    final to = toId == null || toId == from?.id
        ? null
        : pickableAccount(snapshot, toId);
    final currency = from?.currency ?? household.mainCurrency;
    final minor = prefill.amountMinor;
    _amount = AmountInputController(
      currency: currency,
      initial: from != null && minor != null && minor > 0
          ? Money(minor, currency)
          : null,
    )..addListener(_amountChanged);
    _focusAmount = _amount!.expression.isEmpty;
    _keypadOpen = _focusAmount;
    _accountId = from?.id;
    _toAccountId = to?.id;
    _feeCategoryId = defaultFeeCategoryId(
      snapshot,
      subcategoriesEnabled: household.subcategoriesEnabled,
    );
    _when = ref.read(appClockProvider)();
    _note.addListener(_textChanged);
    _fee.addListener(_textChanged);
    _syncFx();
    _initial = _values;
  }

  /// Fills the form from the transaction it edits, once: its kind, amount,
  /// category, account (the sides of a transfer), live fee, day and time,
  /// note and tags, kept even when they could no longer be picked. A
  /// transaction not in the ledger leaves the form empty; "Lưu" then says
  /// it was deleted.
  void _initializeEdit(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    AppLanguage language,
  ) {
    final tx = _stored(snapshot);
    String? categoryId;
    String? accountId;
    String? toAccountId;
    String? toMemberFund;
    String? feeCategoryId;
    var feeText = '';
    var when = ref.read(appClockProvider)();
    if (tx != null) {
      _kind = tx.kind;
      String? ownedId(AccountRef side) => switch (side) {
        Owned(:final accountId) => accountId,
        PrivateFundOf() => null,
      };
      switch (tx) {
        case Income(:final account, categoryId: final category) ||
            Expense(:final account, categoryId: final category):
          // A deleted category nobody took over is not kept: the edit picks
          // one in use (Story 3.18).
          categoryId = snapshot.category(category)?.deletedAt == null
              ? category
              : null;
          accountId = ownedId(account);
        case Transfer(:final from, :final to):
          accountId = ownedId(from);
          toAccountId = ownedId(to);
          // Another member's private funds stay the destination (Story
          // 6.3).
          if (to case PrivateFundOf(:final membershipId)
              when membershipId != _scope?.membershipId) {
            toMemberFund = membershipId;
          }
          final fee = storedTransferFee(snapshot, tx.id);
          if (fee != null && fee.deletedAt == null) {
            feeText = formatMoneyNumber(fee.amount, language);
            feeCategoryId = snapshot.category(fee.categoryId)?.deletedAt == null
                ? fee.categoryId
                : null;
          }
      }
      final day = tx.occurredOn;
      final local = tx.occurredAt.toLocal();
      when = DateTime(day.year, day.month, day.day, local.hour, local.minute);
    }
    _amount = AmountInputController(
      currency: tx?.amount.currency ?? household.mainCurrency,
      initial: tx?.amount,
    )..addListener(_amountChanged);
    _categoryId = categoryId;
    _accountId = accountId;
    _toAccountId = toAccountId;
    _toMemberFund = toMemberFund;
    _feeCategoryId =
        feeCategoryId ??
        defaultFeeCategoryId(
          snapshot,
          subcategoriesEnabled: household.subcategoriesEnabled,
        );
    _feeExpanded = feeText.isNotEmpty;
    _when = when;
    _tags = List.unmodifiable(tx?.tags ?? const <String>[]);
    // An edit keeps the event, even one deleted since (Story 15.3).
    _eventId = tx == null ? null : eventIdOf(tx);
    _note.text = tx?.note ?? '';
    _note.addListener(_textChanged);
    _fee.text = feeText;
    _fee.addListener(_textChanged);
    switch (tx) {
      case Income(:final fxToMain) || Expense(:final fxToMain):
        if (fxToMain != null) {
          _fxRate.text = fxToMain;
          _rateEdited = true;
        }
      case Transfer(:final amount, :final toAmount?):
        _toAmountText.text = formatMoneyNumber(toAmount, language);
        _fxLast = _FxField.toAmount;
        _fxPair = '${amount.currency}>${toAmount.currency}';
      case _:
        break;
    }
    _syncFx();
    _initial = _values;
  }

  /// The household's current rates by currency code.
  /// With the conversion price of every gold type the member can use (Story
  /// 16.2).
  Map<String, String> get _rates => {
    ...(ref.read(currencyRatesProvider).value ?? const {}),
    for (final type in ref.read(goldTypesByCodeProvider).values)
      type.code: goldRateOf(type),
  };

  /// The two accounts of a transfer across currencies, or `null` when it is
  /// not one: another kind, a side missing or another member's private funds,
  /// or both sides in the same currency.
  (Account, Account)? _crossSides(LedgerSnapshot snapshot) {
    final fromId = _accountId;
    final toId = _toAccountId;
    if (_kind != TransactionKind.transfer ||
        _toMemberFund != null ||
        fromId == null ||
        toId == null) {
      return null;
    }
    final from = snapshot.account(fromId);
    final to = snapshot.account(toId);
    if (from == null || to == null || from.currency == to.currency) {
      return null;
    }
    return (from, to);
  }

  /// The rate typed for an income or expense, or the rate between the sides
  /// of a transfer across currencies, or `null` when it is not a rate.
  String? get _rateValue => normalizeRateInput(_fxRate.text);

  /// What the destination receives as typed, or `null` when it is not an
  /// amount above 0.
  Money? _toMoney(String currency, AppLanguage language) =>
      switch (parseMoneyInput(_toAmountText.text, currency, language)) {
        Ok(:final value) when value.minor > 0 => value,
        _ => null,
      };

  void _setText(TextEditingController controller, String text) {
    if (controller.text != text) controller.text = text;
  }

  /// Keeps the rate fields in step with the accounts and the amount (Story
  /// 7.9): an income or expense on a secondary-currency account shows the
  /// current rate until the person types one; a transfer across currencies
  /// fills the rate from the current rates once for a pair of currencies,
  /// then recalculates the destination amount from the rate, or the rate
  /// from the destination amount, whichever the person changed last.
  void _syncFx() {
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    final household = ref.read(currentHouseholdProvider).value;
    final amount = _amount;
    if (snapshot == null || household == null || amount == null) return;
    final main = household.mainCurrency;
    final language = ref.read(appLanguageProvider);
    final accountId = _accountId;
    final from = accountId == null ? null : snapshot.account(accountId);
    if (_kind != TransactionKind.transfer) {
      if (from == null || from.currency == main) {
        _rateEdited = false;
        _setText(_fxRate, '');
      } else if (!_rateEdited) {
        _setText(_fxRate, _rates[from.currency] ?? '');
      }
      return;
    }
    final sides = _crossSides(snapshot);
    if (sides == null) {
      _fxPair = null;
      _fxLast = _FxField.rate;
      _recalculated = null;
      _setText(_fxRate, '');
      _setText(_toAmountText, '');
      return;
    }
    final (source, destination) = sides;
    final view = goldPriceViewOf(
      source: source.currency,
      destination: destination.currency,
      main: main,
    );
    final buying = view == GoldPriceView.buy;
    final pair = '${source.currency}>${destination.currency}';
    if (_fxPair != pair) {
      _fxPair = pair;
      _fxLast = _FxField.rate;
      _recalculated = null;
      _setText(
        _fxRate,
        pairRateFromCurrent(
              from: buying ? destination.currency : source.currency,
              to: buying ? source.currency : destination.currency,
              main: main,
              rates: _rates,
            ) ??
            '',
      );
    }
    final money = _money;
    if (_fxLast == _FxField.rate) {
      final rate = _rateValue;
      final Money? converted;
      if (money == null || rate == null) {
        converted = null;
      } else if (buying) {
        // The rate is the price of a unit of gold: the quantity is the
        // amount divided by it.
        converted = goldQuantityFor(money, rate, destination.currency);
      } else {
        converted = switch (convertMoney(
          money,
          rate: rate,
          toCurrency: destination.currency,
        )) {
          Ok(:final value) => value,
          _ => null,
        };
      }
      _setText(
        _toAmountText,
        converted != null && converted.minor > 0
            ? formatMoneyNumber(converted, language)
            : '',
      );
    } else {
      final received = _toMoney(destination.currency, language);
      _setText(
        _fxRate,
        money == null || received == null
            ? ''
            : (buying
                      ? derivedPairRate(received, money)
                      : derivedPairRate(money, received)) ??
                  '',
      );
    }
  }

  /// The name of [currency] in a label: the label of its gold type, or the
  /// code.
  String _currencyName(String currency) =>
      ref.read(goldTypesByCodeProvider)[currency]?.label ?? currency;

  /// "Giá cho 1 chỉ (₫)" for a gold trade against the main currency, else
  /// `null`.
  String? _goldPriceLabel(
    AppLocalizations l10n,
    AppLanguage language,
    (Account, Account) sides,
    String main,
  ) {
    final view = goldPriceViewOf(
      source: sides.$1.currency,
      destination: sides.$2.currency,
      main: main,
    );
    final gold = view == GoldPriceView.buy
        ? sides.$2.currency
        : sides.$1.currency;
    final unit = goldUnitOfCode(gold);
    if (view == GoldPriceView.none || unit == null) return null;
    return l10n.recordGoldPriceLabel(
      goldUnitSymbol(unit, language),
      currencySymbolOf(main),
    );
  }

  /// "Số lượng nhận (chỉ)" for buying gold with the main currency, else
  /// `null`.
  String? _goldQuantityLabel(
    AppLocalizations l10n,
    (Account, Account) sides,
    String main,
  ) {
    final buying =
        goldPriceViewOf(
          source: sides.$1.currency,
          destination: sides.$2.currency,
          main: main,
        ) ==
        GoldPriceView.buy;
    final unit = goldUnitOfCode(sides.$2.currency);
    if (!buying || unit == null) return null;
    return l10n.recordGoldQuantityToLabel(
      goldUnitSymbol(unit, ref.read(appLanguageProvider)),
    );
  }

  void _rateTyped() {
    if (_kind == TransactionKind.transfer) {
      _fxLast = _FxField.rate;
      _recalculated = _FxField.toAmount;
    } else {
      _rateEdited = true;
    }
    _syncFx();
    _rebuild();
    _persistDraft();
  }

  void _toAmountTyped() {
    _fxLast = _FxField.toAmount;
    _recalculated = _FxField.rate;
    _syncFx();
    _rebuild();
    _persistDraft();
  }

  void _amountChanged() {
    _syncFx();
    setState(() {});
    _persistDraft();
  }

  void _textChanged() {
    setState(() {});
    _persistDraft();
  }

  /// Changes the form with [change], then keeps the draft.
  void _update(VoidCallback change) {
    _touchedOtherField = true;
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
    // A member's private funds are kept as the picker's choice.
    toAccountId: switch (_toMemberFund) {
      final membershipId? => memberFundChoice(membershipId),
      null => _toAccountId,
    },
    feeText: _fee.text,
    feeCategoryId: _feeCategoryId,
    eventId: _eventId,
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
    if (scope == null ||
        _initial == null ||
        _closing ||
        _editing ||
        widget.copyOfId != null) {
      return;
    }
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
    // A copy leaves the draft of a new transaction alone.
    if (scope == null || _editing || widget.copyOfId != null) return;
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
          title: _editing
              ? l10n.recordEditDiscardTitle
              : l10n.recordDiscardTitle,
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

  /// The templates offered over the fields (Story 24.15): for a new
  /// transaction that is not opened for something already (a copy, an event, a
  /// transfer with its accounts).
  List<TransactionTemplate> _offeredTemplates(LedgerSnapshot snapshot) =>
      _editing ||
          widget.copyOfId != null ||
          widget.transferPrefill != null ||
          widget.eventId != null
      ? const []
      : liveTemplates(snapshot);

  /// Fills the form from [template] ([templatePrefill]). What the template
  /// leaves out keeps what the form has; the day and time stay.
  void _applyTemplate(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    TransactionTemplate template,
  ) {
    final untouched = !_dirty;
    final prefill = templatePrefill(
      snapshot,
      template,
      subcategoriesEnabled: household.subcategoriesEnabled,
    );
    _setKind(prefill.kind);
    _update(() {
      _templateName = template.name;
      _restored = false;
      _categoryId = prefill.categoryId ?? _categoryId;
      _accountId = prefill.accountId ?? _accountId;
      final to = prefill.toAccountId;
      if (to != null) {
        _toAccountId = to;
        _toMemberFund = null;
      }
      if (_toAccountId == _accountId) _toAccountId = null;
      if (prefill.tags.isNotEmpty) _tags = prefill.tags;
      _rateEdited = false;
    });
    final accountId = _accountId;
    final account = accountId == null ? null : snapshot.account(accountId);
    if (account != null) _amount?.currency = account.currency;
    if (prefill.amount case final amount?
        when amount.currency == _amount?.currency) {
      _amount?.setMoney(amount);
      _amountFocus.unfocus();
      setState(() => _keypadOpen = false);
    } else {
      _amountFocus.requestFocus();
      setState(() => _keypadOpen = true);
    }
    if (prefill.note.isNotEmpty) _note.text = prefill.note;
    _syncFx();
    // Only a template: ✕ closes at once, as when the form opens from one.
    // Nor is it a draft: the one written above goes.
    if (untouched) {
      _initial = _values;
      _persistDraft();
    }
  }

  void _setKind(TransactionKind kind) {
    if (kind == _kind) return;
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    // Not a field used: the category picker may still open by itself.
    final touched = _touchedOtherField;
    // A transfer never belongs to an event (Story 15.3): the link goes, and
    // a line says so.
    final dropsEvent = kind == TransactionKind.transfer && _eventId != null;
    _update(() {
      _kind = kind;
      if (dropsEvent) _eventId = null;
      final categoryId = _categoryId;
      if (categoryId != null &&
          snapshot?.category(categoryId)?.kind != categoryKindOf(kind)) {
        _categoryId = null;
      }
    });
    _touchedOtherField = touched;
    _syncFx();
    if (dropsEvent) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const ValueKey('record-event-dropped'),
            content: Text(AppLocalizations.of(context).recordEventDropped),
          ),
        );
    }
  }

  Future<void> _pickEvent(LedgerSnapshot snapshot, AppLanguage language) async {
    _touchedOtherField = true;
    final choice = await showRecordEventSheet(
      context,
      snapshot: snapshot,
      today: ref.read(appTodayProvider),
      language: language,
      selectedId: _eventId,
    );
    if (!mounted || choice == null) return;
    _update(() => _eventId = choice.id);
  }

  /// Chooses account [id] (the source of a transfer); a destination that
  /// is the same account is dropped.
  void _setAccount(LedgerSnapshot snapshot, String id) {
    final account = snapshot.account(id);
    if (account == null) return;
    _update(() {
      _accountId = id;
      if (_toAccountId == id) _toAccountId = null;
      _rateEdited = false;
    });
    _amount?.currency = account.currency;
    _syncFx();
  }

  /// Chooses account [id] as the destination of a transfer.
  void _setToAccount(LedgerSnapshot snapshot, String id) {
    if (snapshot.account(id) == null || id == _accountId) return;
    _update(() {
      _toAccountId = id;
      _toMemberFund = null;
    });
    _syncFx();
  }

  /// Chooses the private funds of the member of membership [membershipId]
  /// as the destination of a new transfer (Story 6.3).
  void _setToMemberFund(String membershipId) {
    _update(() {
      _toMemberFund = membershipId;
      _toAccountId = null;
    });
    _syncFx();
  }

  /// Swaps the source and the destination of a transfer, even when one is
  /// empty; the amount and the fee follow the currency of the new source.
  void _swap(LedgerSnapshot snapshot, CurrentHousehold household) {
    _update(() {
      final from = _accountId;
      _accountId = _toAccountId;
      _toAccountId = from;
    });
    final source = _accountId;
    _amount?.currency =
        (source == null ? null : snapshot.account(source)?.currency) ??
        household.mainCurrency;
    _syncFx();
  }

  /// Opens the category picker and chooses what it returns; `true` when a
  /// category was chosen. [automatic] is for the picker that opens by itself
  /// once the amount is typed ([_amountDone]).
  Future<bool> _pickCategory(
    LedgerSnapshot snapshot,
    CurrentHousehold household, {
    bool automatic = false,
  }) async {
    final kind = categoryKindOf(_kind);
    if (kind == null) return false;
    if (!automatic) _touchedOtherField = true;
    final id = await pickCategoryEditable(
      context,
      ref,
      snapshot: snapshot,
      kind: kind,
      subcategoriesEnabled: household.subcategoriesEnabled,
      canManage: household.can(HouseholdPermission.manageAccountsAndCategories),
      selectedId: _categoryId,
      onAutoSelect: (id) => _update(() => _categoryId = id),
    );
    if (!mounted || id == null) return false;
    _update(() => _categoryId = id);
    return true;
  }

  /// Whether the category picker opens by itself now that the amount is
  /// typed (Story 4.17): a new income or expense with no category, an amount
  /// that is not 0, no other field used, no screen reader, and not yet once.
  bool _opensCategoryByItself() {
    if (_editing ||
        _templateName != null ||
        _categoryId != null ||
        _kind == TransactionKind.transfer ||
        _categoryAutoOpened ||
        _touchedOtherField ||
        _busy ||
        !_canWrite ||
        MediaQuery.accessibleNavigationOf(context)) {
      return false;
    }
    final money = _money;
    return money != null && money.minor != 0;
  }

  /// The amount is typed ("Xong", Enter or Tab): opens the category picker
  /// by itself when [_opensCategoryByItself]; returns whether it did.
  bool _amountDone() {
    if (!_opensCategoryByItself()) return false;
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    final household = ref.read(currentHouseholdProvider).value;
    if (snapshot == null || household == null) return false;
    _categoryAutoOpened = true;
    unawaited(_pickCategoryByItself(snapshot, household));
    return true;
  }

  /// Opens the category picker, then moves the focus: after a choice to the
  /// next required field still empty, or "Lưu"; after closing it without one
  /// back to "Danh mục".
  Future<void> _pickCategoryByItself(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
  ) async {
    final chosen = await _pickCategory(snapshot, household, automatic: true);
    if (!mounted) return;
    // After the next frame: "Lưu" is on only once the form took the choice.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!chosen) {
        _categoryFocus.requestFocus();
      } else if (_accountId == null) {
        _accountFocus.requestFocus();
      } else {
        _saveFocus.requestFocus();
      }
    });
  }

  Future<void> _pickFeeCategory(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
  ) async {
    final id = await pickCategoryEditable(
      context,
      ref,
      snapshot: snapshot,
      kind: CategoryKind.expense,
      subcategoriesEnabled: household.subcategoriesEnabled,
      canManage: household.can(HouseholdPermission.manageAccountsAndCategories),
      selectedId: _feeCategoryId,
      onAutoSelect: (id) => _update(() => _feeCategoryId = id),
    );
    if (!mounted || id == null) return;
    _update(() => _feeCategoryId = id);
  }

  /// Opens the account picker for the account of an income or expense, or
  /// the source of a transfer. When editing, it lists only the accounts
  /// the writer takes for the edit ([_takesEdit], [_offersForTransfer]).
  Future<void> _pickAccount(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    AppLanguage language,
  ) async {
    final l10n = AppLocalizations.of(context);
    final transfer = _kind == TransactionKind.transfer;
    _touchedOtherField = true;
    final id = await showAccountPicker(
      context,
      language: language,
      canCreate: household.can(HouseholdPermission.manageAccountsAndCategories),
      selectedId: _accountId,
      title: transfer ? l10n.recordPickFrom : null,
      offers: !_editing
          ? null
          : transfer
          ? (account) => _offersForTransfer(snapshot, accountId: account.id)
          : (account) => _takesEdit(snapshot, accountId: account.id),
    );
    if (!mounted || id == null) return;
    if (id == createAccountChoice) {
      await _createAccount(snapshot, _setAccount);
    } else {
      _setAccount(snapshot, id);
    }
  }

  /// Opens the account picker for the destination of a transfer: the
  /// source shows there, off, with "Đang là Nguồn". A new transfer also
  /// offers the private funds of the other members who take transfers
  /// (Story 6.3). When editing, it lists only the accounts the writer takes
  /// for the edit ([_offersForTransfer]).
  Future<void> _pickToAccount(
    LedgerSnapshot snapshot,
    CurrentHousehold household,
    AppLanguage language,
  ) async {
    final l10n = AppLocalizations.of(context);
    final accountId = _accountId;
    final id = await showAccountPicker(
      context,
      language: language,
      canCreate: household.can(HouseholdPermission.manageAccountsAndCategories),
      selectedId: _toAccountId,
      title: l10n.recordPickTo,
      disabledId: accountId,
      disabledReason: l10n.recordToIsFrom,
      offers: _editing
          ? (account) => _offersForTransfer(snapshot, toAccountId: account.id)
          : null,
      memberFunds: _editing ? const [] : _memberFunds(),
      selectedMemberFund: _toMemberFund,
    );
    if (!mounted || id == null) return;
    final memberFund = memberFundOf(id);
    if (id == createAccountChoice) {
      await _createAccount(snapshot, _setToAccount);
    } else if (memberFund != null) {
      _setToMemberFund(memberFund);
    } else {
      _setToAccount(snapshot, id);
    }
  }

  /// Opens S25; when exactly one new account a transaction may use exists
  /// once it closes, chooses it with [choose].
  Future<void> _createAccount(
    LedgerSnapshot before,
    void Function(LedgerSnapshot snapshot, String id) choose,
  ) async {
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
    if (added.length == 1) choose(snapshot, added.single);
  }

  Future<void> _pickDateTime() async {
    _touchedOtherField = true;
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

  /// The live stored photos of the transaction being edited that are not
  /// removed in this form: none for a new transaction and for a copy (a copy
  /// never carries photos, Story 11.1).
  List<Attachment> _storedPhotos(LedgerSnapshot snapshot) {
    final stored = _editing ? _stored(snapshot) : null;
    if (stored == null) return const [];
    return [
      for (final photo in snapshot.attachmentsOf(stored.id))
        if (!_removedPhotos.contains(photo.id) &&
            !_photos.any((added) => added.id == photo.id))
          photo,
    ];
  }

  /// "Ảnh": asks where the photo comes from, then compresses what the user
  /// takes or picks and adds it to the row (Story 11.4).
  Future<void> _addPhotos() async {
    _touchedOtherField = true;
    final source = await showPhotoSourceSheet(context);
    if (!mounted || source == null) return;
    final picker = ref.read(photoPickerProvider);
    final raw = switch (source) {
      PhotoSource.camera => [?await picker.takePhoto()],
      PhotoSource.gallery => await picker.pickPhotos(),
    };
    if (!mounted || raw.isEmpty) return;
    final compressor = ref.read(photoCompressorProvider);
    final added = <NewPhoto>[];
    var unreadable = false;
    for (final bytes in raw) {
      final compressed = await compressor.compress(bytes);
      if (compressed == null) {
        unreadable = true;
      } else {
        added.add(NewPhoto(id: ids.newId(), bytes: compressed));
      }
    }
    if (!mounted) return;
    setState(() => _photos = List.unmodifiable([..._photos, ...added]));
    if (unreadable) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).photoReadFailed)),
        );
    }
  }

  Future<void> _editTags(LedgerSnapshot snapshot) async {
    _touchedOtherField = true;
    final tags = await showRecordTagSheet(
      context,
      tags: _tags,
      suggestions: knownTags(snapshot),
    );
    if (!mounted || tags == null) return;
    _update(() => _tags = List.unmodifiable(tags));
  }

  /// The name the event chip shows: the event's name ("… (đã xoá)" when it is
  /// deleted), or `null` with no event (or one the ledger does not have).
  String? _eventChipName(LedgerSnapshot snapshot) {
    final id = _eventId;
    final event = id == null ? null : snapshot.event(id);
    if (event == null) return null;
    return event.deletedAt == null
        ? event.name
        : AppLocalizations.of(context).recordEventDeletedName(event.name);
  }

  /// The amount worked out, or `null` while it is not one.
  Money? get _money => switch (_amount?.evaluation) {
    Ok(:final value) => value.money,
    _ => null,
  };

  /// The fee of a transfer as typed in "Số tiền phí", read in the currency
  /// of the source: `Ok(null)` when there is none (empty or 0), otherwise
  /// the fee (negative when typed so) or why it is not an amount.
  Result<Money?, AmountInputError> _feeOf(AppLanguage language) {
    final amount = _amount;
    if (amount == null) return const Ok(null);
    return switch (parseMoneyInput(_fee.text, amount.currency, language)) {
      Err(error: AmountInputError.empty) => const Ok(null),
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(value.minor == 0 ? null : value),
    };
  }

  /// Why "Lưu" is off, the first that applies; `null` when the form can be
  /// saved. When editing, first a transaction deleted meanwhile (deleting
  /// wins over editing). Income and expense: the amount, the category, the
  /// account. A transfer: the amount, an amount not above 0, the source,
  /// the destination, a destination in another currency than the source
  /// (transfers across currencies come in Epic 7), when editing a pair of
  /// accounts the writer refuses (half way through a move into the
  /// private zone), the fee, a negative fee,
  /// a fee without a category, and when editing a fee typed for a transfer
  /// whose fee an earlier edit removed ([UpdateTransfer] cannot add it
  /// back).
  String? _reason(
    AppLocalizations l10n,
    AppLanguage language,
    LedgerSnapshot snapshot,
  ) {
    final amount = _amount;
    if (amount == null) return null;
    final stored = _stored(snapshot);
    if (_editing && (stored == null || stored.deletedAt != null)) {
      return l10n.transactionDeleted;
    }
    final Money money;
    switch (amount.evaluation) {
      case Err(:final error):
        return amountExpressionErrorMessage(l10n, error, amount.currency);
      case Ok(:final value):
        money = value.money;
    }
    if (_kind != TransactionKind.transfer) {
      if (_categoryId == null) return l10n.recordPickCategory;
      if (_accountId == null) return l10n.recordPickAccount;
      final entryAccount = snapshot.account(_accountId!);
      final main = ref.read(currentHouseholdProvider).value?.mainCurrency;
      if (entryAccount != null &&
          main != null &&
          entryAccount.currency != main &&
          _rateValue == null) {
        return l10n.recordRateInvalid;
      }
      final count = _installmentCount;
      if (count != null && _installmentCard(snapshot) != null) {
        if (!isValidInstallmentCount(count)) {
          return l10n.recordInstallmentInvalid;
        }
        if (money.minor <= 0) return l10n.recordTransferAmountPositive;
      }
      return null;
    }
    if (money.minor <= 0) return l10n.recordTransferAmountPositive;
    if (_accountId == null) return l10n.recordPickFrom;
    final toAccountId = _toAccountId;
    final toMemberFund = _toMemberFund;
    if (toMemberFund != null) {
      final targets = [
        for (final target in _memberFunds())
          if (target.membershipId == toMemberFund) target,
      ];
      // A new transfer, once the members are loaded: only while that
      // member still takes transfers (they left or stopped meanwhile).
      if (!_editing &&
          targets.isEmpty &&
          ref.read(householdMembersProvider).hasValue) {
        return l10n.recordPickTo;
      }
      // The currency the member's default receiving fund published, when
      // known (Story 6.3).
      final currency = targets.firstOrNull?.currency;
      if (currency != null && currency != amount.currency) {
        return l10n.recordTransferSameCurrency;
      }
    } else if (toAccountId == null) {
      return l10n.recordPickTo;
    } else if (snapshot.account(toAccountId)?.currency != amount.currency) {
      final sides = _crossSides(snapshot);
      if (sides == null) return l10n.recordTransferSameCurrency;
      final main = ref.read(currentHouseholdProvider).value?.mainCurrency;
      final received = _toMoney(sides.$2.currency, language);
      if (received == null && _fxLast == _FxField.toAmount) {
        return l10n.recordToAmountInvalid;
      }
      if (main == null || _rateValue == null) return l10n.recordRateInvalid;
      if (received == null) return l10n.recordToAmountInvalid;
      if (transferRatesOf(
            amount: money,
            toAmount: received,
            main: main,
            rates: _rates,
          ) ==
          null) {
        return l10n.recordRateInvalid;
      }
      if (!_takesEdit(
        snapshot,
        accountId: _accountId,
        toAccountId: toAccountId,
      )) {
        return l10n.recordTransferZonePair;
      }
    } else if (!_takesEdit(
      snapshot,
      accountId: _accountId,
      toAccountId: toAccountId,
    )) {
      // Half way through moving a transfer into the private zone
      // ([_offersForTransfer]).
      return l10n.recordTransferZonePair;
    }
    switch (_feeOf(language)) {
      case Err(:final error):
        return amountErrorMessage(l10n, error) ?? l10n.amountErrorInvalid;
      case Ok(value: final fee?):
        if (fee.minor < 0) return l10n.recordFeeNegative;
        if (_feeCategoryId == null) return l10n.recordPickFeeCategory;
      case Ok():
        break;
    }
    return null;
  }

  Future<void> _save() async {
    final money = _money;
    final accountId = _accountId;
    final language = ref.read(appLanguageProvider);
    final snapshot = ref.read(ledgerStoreProvider)?.current.snapshot;
    if (_busy ||
        _closing ||
        !_canWrite ||
        money == null ||
        accountId == null ||
        (snapshot != null &&
            _reason(AppLocalizations.of(context), language, snapshot) !=
                null)) {
      return;
    }
    final household = ref.read(currentHouseholdProvider).value;
    final useCases = ref.read(transactionUseCasesProvider);
    if (useCases == null || snapshot == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final when = _when;
    var occurredOn = CalendarDay(when.year, when.month, when.day);
    var occurredAt = when.toUtc();
    final stored = _stored(snapshot);
    // Never a new transaction from the edit form ("Lưu" is off then).
    if (_editing && stored == null) {
      setState(() {
        _busy = false;
        _failure = const NotFoundFailure();
      });
      return;
    }
    // A day and time left as they were keep what is stored: the day is
    // never worked out again from the moment (AD-9).
    if (stored != null && when == _initial?.when) {
      occurredOn = stored.occurredOn;
      occurredAt = stored.occurredAt;
    }
    // The bytes of the new photos wait on the device for their upload; the
    // documents go with the transaction in the same batch (Story 11.4).
    final photoStore = ref.read(pendingPhotoStoreProvider);
    final kept = <String>[];
    for (final photo in _photos) {
      if (await photoStore.save(photo.id, photo.bytes)) {
        kept.add(photo.id);
        continue;
      }
      for (final id in kept) {
        await photoStore.delete(id);
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failure = const InvalidDataFailure();
      });
      return;
    }
    final attachments = AttachmentEdit(
      newIds: kept,
      removed: stored == null
          ? const []
          : [
              for (final photo in snapshot.attachmentsOf(stored.id))
                if (_removedPhotos.contains(photo.id)) photo,
            ],
    );
    final Result<Transaction, Failure> result;
    if (_kind == TransactionKind.transfer) {
      final fee = switch (_feeOf(language)) {
        Ok(:final value) => value,
        Err() => null,
      };
      final feeCategoryId = _feeCategoryId;
      final sides = _crossSides(snapshot);
      final draft = TransferDraft(
        mainCurrency: household?.mainCurrency,
        rates: _rates,
        toAmount: sides == null ? null : _toMoney(sides.$2.currency, language),
        amount: money,
        fromAccountId: accountId,
        to: switch (_toMemberFund) {
          final membershipId? => AccountRef.privateFundOf(membershipId),
          null => AccountRef.owned(_toAccountId!),
        },
        occurredOn: occurredOn,
        occurredAt: occurredAt,
        note: _note.text,
        tags: _tags,
        fee: fee == null || feeCategoryId == null
            ? null
            : TransferFeeDraft(amount: fee, categoryId: feeCategoryId),
        origin: _copying ? TransactionOrigin.copy : TransactionOrigin.normal,
        attachments: attachments,
      );
      result = switch (stored) {
        null => await useCases.recordTransfer(snapshot: snapshot, draft: draft),
        final Transfer before => await useCases.updateTransfer(
          snapshot: snapshot,
          before: before,
          draft: draft,
        ),
        _ => const Err(InvalidDataFailure()),
      };
    } else {
      final draft = TransactionDraft(
        kind: _kind,
        amount: money,
        categoryId: _categoryId!,
        accountId: accountId,
        occurredOn: occurredOn,
        occurredAt: occurredAt,
        note: _note.text,
        tags: _tags,
        installmentCount: _installmentCard(snapshot) == null
            ? null
            : _installmentCount,
        mainCurrency: household?.mainCurrency,
        rates: _rates,
        fxToMain: _rateValue,
        origin: _copying ? TransactionOrigin.copy : TransactionOrigin.normal,
        attachments: attachments,
        eventId: _eventId,
      );
      result = stored == null
          ? await useCases.record(snapshot: snapshot, draft: draft)
          : await useCases.update(
              snapshot: snapshot,
              before: stored,
              draft: draft,
            );
    }
    if (result is Err) {
      for (final id in kept) {
        await photoStore.delete(id);
      }
    }
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        _saved(money, value.id);
      case Err(:final error):
        setState(() {
          _busy = false;
          _failure = error;
        });
    }
  }

  /// Closes the form after a save and says so: the amount when online, that
  /// it waits to sync when offline.
  void _saved(Money money, String transactionId) {
    // The row that takes the focus once the panel closes (Story 11.5).
    if (widget.panel) {
      ref.read(keyboardHubProvider).savedTransactionId = transactionId;
    }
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
    // The video, if any, comes after the snackbar, never before the save is
    // written (Story 17.4).
    ref
        .read(interstitialAfterSaveProvider)
        .afterSave(
          SaveEvent(
            isNew: !_editing,
            source: widget.outsideEntry
                ? SaveSource.outsideEntry
                : SaveSource.inAppForm,
            online: online,
          ),
          isCopy: widget.copyOfId != null,
        );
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
    // The members a new transfer may go to (Story 6.3), kept loaded.
    ref.watch(householdMembersProvider);
    // The current rates may load after the form opens (Story 7.9).
    ref.listen(currencyRatesProvider, (_, _) {
      _syncFx();
      _rebuild();
    });
    // A gold price that loads late fills an empty price field only; one the
    // person typed (or an earlier fill) stays.
    ref.listen(goldTypesByCodeProvider, (_, _) {
      if (_fxRate.text.trim().isNotEmpty) return;
      _fxPair = null;
      _syncFx();
      _rebuild();
    });
    if (scope != null && _scope == null) {
      _scope = scope;
      if (_editing || widget.copyOfId != null) {
        _draftLoaded = true;
      } else {
        unawaited(_readDraft(scope));
      }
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
    // Before the form fills, the template it will be filled from names it.
    final templateName =
        _templateName ??
        (_initial == null && ledger != null
            ? _liveTemplate(ledger.snapshot)?.name
            : null);
    final title = _editing
        ? l10n.recordEditTitle
        : _copiedKind != null ||
              (_initial == null &&
                  ledger != null &&
                  _copySource(ledger.snapshot) != null)
        ? l10n.recordCopyTitle
        : templateName != null
        ? l10n.recordFromTemplateTitle(templateName)
        : l10n.recordFormTitle;
    return PopScope(
      canPop: !_dirty || _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              unawaited(_close()),
          // Ctrl/Cmd+Enter saves from every field (Story 11.5).
          const SingleActivator(LogicalKeyboardKey.enter, control: true): () =>
              unawaited(_save()),
          const SingleActivator(LogicalKeyboardKey.enter, meta: true): () =>
              unawaited(_save()),
        },
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: _onEnterKey,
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
      ),
    );
  }

  /// Enter saves from a single-line field (the amount field does so by
  /// itself); in the multi-line note it is a new line, on a button or chip it
  /// is theirs, and it stays the text's while a word is being composed.
  KeyEventResult _onEnterKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent ||
        (event.logicalKey != LogicalKeyboardKey.enter &&
            event.logicalKey != LogicalKeyboardKey.numpadEnter)) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final field = FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>();
    if (field == null || field.widget.maxLines != 1) {
      return KeyEventResult.ignored;
    }
    final composing = field.textEditingValue.composing;
    if (composing.isValid && !composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    unawaited(_save());
    return KeyEventResult.handled;
  }

  /// What the collapsed "Trả góp" says: the months, or "Không trả góp".
  String _installmentSummary(AppLocalizations l10n) {
    final count = _installmentCount;
    return count != null && isValidInstallmentCount(count)
        ? l10n.recordInstallmentSummary(count)
        : l10n.recordInstallmentNone;
  }

  /// "6 × 2.000.000 ₫" for [money] over the months typed, with the first
  /// part when the remainder makes it larger; `null` while the months or
  /// the amount are not valid.
  String? _installmentPreview(
    AppLocalizations l10n,
    AppLanguage language,
    Money? money,
  ) {
    final count = _installmentCount;
    if (count == null ||
        !isValidInstallmentCount(count) ||
        money == null ||
        money.minor <= 0) {
      return null;
    }
    final parts = splitInstallments(money, count);
    final part = formatMoney(parts.last, language);
    return parts.first == parts.last
        ? l10n.recordInstallmentPreview(count, part)
        : l10n.recordInstallmentPreviewFirst(
            count,
            part,
            formatMoney(parts.first, language),
          );
  }

  /// What the collapsed "Phí" says: "Phí 3.300 ₫ · Phí", "Phí 3.300 ₫"
  /// while the fee has no category, "Phí" and the text as typed when it is
  /// not an amount, or "Không có phí".
  String _feeSummary(
    AppLocalizations l10n,
    LedgerSnapshot snapshot,
    AppLanguage language,
  ) {
    final String amount;
    switch (_feeOf(language)) {
      case Err():
        return l10n.recordFeeSummaryAmount(_fee.text.trim());
      case Ok(value: null):
        return l10n.recordFeeNone;
      case Ok(value: final fee?):
        amount = formatMoney(fee, language);
    }
    final categoryId = _feeCategoryId;
    final category = categoryId == null
        ? null
        : categoryLabel(snapshot, categoryId);
    return category == null
        ? l10n.recordFeeSummaryAmount(amount)
        : l10n.recordFeeSummary(amount, category);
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
    final reason = _reason(l10n, language, snapshot);
    final enabled = !_busy;
    final transfer = _kind == TransactionKind.transfer;
    final toAccountId = _toAccountId;
    final toMemberFund = _toMemberFund;
    final sourceName = accountId == null
        ? null
        : snapshot.account(accountId)?.name;
    // When editing, ⇄ is off while the writer would not take the swap.
    final swapTaken =
        !transfer ||
        toMemberFund != null ||
        _takesEdit(snapshot, accountId: toAccountId, toAccountId: accountId);
    // Only the member moves money out of their private funds: ⇄ is off.
    final swapOn = swapTaken && toMemberFund == null;
    final String? toName;
    if (toMemberFund != null) {
      final ownerName = ref.watch(fundOwnerNamesProvider).value?[toMemberFund];
      toName = ownerName == null
          ? l10n.bookOthersPrivateFund
          : l10n.bookPrivateFundOf(ownerName);
    } else {
      toName = toAccountId == null ? null : snapshot.account(toAccountId)?.name;
    }
    // The destination of an edited transfer to a member's private funds
    // stays.
    final toLocked = _editing && toMemberFund != null;
    final fromAccount = accountId == null ? null : snapshot.account(accountId);
    final mainCurrency = household.mainCurrency;
    final foreign =
        !transfer &&
        fromAccount != null &&
        fromAccount.currency != mainCurrency;
    final cross = _crossSides(snapshot);
    final entryRate = _rateValue;
    final approx = !foreign || money == null || entryRate == null
        ? null
        : switch (convertMoney(
            money,
            rate: entryRate,
            toCurrency: mainCurrency,
          )) {
            Ok(:final value) => formatMoney(value, language),
            _ => null,
          };

    final templates = _offeredTemplates(snapshot);

    // Focus follows the order of the fields, not where they are on the
    // screen: a field scrolled under the "Lưu" bar still comes before it.
    final fields = FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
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
          if (templates.isNotEmpty) ...[
            RecordTemplateRow(
              templates: templates,
              snapshot: snapshot,
              language: language,
              onPick: enabled
                  ? (template) => _applyTemplate(snapshot, household, template)
                  : null,
            ),
            const SizedBox(height: AppSpacing.spaceXs),
          ],
          // As wide as the form, so long labels wrap instead of overflowing.
          SegmentedControl<TransactionKind>(
            key: const ValueKey('record-form-kind'),
            label: l10n.transactionDetailKind,
            keyPrefix: 'record-form-kind',
            values: const [
              TransactionKind.expense,
              TransactionKind.income,
              TransactionKind.transfer,
            ],
            selected: _kind,
            labelOf: (kind) => transactionKindLabel(l10n, kind),
            selectedColorOf: (kind) => switch (kind) {
              TransactionKind.expense => colors.expenseText,
              TransactionKind.income => colors.incomeText,
              TransactionKind.transfer => null,
            },
            // The kind of a saved transaction never changes (AD-12).
            onSelected: enabled && !_editing ? _setKind : null,
          ),
          if (_editing) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              l10n.recordEditKindLocked,
              key: const ValueKey('record-form-kind-locked'),
              style: AppTypography.bodySm.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.spaceMd),
          _RecordFieldsCard(
            children: [
              AmountInput(
                key: const ValueKey('record-form-amount'),
                controller: amount,
                language: language,
                tone: tone,
                focusNode: _amountFocus,
                autofocus: _focusAmount,
                onTap: () {
                  if (!_keypadOpen) setState(() => _keypadOpen = true);
                },
                // Enter opens the category picker once the amount is typed, and
                // saves otherwise.
                onSubmitted: () {
                  if (!_amountDone()) unawaited(_save());
                },
                // The focus moves on as usual; the picker opens after it did.
                onTab: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _amountDone();
                }),
              ),
              if (approx != null) ...[
                const SizedBox(height: AppSpacing.spaceXs),
                Text(
                  l10n.recordRateApprox(approx),
                  key: const ValueKey('record-form-rate-approx'),
                  style: AppTypography.bodySm.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.spaceMd),
              if (transfer) ...[
                RecordPickerField(
                  key: const ValueKey('record-form-from'),
                  label: l10n.recordFromLabel,
                  value: sourceName,
                  placeholder: l10n.recordPickFrom,
                  onTap: enabled
                      ? () => unawaited(
                          _pickAccount(snapshot, household, language),
                        )
                      : null,
                ),
                const SizedBox(height: AppSpacing.spaceXs),
                RecordSwapButton(
                  key: const ValueKey('record-form-swap'),
                  onPressed: enabled && swapOn
                      ? () => _swap(snapshot, household)
                      : null,
                  tooltip: toMemberFund != null
                      ? l10n.recordSwapMemberFund
                      : swapTaken
                      ? null
                      : l10n.recordSwapKeepsZone,
                ),
                const SizedBox(height: AppSpacing.spaceXs),
                RecordPickerField(
                  key: const ValueKey('record-form-to'),
                  label: l10n.recordToLabel,
                  value: toName,
                  placeholder: l10n.recordPickTo,
                  locked: toMemberFund != null,
                  hint: toLocked ? l10n.recordToMemberFundLocked : null,
                  onTap: enabled && !toLocked
                      ? () => unawaited(
                          _pickToAccount(snapshot, household, language),
                        )
                      : null,
                ),
              ] else ...[
                RecordPickerField(
                  key: const ValueKey('record-form-category'),
                  focusNode: _categoryFocus,
                  label: l10n.recordCategoryLabel,
                  value: categoryId == null
                      ? null
                      : categoryLabel(snapshot, categoryId) ??
                            _adjustmentLabel(l10n, snapshot, categoryId),
                  placeholder: l10n.recordPickCategory,
                  onTap: enabled
                      ? () => unawaited(_pickCategory(snapshot, household))
                      : null,
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                RecordPickerField(
                  key: const ValueKey('record-form-account'),
                  focusNode: _accountFocus,
                  label: l10n.recordAccountLabel,
                  value: sourceName,
                  placeholder: l10n.recordPickAccount,
                  onTap: enabled
                      ? () => unawaited(
                          _pickAccount(snapshot, household, language),
                        )
                      : null,
                ),
              ],
              const SizedBox(height: AppSpacing.spaceMd),
              NoteSuggestionField(
                controller: _note,
                focusNode: _noteFocus,
                enabled: enabled,
                suggestions:
                    ref.watch(noteSuggestionsProvider).value ??
                    const <NoteSuggestion>[],
                decoration: recordFieldDecoration(l10n.recordNoteLabel),
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  spacing: AppSpacing.spaceSm,
                  runSpacing: AppSpacing.spaceXs,
                  children: [
                    RecordTagChip(
                      key: const ValueKey('record-form-tags'),
                      count: _tags.length,
                      onPressed: enabled
                          ? () => unawaited(_editTags(snapshot))
                          : null,
                    ),
                    if (_kind != TransactionKind.transfer)
                      RecordEventChip(
                        key: const ValueKey('record-form-event'),
                        name: _eventChipName(snapshot),
                        onPressed: enabled
                            ? () => unawaited(_pickEvent(snapshot, language))
                            : null,
                      ),
                    RecordPhotoChip(
                      key: const ValueKey('record-form-photos'),
                      count: _storedPhotos(snapshot).length + _photos.length,
                      onPressed: enabled ? () => unawaited(_addPhotos()) : null,
                    ),
                  ],
                ),
              ),
              if (_storedPhotos(snapshot).isNotEmpty || _photos.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.spaceSm),
                RecordPhotoRow(
                  key: const ValueKey('record-form-photo-row'),
                  stored: _storedPhotos(snapshot),
                  added: _photos,
                  onRemoveStored: enabled
                      ? (photo) => setState(
                          () => _removedPhotos = {..._removedPhotos, photo.id},
                        )
                      : null,
                  onRemoveAdded: enabled
                      ? (photo) => setState(
                          () => _photos = [
                            for (final other in _photos)
                              if (other.id != photo.id) other,
                          ],
                        )
                      : null,
                ),
              ],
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
              if (foreign) ...[
                const SizedBox(height: AppSpacing.spaceSm),
                RecordRateField(
                  expanded: _rateExpanded,
                  label: goldUnitOfCode(fromAccount.currency) == null
                      ? null
                      : l10n.recordGoldRateLabel,
                  summary: switch (goldUnitOfCode(fromAccount.currency)) {
                    final unit? => l10n.recordGoldRateSummary(
                      goldUnitSymbol(unit, language),
                      entryRate ?? _fxRate.text.trim(),
                      currencySymbolOf(mainCurrency),
                    ),
                    null => l10n.recordRateSummary(
                      fromAccount.currency,
                      entryRate ?? _fxRate.text.trim(),
                      currencySymbolOf(mainCurrency),
                    ),
                  },
                  onToggle: enabled
                      ? () => setState(() => _rateExpanded = !_rateExpanded)
                      : null,
                  controller: _fxRate,
                  onChanged: (_) => _rateTyped(),
                  errorText: _fxRate.text.trim().isNotEmpty && entryRate == null
                      ? l10n.recordRateInvalid
                      : null,
                  enabled: enabled,
                ),
                RecordMarketPriceChip(
                  currency: fromAccount.currency,
                  currentRate: entryRate,
                  onUse: enabled
                      ? (rate) {
                          _fxRate.text = rate;
                          _rateTyped();
                        }
                      : null,
                ),
              ],
              if (_installmentCard(snapshot) != null) ...[
                const SizedBox(height: AppSpacing.spaceSm),
                RecordInstallmentField(
                  expanded: _installmentExpanded,
                  summary: _installmentSummary(l10n),
                  onToggle: enabled
                      ? () => setState(
                          () => _installmentExpanded = !_installmentExpanded,
                        )
                      : null,
                  monthsController: _installments,
                  preview: _installmentPreview(l10n, language, money),
                  enabled: enabled,
                ),
              ],
              if (transfer) ...[
                const SizedBox(height: AppSpacing.spaceSm),
                RecordFeeField(
                  expanded: _feeExpanded,
                  summary: _feeSummary(l10n, snapshot, language),
                  onToggle: enabled
                      ? () => setState(() => _feeExpanded = !_feeExpanded)
                      : null,
                  feeController: _fee,
                  feeFocusNode: _feeFocus,
                  currency: amount.currency,
                  categoryValue: _feeCategoryId == null
                      ? null
                      : categoryLabel(snapshot, _feeCategoryId!),
                  categoryPlaceholder: l10n.recordPickFeeCategory,
                  onPickCategory: enabled
                      ? () => unawaited(_pickFeeCategory(snapshot, household))
                      : null,
                  caption: sourceName == null
                      ? l10n.recordFeeCaptionNoSource
                      : l10n.recordFeeCaption(sourceName),
                  enabled: enabled,
                ),
              ],
              if (cross != null) ...[
                const SizedBox(height: AppSpacing.spaceMd),
                RecordCrossCurrencyFields(
                  fromCurrency: cross.$1.currency,
                  toCurrency: cross.$2.currency,
                  fromName: _currencyName(cross.$1.currency),
                  toName: _currencyName(cross.$2.currency),
                  rateLabel: _goldPriceLabel(
                    l10n,
                    language,
                    cross,
                    mainCurrency,
                  ),
                  toAmountLabel: _goldQuantityLabel(l10n, cross, mainCurrency),
                  rateController: _fxRate,
                  toAmountController: _toAmountText,
                  onRateChanged: (_) => _rateTyped(),
                  onToAmountChanged: (_) => _toAmountTyped(),
                  recalculatedRate: _recalculated == _FxField.rate,
                  recalculatedToAmount: _recalculated == _FxField.toAmount,
                  rateError: _fxRate.text.trim().isNotEmpty && entryRate == null
                      ? l10n.recordRateInvalid
                      : null,
                  toAmountError:
                      _toAmountText.text.trim().isNotEmpty &&
                          _toMoney(cross.$2.currency, language) == null
                      ? l10n.recordToAmountInvalid
                      : null,
                  enabled: enabled,
                ),
              ],
            ],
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
      ),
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
              focusNode: _saveFocus,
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
                      // Hides the keypad, and opens the category picker
                      // when the amount is typed.
                      onPressed: () {
                        setState(() => _keypadOpen = false);
                        _amountDone();
                      },
                      icon: const Icon(Symbols.keyboard_hide_rounded),
                      label: Text(l10n.recordKeypadDone),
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

/// The card of S11 that holds the amount and the recessed fields (Calm
/// Layers, UX-DR494): `surface-container-lowest`, `rounded.lg`, a hairline
/// and the `level-1` shadow. The field order inside it does not change.
class _RecordFieldsCard extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey('record-form-fields-card'),
    decoration: BoxDecoration(
      color: context.appColors.surfaceContainerLowest,
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
      border: Border.all(color: context.appColors.outlineVariant),
      boxShadow: context.appElevation.level1,
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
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
              icon: const Icon(Symbols.close_rounded),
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
