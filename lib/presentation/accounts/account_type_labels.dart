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
      AccountType.loan => l10n.accountTypeLoan,
      AccountType.overdraft => l10n.accountTypeOverdraft,
      AccountType.savings => l10n.accountTypeSavings,
      AccountType.investment => l10n.accountTypeInvestment,
      AccountType.insurance => l10n.accountTypeInsurance,
      AccountType.realEstate => l10n.accountTypeRealEstate,
      AccountType.lent => l10n.accountTypeLent,
      AccountType.borrowed => l10n.accountTypeBorrowed,
      AccountType.gold => l10n.accountTypeGold,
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
      AccountType.loan => l10n.accountGroupDefaultLoan,
      AccountType.overdraft => l10n.accountGroupDefaultOverdraft,
      AccountType.savings => l10n.accountGroupDefaultSavings,
      AccountType.investment => l10n.accountGroupDefaultInvestment,
      AccountType.insurance => l10n.accountGroupDefaultInsurance,
      AccountType.realEstate => l10n.accountGroupDefaultRealEstate,
      AccountType.lent => l10n.accountGroupDefaultLent,
      AccountType.borrowed => l10n.accountGroupDefaultBorrowed,
      AccountType.gold => l10n.accountGroupDefaultGold,
    };

/// The icon of account [type].
IconData accountTypeIcon(AccountType type) => switch (type) {
  AccountType.cash => Symbols.payments_rounded,
  AccountType.bank => Symbols.account_balance_rounded,
  AccountType.debitCard => Symbols.credit_card_rounded,
  AccountType.eWallet => Symbols.account_balance_wallet_rounded,
  AccountType.fund => Symbols.savings_rounded,
  AccountType.creditCard => Symbols.credit_score_rounded,
  AccountType.loan => Symbols.request_quote_rounded,
  AccountType.overdraft => Symbols.credit_card_off_rounded,
  AccountType.savings => Symbols.savings_rounded,
  AccountType.investment => Symbols.trending_up_rounded,
  AccountType.insurance => Symbols.health_and_safety_rounded,
  AccountType.realEstate => Symbols.home_work_rounded,
  AccountType.lent => Symbols.call_made_rounded,
  AccountType.borrowed => Symbols.call_received_rounded,
  AccountType.gold => Symbols.diamond_rounded,
};
