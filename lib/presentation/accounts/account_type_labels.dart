import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

/// The name of account [type], for the type line of an account card.
String accountTypeLabel(AppLocalizations l10n, AccountType type) =>
    switch (type) {
      AccountType.cash => l10n.accountTypeCash,
      AccountType.bank => l10n.accountTypeBank,
      AccountType.debitCard => l10n.accountTypeDebitCard,
      AccountType.eWallet => l10n.accountTypeEWallet,
      AccountType.fund => l10n.accountTypeFund,
      AccountType.creditCard => l10n.accountTypeCreditCard,
    };

/// The name of account [type] in the type choice of the account form: a
/// fund is "Quỹ" there (the card's type line says "Quỹ chung"), every other
/// type is [accountTypeLabel].
String accountTypeChoiceLabel(AppLocalizations l10n, AccountType type) =>
    type == AccountType.fund
    ? l10n.accountTypeChoiceFund
    : accountTypeLabel(l10n, type);

/// The name of the default group of [type], in the language the app is
/// shown in when the group is created (it never changes by itself after).
String defaultGroupName(AppLocalizations l10n, AccountType type) =>
    switch (type) {
      AccountType.cash => l10n.accountGroupDefaultCash,
      AccountType.bank => l10n.accountGroupDefaultBank,
      AccountType.debitCard => l10n.accountGroupDefaultDebitCard,
      AccountType.eWallet => l10n.accountGroupDefaultEWallet,
      AccountType.fund => l10n.accountGroupDefaultFund,
      AccountType.creditCard => l10n.accountGroupDefaultCreditCard,
    };

/// The icon of account [type].
IconData accountTypeIcon(AccountType type) => switch (type) {
  AccountType.cash => Symbols.payments_rounded,
  AccountType.bank => Symbols.account_balance_rounded,
  AccountType.debitCard => Symbols.credit_card_rounded,
  AccountType.eWallet => Symbols.account_balance_wallet_rounded,
  AccountType.fund => Symbols.savings_rounded,
  AccountType.creditCard => Symbols.credit_score_rounded,
};
