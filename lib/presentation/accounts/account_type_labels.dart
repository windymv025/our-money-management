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
    };

/// The icon of account [type].
IconData accountTypeIcon(AccountType type) => switch (type) {
  AccountType.cash => Icons.payments_outlined,
  AccountType.bank => Icons.account_balance_outlined,
  AccountType.debitCard => Icons.credit_card,
  AccountType.eWallet => Icons.account_balance_wallet_outlined,
  AccountType.fund => Icons.savings_outlined,
};
