import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_deletion.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/account_privatizer.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/accounts/private_funds.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_type_labels.dart';
import 'package:our_money/presentation/amount/amount_error_message.dart';
import 'package:our_money/presentation/auth/password_field.dart'
    show fieldErrorBuilder;
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show fundOwnerNamesProvider;
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';
import 'package:our_money/presentation/gold/quantity_input.dart';
import 'package:our_money/presentation/household/create_household_screen.dart'
    show currencyChoiceLabel;
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The value of the group choice that creates the type's default group.
const String newDefaultGroupValue = '_new_default_group';

/// The value of the group choice "Chưa xếp nhóm" (no group): the private
/// fund of an editor when there is no default fund group (Story 6.1).
const String noGroupValue = '_no_group';

/// The message under the account name field for [error].
String accountNameErrorMessage(AppLocalizations l10n, NameError error) =>
    switch (error) {
      NameError.empty => l10n.accountFormNameEmpty,
      NameError.tooLong => l10n.accountFormNameTooLong(accountNameMaxLength),
    };

/// S25, the form of a shared money account (FR-7): create when [accountId]
/// is `null`, otherwise edit that account. A root route outside the
/// navigation shell ([FullScreenPage], ✕, no bottom bar or sidebar), with a
/// "Lưu" bar stuck to the bottom, behind a [WriteAccessGate] of
/// manage_accounts_and_categories.
///
/// The fields, in order: type (chosen first, fixed once the account
/// exists), name, currency (the household's main currency, read only; a
/// debit card takes its linked account's), opening balance (empty is 0,
/// may be negative), group (the type's default group, or "Nhóm mới: …"
/// when it has none yet), "Tính vào tổng" (on) and "Ẩn" (off). A debit card
/// instead has "Tài khoản liên kết" (a live, shared, not hidden bank
/// account; the one linked now stays even when hidden), no opening balance
/// and no "Tính vào tổng"; with no bank account, a sentence replaces the
/// choice and "Lưu" is off.
///
/// "Ai xem được" (`account-form-scope`) comes first: "Cả Hộ" for a shared
/// account or "Chỉ mình tôi" for a private one (FR-13). The owner chooses it
/// when creating; an editor only creates private accounts; editing, it is
/// read only. A private account may have any type of [privateAccountTypes].
/// For the type [AccountType.fund] the hidden switch reads "Lưu trữ".
///
/// While the account is private the gate needs manage_own_private_funds
/// instead, an editor's default group is "Chưa xếp nhóm" when the type has
/// none (S29 then groups it by type), and an account that can receive money
/// has the "Tài khoản nhận tiền mặc định" switch (`account-form-receiving-
/// default`): on and locked while there is no valid default or the account
/// is it, off and locked while hidden, otherwise free (off when creating).
/// Hiding the default needs a new one (`account-form-new-receiving`) when
/// another usable private account is left; with none left, a sentence warns
/// that other members will not be able to transfer money to the user.
///
/// Saving writes on the device and goes back where the form was opened
/// from, online or not (S29 for a private account, otherwise S24, when there is
/// nothing to pop); a failure shows its message. Closing with unsaved
/// changes asks "Bỏ thay đổi?" first.
///
/// Editing, the owner also gets "Xoá Tài khoản tiền" at the end of the
/// fields (Story 3.16). It asks first ([ConfirmDialog], "Huỷ" focused):
/// how many shown transactions use the account, that its incomes and
/// expenses hide until it is restored at any time from S28, the accounts
/// whose transfers with it keep showing and counting there, the debit
/// cards deleted with a bank account, and, for a debit card, that its
/// expenses stop drawing on its bank ([accountDeletionImpact]); deleting
/// the default receiving fund asks for a new one, "Xoá" off until chosen,
/// or warns when none is left. Deleting
/// goes to S24 (S29 for a private account), never back to S26, which
/// shows nothing any more, and says "Đã xoá {tên}."; a failure shows in a
/// snackbar and the form stays.
class AccountFormScreen extends ConsumerStatefulWidget {
  /// Creates S25 for a new account, or for account
  /// [accountId].
  const new({super.key, this.accountId, this.initialPrivate = false});

  /// The account edited, or `null` to create one.
  final String? accountId;

  /// Whether a new account starts as a private one.
  final bool initialPrivate;

  @override
  ConsumerState<AccountFormScreen> createState() => _AccountFormScreenState();
}

/// The values of the form, compared to tell whether something changed.
typedef _Values = ({
  AccountType type,
  String name,
  String balance,
  String? group,
  String? linked,
  String? paying,
  int? statementDay,
  int? dueDay,
  bool includeInTotal,
  bool transferAsExpense,
  bool hidden,
  bool private,
  bool makeDefault,
  String? newDefault,
  String? currency,
  String? goldCode,
});

