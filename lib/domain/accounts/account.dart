import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/money/money.dart';

part 'account.freezed.dart';

/// The kind of an account (Tài khoản tiền, FR-7). A shared fund (Quỹ chung)
/// is an account of type [fund].
enum AccountType {
  /// Cash.
  cash('cash'),

  /// A bank account.
  bank('bank'),

  /// A debit card, linked to a bank account ([Account.linkedAccountId]).
  debitCard('debit_card'),

  /// An e-wallet.
  eWallet('e_wallet'),

  /// A fund (Quỹ).
  fund('fund'),

  /// A credit card (Thẻ tín dụng): its spending makes the balance negative.
  creditCard('credit_card'),

  /// A loan (Khoản vay).
  loan('loan'),

  /// An overdraft (Thấu chi): its balance may go negative.
  overdraft('overdraft'),

  /// Savings (Tiết kiệm).
  savings('savings'),

  /// An investment (Đầu tư).
  investment('investment'),

  /// Insurance (Bảo hiểm).
  insurance('insurance'),

  /// Real estate (Bất động sản).
  realEstate('real_estate'),

  /// Money lent to someone (Cho vay).
  lent('lent'),

  /// Money borrowed from someone (Đi vay).
  borrowed('borrowed'),

  /// A gold account (Tài khoản vàng): holds a quantity of one gold type, in
  /// the shared book only (Story 16.1).
  gold('gold');

  new(this.wireName);

  /// The value stored in the `type` field.
  final String wireName;

  /// The type stored as [value], or `null` when [value] is not one.
  static AccountType? fromWire(Object? value) {
    for (final type in values) {
      if (type.wireName == value) return type;
    }
    return null;
  }
}

/// The types whose account can count a transfer into it as an expense
/// (Story 7.7, FR-50).
const Set<AccountType> accountTypesCountingTransfers = {
  AccountType.savings,
  AccountType.insurance,
  AccountType.investment,
  AccountType.loan,
};

/// Who can see an account (AD-4).
@freezed
sealed class AccountVisibility with _$AccountVisibility {
  /// In the shared book: every member sees it.
  const factory shared() = SharedVisibility;

  /// A private fund: only the member with membership [membershipId] sees it.
  const factory private(String membershipId) = PrivateVisibility;
}

/// An account (Tài khoản tiền), including funds (FR-7).
///
/// It has no balance field: a balance is always computed from the
/// transactions (AD-11), see `accountBalances`.
@freezed
abstract class Account with _$Account {
  /// Creates an account.
  const factory({
    required String id,
    required String name,
    required AccountType type,

    /// The balance before any transaction, in the account's currency.
    required Money initialBalance,
    required AccountVisibility visibility,

    /// The account group the account is shown in, if any.
    String? groupId,

    /// For a debit card: the bank account its transactions draw on.
    String? linkedAccountId,

    /// For a credit card: the account its payments come from.
    String? payingAccountId,

    /// For a credit card: the day of month the statement closes (1 to 31).
    int? statementDay,

    /// For a credit card: the day of month the payment is due (1 to 31).
    int? dueDay,

    /// Whether the balance counts in the household's total assets.
    @Default(true) bool includeInTotal,

    /// For savings, insurance, investment and loan: whether a transfer into
    /// the account counts as an expense (Story 7.7, FR-50).
    @Default(false) bool transferAsExpense,

    /// For an account in a secondary currency: the rate to the main currency
    /// (`fx_to_main`, a decimal string) at the moment the account was
    /// created, which converts its opening balance (Story 7.8); `null` for
    /// an account in the main currency.
    String? initialFxToMain,

    /// Whether the account is hidden from the pickers for new transactions.
    /// Its transactions still show and still count.
    @Default(false) bool hidden,

    /// Where the account shows in its group: accounts sort by
    /// (`sortOrder`, name, id). Every member sees the same order.
    @Default(0) int sortOrder,

    /// When the account was deleted (soft delete), or `null`.
    DateTime? deletedAt,

    /// When the account was deleted for good (`purgeAccount`), or `null`.
    /// It is deleted too, and stays only to name the other side of its
    /// transfers: nothing lists it and it cannot be restored.
    DateTime? purgedAt,
  }) = _Account;

  const new _();

  /// The ISO 4217 code of the account's currency.
  String get currency => initialBalance.currency;
}