class _AccountFormScreenState extends ConsumerState<AccountFormScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _balance = TextEditingController();
  AccountType _type = AccountType.cash;
  String? _group;
  bool _groupPicked = false;
  String? _linked;
  String? _paying;
  int? _statementDay;
  int? _dueDay;
  bool _includeInTotal = true;
  bool _transferAsExpense = false;
  bool _hidden = false;
  late bool _private = widget.initialPrivate;
  bool _makeDefault = false;
  String? _newDefault;
  // The secondary currency chosen for a new account; `null` is the main one.
  String? _currency;
  // The gold type chosen for a new gold account or a new private gold fund
  // (Story 16.2); `null` for none.
  String? _goldCode;
  int _goldFieldEpoch = 0;
  bool _canManageShared = false;
  bool _busy = false;
  Failure? _failure;

  // Why the account did not become a private fund, and whether it is moving.
  String? _moveError;
  bool _moving = false;
  _Values? _initial;
  bool _closing = false;

  bool get _editing => widget.accountId != null;

  @override
  void initState() {
    super.initState();
    _name.addListener(_changed);
    _balance.addListener(_changed);
  }

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  _Values get _values => (
    type: _type,
    name: _name.text,
    balance: _balance.text,
    // A group the form chose by itself is no change of the user's.
    group: _groupPicked ? _group : null,
    linked: _linked,
    paying: _paying,
    statementDay: _statementDay,
    dueDay: _dueDay,
    includeInTotal: _includeInTotal,
    transferAsExpense: _transferAsExpense,
    hidden: _hidden,
    private: _private,
    makeDefault: _makeDefault,
    newDefault: _newDefault,
    currency: _currency,
    goldCode: _goldCode,
  );

  /// Whether the form is for a private account now.
  bool get _isPrivate => _private;

  bool get _dirty => _initial != null && _values != _initial;

  /// Fills the form from [account] once, when editing.
  void _load(Account account, LedgerSnapshot snapshot, AppLanguage language) {
    _type = account.type;
    _name.text = account.name;
    _balance.text = account.type == AccountType.debitCard
        ? ''
        : _formatPlain(account.initialBalance, language);
    final groupId = account.groupId;
    final group = groupId == null ? null : snapshot.accountGroup(groupId);
    _group = group != null && group.deletedAt == null ? groupId : null;
    _private = account.visibility is PrivateVisibility;
    // A private fund without a group stays without one.
    if (_group == null && _private) _group = noGroupValue;
    _groupPicked = _group != null;
    _linked = account.linkedAccountId;
    _paying = account.payingAccountId;
    _statementDay = account.statementDay;
    _dueDay = account.dueDay;
    _includeInTotal = account.includeInTotal;
    _transferAsExpense = account.transferAsExpense;
    _hidden = account.hidden;
  }

  /// [money] as the user would type it: digits and the decimal mark, no
  /// symbol and no grouping; empty for 0.
  static String _formatPlain(Money money, AppLanguage language) {
    if (money.minor == 0) return '';
    final digits = minorDigitsOf(money.currency);
    final negative = money.minor < 0;
    final amount = money.minor.abs().toString().padLeft(digits + 1, '0');
    final whole = amount.substring(0, amount.length - digits);
    final fraction = amount.substring(amount.length - digits);
    final mark = language == AppLanguage.vi ? ',' : '.';
    final text = digits == 0 ? whole : '$whole$mark$fraction';
    return negative ? '-$text' : text;
  }

  /// The group the type goes to when the user has not picked one: its
  /// default group, or a new one (no group for a user who may not create
  /// groups). A private account goes to the user's private groups (Story
  /// 24.19); the
  /// other members would learn its type.
  String _defaultGroupValue(LedgerSnapshot snapshot) =>
      defaultGroupFor(_type, snapshot, scope: _scope)?.id ??
      (_canManageShared || _isPrivate ? newDefaultGroupValue : noGroupValue);

  AccountScope get _scope =>
      _isPrivate ? AccountScope.private : AccountScope.shared;

  /// The default receiving fund now, and whether the edited fund is it.
  (Account?, bool) _receiving(LedgerSnapshot snapshot) {
    final receiving = receivingFundOf(snapshot);
    return (
      receiving,
      _editing && receiving != null && receiving.id == widget.accountId,
    );
  }

  /// The private funds that may take over from the default receiving fund
  /// when it is archived or deleted.
  List<Account> _candidates(LedgerSnapshot snapshot) =>
      receivingCandidates(snapshot, excludeId: widget.accountId);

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
      context.go(_isPrivate ? AppRoutes.funds : AppRoutes.accounts);
    }
  }

  Future<void> _save(
    LedgerSnapshot snapshot,
    String mainCurrency,
    Map<String, String> rates,
  ) async {
    if (_busy) return;
    setState(() => _failure = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    final l10n = AppLocalizations.of(context);
    final language = ref.read(appLanguageProvider);
    final isCard = _type == AccountType.debitCard;
    final isCredit = _type == AccountType.creditCard;
    final currency = _currencyOf(snapshot, mainCurrency, rates);
    var balance = 0;
    if (!isCard) {
      switch (parseMoneyInput(_balance.text, currency, language)) {
        case Ok(:final value):
          balance = value.minor;
        case Err(error: AmountInputError.empty):
          balance = 0;
        case Err():
          return;
      }
    }
    final group = _group ?? _defaultGroupValue(snapshot);
    final (_, isDefault) = _receiving(snapshot);
    final archivingDefault = _isPrivate && isDefault && _hidden;
    final draft = AccountDraft(
      type: _type,
      name: _name.text,
      initialBalance: balance,
      group: switch (group) {
        newDefaultGroupValue => NewDefaultGroup(defaultGroupName(l10n, _type)),
        noGroupValue => const NoGroup(),
        _ => ExistingGroup(group),
      },
      linkedAccountId: isCard ? _linked : null,
      payingAccountId: isCredit ? _paying : null,
      statementDay: isCredit ? _statementDay : null,
      dueDay: isCredit ? _dueDay : null,
      includeInTotal: isCard || _includeInTotal,
      transferAsExpense: !_isPrivate && _transferAsExpense,
      hidden: _hidden,
      private: _isPrivate,
      makeDefault:
          _isPrivate && !_hidden && _makeDefault && !isGoldCode(currency),
      newDefaultId: archivingDefault ? _newDefault : null,
      currency: currency == mainCurrency ? null : currency,
    );
    final goldTypes = ref.read(goldTypesByCodeProvider);
    final useCases = ref.read(accountUseCasesProvider);
    if (useCases == null) {
      setState(() => _failure = const NotFoundFailure());
      return;
    }
    setState(() => _busy = true);
    final result = await useCases.saveAccount(
      snapshot: snapshot,
      draft: draft,
      mainCurrency: mainCurrency,
      rates: rates,
      goldTypes: goldTypes,
      accountId: widget.accountId,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Ok():
        _leave();
      case Err(:final error):
        setState(() => _failure = error);
    }
  }

  /// Asks before the setting changes: it applies to past transfers too
  /// (Story 7.7); "Huỷ" keeps the old value.
  Future<void> _askTransferAsExpense(bool value) async {
    final l10n = AppLocalizations.of(context);
    final apply = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.accountTransferAsExpenseConfirmTitle,
        body: l10n.accountTransferAsExpenseConfirmBody,
        actions: [
          TextButton(
            key: const ValueKey('account-form-transfer-as-expense-cancel'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('account-form-transfer-as-expense-apply'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.accountTransferAsExpenseConfirmAction),
          ),
        ],
      ),
    );
    if (apply != true || !mounted) return;
    setState(() => _transferAsExpense = value);
  }

  /// Asks, then turns the shared account into a private fund of the owner
  /// with the `moveAccountToPrivate` Command. The row listeners pause while
  /// it runs: it writes every transaction of the account.
  Future<void> _moveToPrivate() async {
    if (_busy || _closing) return;
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    final account = snapshot?.account(widget.accountId ?? '');
    if (account == null) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _failure = null;
      _moveError = null;
    });
    // A change still on this device would be refused after the move.
    if (ref.read(pendingChangeCountProvider).value != 0) {
      setState(() => _moveError = l10n.accountToPrivatePending);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.accountToPrivateTitle(account.name),
        body: l10n.accountToPrivateBody,
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('account-to-private-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.accountToPrivate),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final privatizer = ref.read(accountPrivatizerProvider);
    final release = ref.read(ledgerStoreProvider)?.holdSource();
    setState(() {
      _busy = true;
      _moving = true;
    });
    final Result<void, Failure> result;
    try {
      result =
          await privatizer?.moveToPrivate(account) ??
          const Err<void, Failure>(NotFoundFailure());
    } finally {
      release?.call();
    }
    // Not in the form: a move cut short has already taken the account away.
    final message = switch (result) {
      Ok() => l10n.accountToPrivateDone(account.name),
      Err(error: SyncRejectedFailure() || NetworkRequiredFailure()) =>
        l10n.accountToPrivateInterrupted,
      Err() => null,
    };
    if (message != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const ValueKey('account-to-private-snackbar'),
            content: Text(message),
          ),
        );
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _moving = false;
    });
    switch (result) {
      case Ok():
        // Not back to the detail of an account that is gone.
        _closing = true;
        context.go(AppRoutes.funds);
      case Err(:final error):
        setState(() => _failure = error);
    }
  }

  Future<void> _delete() async {
    final id = widget.accountId;
    if (id == null || _busy || _closing) return;
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    final account = snapshot?.account(id);
    if (snapshot == null || account == null) return;
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.read(appLanguageProvider);
    final impact = accountDeletionImpact(snapshot, id);
    final labels = BookLabels(
      l10n: l10n,
      language: language,
      snapshot: snapshot,
      memberNames: null,
      fundOwnerNames: ref.read(fundOwnerNamesProvider).value,
    );
    final linkedId = account.linkedAccountId;
    final bank = account.type == AccountType.debitCard && linkedId != null
        ? snapshot.account(linkedId)
        : null;
    final textStyle = AppTypography.bodyMd.copyWith(color: colors.onSurface);
    final blocks = <Widget>[
      if (impact.transferSides.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.accountDeleteTransfersIntro, style: textStyle),
            // The private funds of other members share one label: once.
            for (final name in {
              for (final side in impact.transferSides) labels.accountName(side),
            })
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.spaceMd,
                  top: AppSpacing.spaceXs,
                ),
                child: Text(
                  name,
                  style: AppTypography.labelLg.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
          ],
        ),
      if (impact.linkedCards.isNotEmpty)
        Text(
          l10n.accountDeleteLinkedCards(
            impact.linkedCards.map((card) => card.name).join(', '),
          ),
          style: textStyle,
        ),
      if (bank != null)
        Text(l10n.accountDeleteDebitCardNote(bank.name), style: textStyle),
    ];
    // Deleting the default receiving fund (Story 6.1): another one first.
    final (_, isDefault) = _receiving(snapshot);
    final deletingDefault =
        account.visibility is PrivateVisibility && isDefault;
    final candidates = deletingDefault
        ? _candidates(snapshot)
        : const <Account>[];
    if (deletingDefault && candidates.isEmpty) {
      blocks.add(
        Text(
          l10n.fundNoReceivingWarning,
          key: const ValueKey('account-delete-no-receiving'),
          style: textStyle,
        ),
      );
    }
    String? newDefault;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final needsNew = candidates.isNotEmpty;
          final children = [
            ...blocks,
            if (needsNew)
              DropdownButtonFormField<String>(
                icon: const Icon(Symbols.chevron_right_rounded),
                key: const ValueKey('account-delete-new-receiving'),
                initialValue: newDefault,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.fundFormNewReceivingLabel,
                  helperText: l10n.fundFormNewReceivingHelper,
                  helperMaxLines: 3,
                ),
                items: [
                  for (final fund in candidates)
                    DropdownMenuItem(value: fund.id, child: Text(fund.name)),
                ],
                onChanged: (id) => setDialogState(() => newDefault = id),
              ),
          ];
          return ConfirmDialog(
            title: l10n.accountDeleteTitle(account.name),
            body: l10n.accountDeleteBody(impact.transactionCount),
            status: children.isEmpty
                ? null
                : Column(
                    key: const ValueKey('account-delete-impact'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, block) in children.indexed) ...[
                        if (i > 0) const SizedBox(height: AppSpacing.spaceSm),
                        block,
                      ],
                    ],
                  ),
            actions: [
              TextButton(
                key: const ValueKey('account-delete-cancel'),
                autofocus: true,
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l10n.commonCancel),
              ),
              TextButton(
                key: const ValueKey('account-delete-confirm'),
                style: TextButton.styleFrom(foregroundColor: colors.error),
                onPressed: needsNew && newDefault == null
                    ? null
                    : () => Navigator.of(context).pop(true),
                child: Text(l10n.commonDelete),
              ),
            ],
          );
        },
      ),
    );
    if (confirmed != true || !mounted) return;
    final useCases = ref.read(accountUseCasesProvider);
    // The ledger as it is now: it may have changed while the dialog was
    // open.
    final current = ref.read(ledgerStateProvider).value?.snapshot;
    final messenger = ScaffoldMessenger.of(context);
    final Result<void, Failure> result;
    setState(() => _busy = true);
    if (useCases == null || current == null) {
      result = const Err(NotFoundFailure());
    } else {
      result = await useCases.deleteAccount(
        current,
        id,
        newDefaultId: newDefault,
      );
    }
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Ok():
        _closing = true;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const ValueKey('account-deleted-snackbar'),
              content: Text(l10n.accountDeleted(account.name)),
            ),
          );
        context.go(
          account.visibility is PrivateVisibility
              ? AppRoutes.funds
              : AppRoutes.accounts,
        );
      case Err(:final error):
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const ValueKey('account-delete-failed-snackbar'),
              content: Text(failureMessage(l10n, error)),
            ),
          );
    }
  }

  /// The currency of the account: the stored one when editing; for a new
  /// debit card its linked account's; otherwise the secondary currency
  /// chosen, while it still has a rate in [rates], or the main currency.
  String _currencyOf(
    LedgerSnapshot snapshot,
    String mainCurrency,
    Map<String, String> rates,
  ) {
    final id = widget.accountId;
    final stored = id == null ? null : snapshot.account(id);
    if (stored != null) return stored.currency;
    if (_type == AccountType.debitCard) {
      final linkedId = _linked;
      final linked = linkedId == null ? null : snapshot.account(linkedId);
      if (linked != null) return linked.currency;
    }
    final gold = _goldCode;
    if (gold != null &&
        (_type == AccountType.gold ||
            (_isPrivate && _type == AccountType.fund))) {
      return gold;
    }
    final chosen = _currency;
    if (chosen != null && _type != AccountType.fund && rates[chosen] != null) {
      return chosen;
    }
    return mainCurrency;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(currentHouseholdProvider).value;
    final ledger = ref.watch(ledgerStateProvider).value;
    final language = ref.watch(appLanguageProvider);
    // Kept loaded for the names of the delete dialog (Story 6.3).
    ref.watch(fundOwnerNamesProvider);
    final id = widget.accountId;
    final account = id == null ? null : ledger?.snapshot.account(id);
    // Before the form is filled, an edited account's scope is its stored one.
    final private = _initial == null && account != null
        ? account.visibility is PrivateVisibility
        : _private;
    final title = switch ((_editing, private)) {
      (true, true) => l10n.fundFormEditTitle,
      (true, false) => l10n.accountFormEditTitle,
      (false, true) => l10n.fundCreate,
      (false, false) => l10n.homeCreateMoneyAccount,
    };
    Widget body;
    if (household == null || ledger == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (id != null && (account == null || account.deletedAt != null)) {
      body = ledger.loaded
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceLg),
                child: Text(
                  l10n.failureNotFound,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyLg.copyWith(
                    color: context.appColors.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : const Center(child: CircularProgressIndicator());
    } else {
      _canManageShared = household.can(
        HouseholdPermission.manageAccountsAndCategories,
      );
      if (_initial == null) {
        if (account != null) {
          _load(account, ledger.snapshot, language);
        } else if (!_canManageShared) {
          // An editor creates private accounts only (Story 6.1).
          _private = true;
        }
        _initial = _values;
      }
      body = WriteAccessGate(
        permission: _isPrivate
            ? HouseholdPermission.manageOwnPrivateFunds
            : HouseholdPermission.manageAccountsAndCategories,
        builder: (context, canWrite) => _buildForm(
          context,
          snapshot: ledger.snapshot,
          mainCurrency: household.mainCurrency,
          rates: ref.watch(currencyRatesProvider).value ?? const {},
          goldTypes: ref.watch(goldTypesByCodeProvider),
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
        title: title,
        onClose: () => unawaited(_close()),
        child: body,
      ),
    );
  }

  /// The button that turns the shared account [stored] into a private fund,
  /// with what it does, why it is off, or that it is running.
  List<Widget> _toPrivateFields(
    AppLocalizations l10n,
    LedgerSnapshot snapshot,
    Account stored,
  ) {
    final colors = context.appColors;
    // Kept up to date for [_moveToPrivate].
    ref.watch(pendingChangeCountProvider.select((count) => count.value));
    final allowed = canMoveToPrivate(snapshot, stored);
    return [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TonalButton.icon(
          key: const ValueKey('account-form-to-private'),
          onPressed: allowed && !_busy && !_dirty
              ? () => unawaited(_moveToPrivate())
              : null,
          icon: const Icon(Symbols.lock_rounded),
          label: Text(l10n.accountToPrivate),
        ),
      ),
      const SizedBox(height: AppSpacing.spaceXs),
      Semantics(
        liveRegion: _moving,
        child: Text(
          _moving
              ? l10n.accountToPrivateRunning
              : !allowed
              ? l10n.accountToPrivateBlocked
              : _dirty
              ? l10n.accountToPrivateDirty
              : l10n.accountToPrivateHelper,
          key: const ValueKey('account-form-to-private-note'),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
      if (_moving) ...[
        const SizedBox(height: AppSpacing.spaceSm),
        const LinearProgressIndicator(),
      ],
    ];
  }

  /// The "Quỹ nhận mặc định" switch of a private fund and, while the
  /// default fund is being archived, the choice of a new one or the
  /// warning that none is left (Story 6.1).
  List<Widget> _receivingFields(
    BuildContext context,
    LedgerSnapshot snapshot,
    TextStyle choiceStyle,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final (receiving, isDefault) = _receiving(snapshot);
    final lockedOff = _hidden;
    final lockedOn = !lockedOff && (receiving == null || isDefault);
    final candidates = isDefault && _hidden
        ? _candidates(snapshot)
        : const <Account>[];
    final helper = lockedOff
        ? l10n.fundFormReceivingDefaultArchivedHelper
        : isDefault
        ? l10n.fundFormReceivingDefaultCurrentHelper
        : receiving == null
        ? l10n.fundFormReceivingDefaultFirstHelper
        : l10n.fundFormReceivingDefaultHelper;
    return [
      SwitchListTile(
        key: const ValueKey('account-form-receiving-default'),
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.fundFormReceivingDefault),
        subtitle: Text(helper),
        value: !lockedOff && (lockedOn || _makeDefault),
        onChanged: lockedOn || lockedOff || _busy
            ? null
            : (value) => setState(() => _makeDefault = value),
      ),
      if (isDefault && _hidden) ...[
        const SizedBox(height: AppSpacing.spaceSm),
        if (candidates.isEmpty)
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.fundNoReceivingWarning,
              key: const ValueKey('account-form-no-receiving'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          )
        else
          DropdownButtonFormField<String>(
            icon: const Icon(Symbols.chevron_right_rounded),
            key: const ValueKey('account-form-new-receiving'),
            initialValue: candidates.any((fund) => fund.id == _newDefault)
                ? _newDefault
                : null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: l10n.fundFormNewReceivingLabel,
              helperText: l10n.fundFormNewReceivingHelper,
              helperMaxLines: 3,
            ),
            items: [
              for (final fund in candidates)
                DropdownMenuItem(
                  value: fund.id,
                  child: Text(fund.name, style: choiceStyle),
                ),
            ],
            validator: (value) =>
                value == null ? l10n.fundFormNewReceivingEmpty : null,
            errorBuilder: fieldErrorBuilder,
            onChanged: _busy ? null : (id) => setState(() => _newDefault = id),
          ),
      ],
    ];
  }

  /// The paying account choice and the statement and due day choices of a
  /// credit card (Story 7.1).
  List<Widget> _creditCardFields(
    BuildContext context, {
    required List<Account> payers,
    required TextStyle choiceStyle,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    Widget dayField(
      String key,
      String label,
      int? value,
      ValueChanged<int?> onChanged,
    ) => DropdownButtonFormField<int>(
      icon: const Icon(Symbols.chevron_right_rounded),
      key: ValueKey(key),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        helperText: l10n.accountFormDayHelper,
        helperMaxLines: 3,
      ),
      items: [
        for (var day = creditCardDayMin; day <= creditCardDayMax; day++)
          DropdownMenuItem(
            value: day,
            child: Text('$day', style: choiceStyle),
          ),
      ],
      validator: (day) => day == null ? l10n.accountFormDayEmpty : null,
      errorBuilder: fieldErrorBuilder,
      onChanged: _busy ? null : onChanged,
    );
    return [
      if (payers.isEmpty)
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.accountFormNoPayingAccount,
            key: const ValueKey('account-form-no-paying'),
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        )
      else
        DropdownButtonFormField<String>(
          icon: const Icon(Symbols.chevron_right_rounded),
          key: const ValueKey('account-form-paying'),
          initialValue: payers.any((account) => account.id == _paying)
              ? _paying
              : null,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.accountFormPayingLabel,
            helperText: l10n.accountFormPayingHelper,
            helperMaxLines: 3,
          ),
          items: [
            for (final account in payers)
              DropdownMenuItem(
                value: account.id,
                child: Text(account.name, style: choiceStyle),
              ),
          ],
          validator: (value) =>
              value == null ? l10n.accountFormPayingEmpty : null,
          errorBuilder: fieldErrorBuilder,
          onChanged: _busy ? null : (id) => setState(() => _paying = id),
        ),
      const SizedBox(height: AppSpacing.spaceMd),
      dayField(
        'account-form-statement-day',
        l10n.accountFormStatementDayLabel,
        _statementDay,
        (day) => setState(() => _statementDay = day),
      ),
      const SizedBox(height: AppSpacing.spaceMd),
      dayField(
        'account-form-due-day',
        l10n.accountFormDueDayLabel,
        _dueDay,
        (day) => setState(() => _dueDay = day),
      ),
      const SizedBox(height: AppSpacing.spaceMd),
    ];
  }

  /// The helper of the opening balance in a secondary [currency]: what it
  /// is worth in the main currency at [rate] ("≈ X ₫"), or the plain helper
  /// while there is nothing to convert.
  String _balanceInMain(
    AppLocalizations l10n, {
    required String currency,
    required String mainCurrency,
    required String? rate,
    required AppLanguage language,
  }) {
    if (rate == null) return l10n.accountFormInitialBalanceHelper;
    final parsed = parseMoneyInput(_balance.text, currency, language);
    if (parsed case Ok(:final value) when value.minor != 0) {
      final converted = convertMoney(
        value,
        rate: rate,
        toCurrency: mainCurrency,
      );
      if (converted case Ok(value: final main)) {
        return l10n.accountFormBalanceInMain(formatMoney(main, language));
      }
    }
    return l10n.accountFormInitialBalanceHelper;
  }

  /// The line under the opening quantity: what it is worth, or `null`.
  String? _quantityValueLine(
    AppLocalizations l10n,
    AppLanguage language,
    String goldCode,
    GoldType? type,
    String mainCurrency,
  ) {
    final parsed = parseGoldQuantity(_balance.text, goldCode, language);
    if (parsed case Ok(:final value) when value.minor != 0) {
      return goldValueText(l10n, language, value, type, mainCurrency);
    }
    return null;
  }

  /// Opens S54 and chooses the gold type it saves.
  Future<void> _addGoldType({required bool private}) async {
    final code = await context.push<String>(
      AppRoutes.newGoldTypeLocation(private: private),
    );
    if (!mounted) return;
    // A cancelled add must not leave the "add" row shown as the choice.
    setState(() {
      if (code != null) _goldCode = code;
      _goldFieldEpoch += 1;
    });
  }

  static const String _addGoldValue = '_add_gold_type';
  static const String _mainCurrencyValue = '_main_currency';

  /// The gold type choice of a new gold account (Story 16.2): the Household
  /// gold types, then "Thêm Loại vàng…" for the owner. With [forPrivate] it
  /// is the currency choice of a new private fund: the main currency, the
  /// Household gold types, the member's own, and "Tạo Loại vàng riêng…" last.
  Widget _goldTypeField(
    BuildContext context, {
    required Map<String, GoldType> goldTypes,
    required String mainCurrency,
    required TextStyle choiceStyle,
    required bool forPrivate,
  }) {
    final l10n = AppLocalizations.of(context);
    final choices = [
      for (final type in goldTypes.values)
        if (type.visibility is SharedGoldType) type,
      if (forPrivate)
        for (final type in goldTypes.values)
          if (type.visibility is PrivateGoldType) type,
    ];
    final selected = choices.any((type) => type.code == _goldCode)
        ? _goldCode
        : null;
    final addValue = forPrivate || _canManageShared ? _addGoldValue : null;
    return KeyedSubtree(
      key: ValueKey(_goldFieldEpoch),
      child: DropdownButtonFormField<String>(
        icon: const Icon(Symbols.chevron_right_rounded),
        key: ValueKey(
          forPrivate ? 'account-form-currency' : 'account-form-gold-type',
        ),
        initialValue: selected ?? (forPrivate ? _mainCurrencyValue : null),
        isExpanded: true,
        decoration: InputDecoration(
          labelText: forPrivate
              ? l10n.accountFormCurrencyLabel
              : l10n.goldPickerLabel,
          helperText: forPrivate
              ? l10n.accountFormCurrencyMain
              : (choices.isEmpty && !_canManageShared
                    ? l10n.goldPickerEmpty
                    : l10n.goldAccountFormCurrencyNote),
          helperMaxLines: 4,
        ),
        items: [
          if (forPrivate)
            DropdownMenuItem(
              value: _mainCurrencyValue,
              child: Text(
                currencyChoiceLabel(l10n, mainCurrency),
                style: choiceStyle,
              ),
            ),
          for (final type in choices)
            DropdownMenuItem(
              value: type.code,
              child: Text(goldTypeName(l10n, type), style: choiceStyle),
            ),
          if (addValue != null)
            DropdownMenuItem(
              value: addValue,
              child: Text(
                forPrivate ? l10n.goldPickerAddPrivate : l10n.goldPickerAdd,
                style: choiceStyle,
              ),
            ),
        ],
        validator: (value) =>
            !forPrivate && selected == null ? l10n.goldPickerRequired : null,
        errorBuilder: fieldErrorBuilder,
        onChanged: _busy
            ? null
            : (value) {
                if (value == _addGoldValue) {
                  unawaited(_addGoldType(private: forPrivate));
                } else {
                  setState(
                    () =>
                        _goldCode = value == _mainCurrencyValue ? null : value,
                  );
                }
              },
      ),
    );
  }

  Widget _buildForm(
    BuildContext context, {
    required LedgerSnapshot snapshot,
    required String mainCurrency,
    required Map<String, String> rates,
    required Map<String, GoldType> goldTypes,
    required AppLanguage language,
    required bool canWrite,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final isGoldAccount = _type == AccountType.gold;
    final isCard = _type == AccountType.debitCard;
    final isFund = _type == AccountType.fund;
    final choiceStyle = AppTypography.bodyLg.copyWith(color: colors.onSurface);
    final isPrivate = _isPrivate;
    final stored = widget.accountId == null
        ? null
        : snapshot.account(widget.accountId!);
    final groups = [
      ...liveGroupsInOrder(snapshot, scope: _scope),
      // A private account may still be in a group of the household.
      if (isPrivate)
        for (final group in liveGroupsInOrder(
          snapshot,
          scope: AccountScope.shared,
        ))
          if (group.id == stored?.groupId) group,
    ];
    final defaultGroup = defaultGroupFor(_type, snapshot, scope: _scope);
    final fallbackGroup = _defaultGroupValue(snapshot);
    // A group deleted meanwhile is no longer a choice. A private account may
    // stay without one.
    final groupChoices = {
      if (defaultGroup == null) fallbackGroup,
      if (isPrivate && _groupPicked && _group == noGroupValue) noGroupValue,
      for (final group in groups) group.id,
    };
    if (!_groupPicked || !groupChoices.contains(_group)) {
      _group = fallbackGroup;
    }
    final groupValue = _group ?? fallbackGroup;
    final types = stored != null
        ? [
            for (final type in creatableAccountTypes)
              if (typesAfterEdit(snapshot, stored).contains(type)) type,
          ]
        : [
            for (final type in creatableAccountTypes)
              if (!isPrivate || privateAccountTypes.contains(type)) type,
          ];
    final banks = isCard
        ? linkableBankAccounts(snapshot, keepId: stored?.linkedAccountId)
        : const <Account>[];
    final noBank = isCard && banks.isEmpty;
    final isCredit = _type == AccountType.creditCard;
    final currency = _currencyOf(snapshot, mainCurrency, rates);
    final payers = isCredit
        ? payingAccountCandidates(
            snapshot,
            currency: currency,
            keepId: stored?.payingAccountId,
          )
        : const <Account>[];
    final noPayer = isCredit && payers.isEmpty;
    // A new account that is not a debit card or a fund may use any secondary
    // currency that has a rate (Story 7.8).
    final canChooseCurrency =
        !_editing && !isCard && !isFund && !isGoldAccount && rates.isNotEmpty;
    final failure = _failure;
    final margin = windowClassOf(context).margin;

    final fields = <Widget>[
      // The owner chooses who sees a new account; anyone else, and any
      // edit, reads it (Story 6.1).
      if (!_editing && _canManageShared)
        DropdownButtonFormField<bool>(
          icon: const Icon(Symbols.chevron_right_rounded),
          key: const ValueKey('account-form-scope'),
          initialValue: _private,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.fundFormScopeLabel,
            helperText: _private
                ? l10n.fundFormScopePrivateHelper
                : l10n.fundFormScopeHelper,
            helperMaxLines: 4,
          ),
          items: [
            DropdownMenuItem(
              value: false,
              child: Text(l10n.fundFormScopeShared, style: choiceStyle),
            ),
            DropdownMenuItem(
              value: true,
              child: Text(l10n.fundFormScopePrivate, style: choiceStyle),
            ),
          ],
          onChanged: _busy
              ? null
              : (private) {
                  if (private == null) return;
                  setState(() {
                    _private = private;
                    _goldCode = null;
                    // Cards and gold accounts are shared only.
                    if (private && !privateAccountTypes.contains(_type)) {
                      _type = AccountType.cash;
                      _groupPicked = false;
                    }
                    // The default group depends on who sees the account.
                    // Each side has its own groups.
                    _groupPicked = false;
                    _group = null;
                  });
                },
        )
      else
        InputDecorator(
          key: const ValueKey('account-form-scope'),
          decoration: InputDecoration(
            labelText: l10n.fundFormScopeLabel,
            helperText: _private
                ? l10n.fundFormScopePrivateHelper
                : l10n.fundFormScopeHelper,
            helperMaxLines: 4,
            enabled: false,
          ),
          child: Text(
            _private ? l10n.fundFormScopePrivate : l10n.fundFormScopeShared,
            style: choiceStyle,
          ),
        ),
      const SizedBox(height: AppSpacing.spaceMd),
      // Built again when the scope changes: the types it offers change too.
      KeyedSubtree(
        key: ValueKey('account-form-types-$isPrivate'),
        child: DropdownButtonFormField<AccountType>(
          icon: const Icon(Symbols.chevron_right_rounded),
          key: const ValueKey('account-form-type'),
          initialValue: _type,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.accountFormTypeLabel,
            helperText: stored == null
                ? null
                : types.length == 1
                ? l10n.accountFormTypeFixed
                : stored.transferAsExpense
                ? l10n.accountFormTypeCountsTransfers
                : null,
            helperMaxLines: 3,
          ),
          items: [
            for (final type in types)
              DropdownMenuItem(
                value: type,
                child: Text(
                  accountTypeChoiceLabel(l10n, type),
                  style: choiceStyle,
                ),
              ),
          ],
          onChanged: types.length == 1 || _busy
              ? null
              : (type) {
                  if (type == null || type == _type) return;
                  setState(() {
                    // An account in the default group of its type follows it to
                    // the group of the new type.
                    if (_group != null && _group == defaultGroup?.id) {
                      _groupPicked = false;
                    }
                    _type = type;
                    if (type == stored?.type && !_groupPicked) {
                      // Back to the stored type: nothing has changed.
                      _group = stored?.groupId;
                      _groupPicked = _group != null;
                    }
                    _goldCode = null;
                    if (!_groupPicked) {
                      _group = _defaultGroupValue(snapshot);
                    } else if (_group == newDefaultGroupValue ||
                        _group == noGroupValue) {
                      // The "new group" choice belongs to the old type.
                      _groupPicked = false;
                      _group = _defaultGroupValue(snapshot);
                    }
                  });
                },
        ),
      ),
      const SizedBox(height: AppSpacing.spaceMd),
      TextFormField(
        key: const ValueKey('account-form-name'),
        controller: _name,
        enabled: !_busy,
        decoration: InputDecoration(labelText: l10n.accountFormNameLabel),
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.next,
        validator: (value) {
          final error = validateName(value ?? '', accountNameMaxLength);
          return error == null ? null : accountNameErrorMessage(l10n, error);
        },
        errorBuilder: fieldErrorBuilder,
      ),
      const SizedBox(height: AppSpacing.spaceMd),
      if (!_editing && isGoldAccount)
        _goldTypeField(
          context,
          goldTypes: goldTypes,
          mainCurrency: mainCurrency,
          choiceStyle: choiceStyle,
          forPrivate: false,
        )
      else if (!_editing && isPrivate && isFund)
        _goldTypeField(
          context,
          goldTypes: goldTypes,
          mainCurrency: mainCurrency,
          choiceStyle: choiceStyle,
          forPrivate: true,
        )
      else if (isGoldCode(currency))
        InputDecorator(
          key: const ValueKey('account-form-currency'),
          decoration: InputDecoration(
            labelText: l10n.goldPickerLabel,
            helperText: l10n.accountFormCurrencyFixed,
            helperMaxLines: 3,
            enabled: false,
          ),
          child: Text(
            goldTypes[currency]?.label ?? l10n.accountTypeGold,
            style: choiceStyle,
          ),
        )
      else if (canChooseCurrency)
        DropdownButtonFormField<String>(
          icon: const Icon(Symbols.chevron_right_rounded),
          key: const ValueKey('account-form-currency'),
          initialValue: currency,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.accountFormCurrencyLabel,
            helperText: currency == mainCurrency
                ? l10n.accountFormCurrencyMain
                : l10n.accountFormCurrencyRate(
                    currency,
                    rates[currency] ?? '',
                    currencySymbolOf(mainCurrency),
                  ),
            helperMaxLines: 3,
          ),
          items: [
            for (final code in [mainCurrency, ...rates.keys])
              DropdownMenuItem(
                value: code,
                child: Text(
                  currencyChoiceLabel(l10n, code),
                  style: choiceStyle,
                ),
              ),
          ],
          onChanged: _busy
              ? null
              : (code) => setState(
                  () => _currency = code == mainCurrency ? null : code,
                ),
        )
      else
        InputDecorator(
          key: const ValueKey('account-form-currency'),
          decoration: InputDecoration(
            labelText: l10n.accountFormCurrencyLabel,
            helperText: _editing
                ? l10n.accountFormCurrencyFixed
                : isCard
                ? l10n.accountFormCurrencyLinked
                : l10n.accountFormCurrencyMain,
            helperMaxLines: 3,
            enabled: false,
          ),
          child: Text(currencyChoiceLabel(l10n, currency), style: choiceStyle),
        ),
      const SizedBox(height: AppSpacing.spaceMd),
      if (isCard) ...[
        if (noBank)
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.accountFormNoBankAccount,
              key: const ValueKey('account-form-no-bank'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          )
        else
          DropdownButtonFormField<String>(
            icon: const Icon(Symbols.chevron_right_rounded),
            key: const ValueKey('account-form-linked'),
            initialValue: banks.any((bank) => bank.id == _linked)
                ? _linked
                : null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: l10n.accountFormLinkedLabel,
              helperText: l10n.accountFormLinkedHelper,
              helperMaxLines: 3,
            ),
            items: [
              for (final bank in banks)
                DropdownMenuItem(
                  value: bank.id,
                  child: Text(bank.name, style: choiceStyle),
                ),
            ],
            validator: (value) =>
                value == null ? l10n.accountFormLinkedEmpty : null,
            errorBuilder: fieldErrorBuilder,
            onChanged: _busy ? null : (id) => setState(() => _linked = id),
          ),
        const SizedBox(height: AppSpacing.spaceMd),
      ] else ...[
        if (isCredit)
          ..._creditCardFields(
            context,
            payers: payers,
            choiceStyle: choiceStyle,
          ),
        if (isGoldCode(currency))
          QuantityInput(
            key: const ValueKey('account-form-balance'),
            controller: _balance,
            goldCode: currency,
            language: language,
            label: l10n.goldQuantityInitialLabel(
              goldUnitName(l10n, goldUnitOfCode(currency)!),
            ),
            enabled: !_busy,
            valueLine: _quantityValueLine(
              l10n,
              language,
              currency,
              goldTypes[currency],
              mainCurrency,
            ),
          )
        else
          TextFormField(
            key: const ValueKey('account-form-balance'),
            controller: _balance,
            enabled: !_busy,
            keyboardType: const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
            decoration: InputDecoration(
              labelText: l10n.accountFormInitialBalanceLabel,
              helperText: currency == mainCurrency
                  ? l10n.accountFormInitialBalanceHelper
                  : _balanceInMain(
                      l10n,
                      currency: currency,
                      mainCurrency: mainCurrency,
                      rate: stored?.initialFxToMain ?? rates[currency],
                      language: language,
                    ),
              helperMaxLines: 3,
              suffixText: currencySymbolOf(currency),
            ),
            textInputAction: TextInputAction.next,
            validator: (value) =>
                switch (parseMoneyInput(value ?? '', currency, language)) {
                  Ok() => null,
                  Err(:final error) => amountErrorMessage(l10n, error),
                },
            errorBuilder: fieldErrorBuilder,
          ),
        const SizedBox(height: AppSpacing.spaceMd),
      ],
      DropdownButtonFormField<String>(
        icon: const Icon(Symbols.chevron_right_rounded),
        key: ValueKey('account-form-group-$_type'),
        initialValue: groupValue,
        isExpanded: true,
        decoration: InputDecoration(labelText: l10n.accountFormGroupLabel),
        items: [
          if (groupChoices.contains(newDefaultGroupValue))
            DropdownMenuItem(
              value: newDefaultGroupValue,
              child: Text(
                l10n.accountFormNewGroup(defaultGroupName(l10n, _type)),
                style: choiceStyle,
              ),
            ),
          if (groupChoices.contains(noGroupValue))
            DropdownMenuItem(
              value: noGroupValue,
              child: Text(l10n.accountSectionUngrouped, style: choiceStyle),
            ),
          for (final group in groups)
            DropdownMenuItem(
              value: group.id,
              child: Text(group.name, style: choiceStyle),
            ),
        ],
        onChanged: _busy
            ? null
            : (value) => setState(() {
                _group = value;
                _groupPicked = true;
              }),
      ),
      const SizedBox(height: AppSpacing.spaceSm),
      if (!isCard)
        SwitchListTile(
          key: const ValueKey('account-form-include-in-total'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.accountFormIncludeInTotal),
          subtitle: Text(l10n.accountFormIncludeInTotalHelper),
          value: _includeInTotal,
          onChanged: _busy
              ? null
              : (value) => setState(() => _includeInTotal = value),
        ),
      if (!isPrivate && accountTypesCountingTransfers.contains(_type))
        SwitchListTile(
          key: const ValueKey('account-form-transfer-as-expense'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.accountFormTransferAsExpense),
          subtitle: Text(l10n.accountFormTransferAsExpenseHelper),
          value: _transferAsExpense,
          onChanged: _busy || !_canManageShared
              ? null
              : (value) => unawaited(_askTransferAsExpense(value)),
        ),
      SwitchListTile(
        key: const ValueKey('account-form-hidden'),
        contentPadding: EdgeInsets.zero,
        title: Text(isFund ? l10n.fundFormArchive : l10n.accountFormHidden),
        subtitle: Text(
          isFund ? l10n.fundFormArchiveHelper : l10n.accountFormHiddenHelper,
        ),
        value: _hidden,
        onChanged: _busy ? null : (value) => setState(() => _hidden = value),
      ),
      if (isPrivate &&
          receivingAccountTypes.contains(_type) &&
          currency == mainCurrency)
        ..._receivingFields(context, snapshot, choiceStyle)
      else if (isPrivate && isGoldCode(currency))
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
          child: Text(
            l10n.goldFundNoReceiving,
            key: const ValueKey('account-form-gold-no-receiving'),
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      if (stored != null &&
          _canManageShared &&
          canWrite &&
          stored.visibility is! PrivateVisibility &&
          changeableAccountTypes.contains(stored.type)) ...[
        const SizedBox(height: AppSpacing.spaceLg),
        ..._toPrivateFields(l10n, snapshot, stored),
      ],
      // Only who manages the account deletes it, the owner a shared one and
      // its holder a private fund: others get no button at all (Stories
      // 3.16, 6.1).
      if (_editing && canWrite) ...[
        const SizedBox(height: AppSpacing.spaceLg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: DangerTonalButton.icon(
            key: const ValueKey('account-form-delete'),
            onPressed: _busy ? null : () => unawaited(_delete()),
            icon: const Icon(Symbols.delete_rounded),
            label: Text(l10n.accountDelete),
          ),
        ),
      ],
      if (_moveError ?? (failure == null ? null : failureMessage(l10n, failure))
          case final message?) ...[
        const SizedBox(height: AppSpacing.spaceMd),
        Semantics(liveRegion: true, child: FieldError(message: message)),
      ],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: margin,
              vertical: AppSpacing.spaceMd,
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: mediumMaxContentWidth,
                ),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: fields,
                  ),
                ),
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: margin,
                vertical: AppSpacing.spaceSm,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: mediumMaxContentWidth,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const ValueKey('account-form-save'),
                      onPressed: !canWrite || _busy || noBank || noPayer
                          ? null
                          : () =>
                                unawaited(_save(snapshot, mainCurrency, rates)),
                      child: Text(l10n.commonSave),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
