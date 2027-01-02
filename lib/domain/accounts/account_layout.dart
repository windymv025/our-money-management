import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/reports/balances.dart';

/// The key of the section of accounts with no live group ("Chưa xếp nhóm").
/// Group IDs are UUIDs, so it never clashes with one.
const String ungroupedSectionKey = '_ungrouped';

/// The key of the section of hidden accounts ("Đã ẩn (N)").
const String hiddenSectionKey = '_hidden';

/// The key of the section of private accounts of [type] that have no live
/// group (S29).
String typeSectionKey(AccountType type) => '_type_${type.wireName}';

/// Which accounts an [AccountLayout] holds.
enum AccountScope {
  /// The shared accounts and the reader's own private ones (pickers).
  all,

  /// The accounts every member sees ("Tài khoản chung", S24).
  shared,

  /// The reader's own private accounts ("Tài khoản riêng", S29).
  private;

  /// Whether [account] is in this scope.
  bool has(Account account) => switch (this) {
    all => true,
    shared => account.visibility is SharedVisibility,
    private => account.visibility is PrivateVisibility,
  };

  /// Whether the accounts of this scope have [group] as one of their own.
  bool hasGroup(AccountGroup group) => switch (this) {
    all => true,
    shared => group.visibility is SharedVisibility,
    private => group.visibility is PrivateVisibility,
  };
}

/// What kind of section an [AccountSection] is.
enum AccountSectionKind {
  /// A live account group.
  group,

  /// The accounts whose group is missing or deleted.
  ungrouped,

  /// The private accounts of one type that have no live group.
  type,

  /// The hidden accounts.
  hidden,
}

/// One account in an [AccountSection], with its balance.
@immutable
final class AccountEntry {
  /// Creates the entry of [account].
  const new({required this.account, required this.balance, this.linked});

  /// The account.
  final Account account;

  /// The balance of [account] (`accountBalances`), in its currency. A debit
  /// card has none of its own: its transactions count on [linked].
  final Money balance;

  /// For a debit card: its linked account, when the snapshot has it.
  final Account? linked;

  @override
  bool operator ==(Object other) =>
      other is AccountEntry &&
      other.account == account &&
      other.balance == balance &&
      other.linked == linked;

  @override
  int get hashCode => Object.hash(account, balance, linked);
}

/// One section of the money accounts screen (S24):
/// a group, the accounts without a group, or the hidden accounts.
@immutable
final class AccountSection {
  /// Creates a section.
  const new({
    required this.kind,
    required this.key,
    required this.entries,
    required this.total,
    this.group,
    this.type,
  });

  /// What the section is.
  final AccountSectionKind kind;

  /// The group ID, [ungroupedSectionKey], [typeSectionKey] or
  /// [hiddenSectionKey]: the key of the collapsed state and of a reorder.
  final String key;

  /// The group of a [AccountSectionKind.group] section, otherwise `null`.
  final AccountGroup? group;

  /// The type of a [AccountSectionKind.type] section, otherwise `null`.
  final AccountType? type;

  /// The accounts, in display order.
  final List<AccountEntry> entries;

  /// The sum of the balances of [entries] that count in the total.
  final Money total;

  /// Whether the section has no account.
  bool get isEmpty => entries.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is AccountSection &&
      other.kind == kind &&
      other.key == key &&
      other.group == group &&
      other.type == type &&
      other.total == total &&
      _sameList(other.entries, entries);

  @override
  int get hashCode =>
      Object.hash(kind, key, group, type, total, Object.hashAll(entries));
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The money accounts of a household as S24 shows them.
@immutable
final class AccountLayout {
  /// Creates a layout.
  const new({
    required this.sections,
    required this.hidden,
    required this.total,
    this.unpricedGold = const [],
  });

  /// The live groups in order (empty ones too), then the ungrouped section
  /// when it has accounts. Hidden accounts are in none of them.
  final List<AccountSection> sections;

  /// The hidden accounts, or `null` when there is none.
  final AccountSection? hidden;

  /// The sum of every section total, [hidden] included.
  final Money total;

  /// The gold codes of counted accounts that [total] leaves out because
  /// there is no gold type or no usable price for them.
  final List<String> unpricedGold;

  /// Whether some live account is shown outside [hidden].
  bool get hasVisibleAccounts => sections.any((section) => !section.isEmpty);

  /// Whether there is no live account at all.
  bool get isEmpty => !hasVisibleAccounts && hidden == null;

  @override
  bool operator ==(Object other) =>
      other is AccountLayout &&
      other.hidden == hidden &&
      other.total == total &&
      _sameList(other.sections, sections) &&
      _sameList(other.unpricedGold, unpricedGold);

  @override
  int get hashCode => Object.hash(
    hidden,
    total,
    Object.hashAll(sections),
    Object.hashAll(unpricedGold),
  );
}

/// Orders two items by (`sortOrder`, name, id).
int _compareOrder(
  int sortA,
  String nameA,
  String idA,
  int sortB,
  String nameB,
  String idB,
) {
  final bySort = sortA.compareTo(sortB);
  if (bySort != 0) return bySort;
  final byName = nameA.compareTo(nameB);
  if (byName != 0) return byName;
  return idA.compareTo(idB);
}

/// The live groups of [snapshot] in [scope], in display order: the shared
/// ones, then the reader's private ones (Story 24.19).
List<AccountGroup> liveGroupsInOrder(
  LedgerSnapshot snapshot, {
  AccountScope scope = AccountScope.all,
}) =>
    snapshot.accountGroups
        .where((group) => group.deletedAt == null && scope.hasGroup(group))
        .toList()
      ..sort((a, b) {
        final private = a.visibility is PrivateVisibility;
        if (private != (b.visibility is PrivateVisibility)) {
          return private ? 1 : -1;
        }
        return _compareOrder(
          a.sortOrder,
          a.name,
          a.id,
          b.sortOrder,
          b.name,
          b.id,
        );
      });

/// Orders two accounts by (`sortOrder`, name, id).
int compareAccounts(Account a, Account b) =>
    _compareOrder(a.sortOrder, a.name, a.id, b.sortOrder, b.name, b.id);

/// The key of the section [account] shows in, ignoring [Account.hidden]:
/// its group ID when that group is live, otherwise [ungroupedSectionKey].
String groupKeyOf(Account account, LedgerSnapshot snapshot) {
  final groupId = account.groupId;
  if (groupId == null) return ungroupedSectionKey;
  final group = snapshot.accountGroup(groupId);
  return group == null || group.deletedAt != null
      ? ungroupedSectionKey
      : groupId;
}

/// The key of the section [account] shows in when a screen lists [scope],
/// ignoring [Account.hidden]: as [groupKeyOf], but private accounts with no
/// live group are in one section per type.
String sectionKeyOf(
  Account account,
  LedgerSnapshot snapshot,
  AccountScope scope,
) {
  final key = groupKeyOf(account, snapshot);
  return scope == AccountScope.private && key == ungroupedSectionKey
      ? typeSectionKey(account.type)
      : key;
}

/// The live accounts of [snapshot] in display order: by group (groups in
/// order, then no group), then by (`sortOrder`, name, id) in the group.
/// Hidden accounts are included at their place.
List<Account> liveAccountsInOrder(LedgerSnapshot snapshot) {
  final groups = liveGroupsInOrder(snapshot);
  final rank = {for (final (i, group) in groups.indexed) group.id: i};
  int rankOf(Account account) =>
      rank[groupKeyOf(account, snapshot)] ?? groups.length;
  return snapshot.accounts
      .where((account) => account.deletedAt == null)
      .toList()
    ..sort((a, b) {
      final byGroup = rankOf(a).compareTo(rankOf(b));
      return byGroup != 0 ? byGroup : compareAccounts(a, b);
    });
}

/// The layout of the money accounts in [snapshot] (S24), with totals
/// in [mainCurrency].
///
/// - Deleted accounts are left out; hidden ones are only in
///   [AccountLayout.hidden], at the end.
/// - An account with no group, or whose group is missing or deleted, is in
///   the "Chưa xếp nhóm" section, just before the hidden ones.
/// - A section total adds the balances of its accounts that count in the
///   total and are in [mainCurrency]; a debit card adds nothing (its
///   balance is on its linked account). Accounts in another currency are in
///   no total (multi-currency comes in Epic 7).
/// - [AccountLayout.total] adds every section, the hidden one included.
/// - Only accounts and groups of [scope] are in it. In [AccountScope.private]
///   the accounts with no live group are in one section per type instead of
///   "Chưa xếp nhóm", and the household's groups that still hold private
///   accounts (from before Story 24.19) come after the private groups.
///
/// Balances are computed here, never stored (AD-11).
AccountLayout accountLayout(
  LedgerSnapshot snapshot,
  String mainCurrency, {
  Map<String, GoldType> goldTypes = const {},
  AccountScope scope = AccountScope.all,
}) {
  final entryOf = _entryMaker(snapshot);
  final unpriced = <String>[];

  int totalOf(List<AccountEntry> entries) =>
      _totalInMainCurrency(entries, mainCurrency, goldTypes, unpriced);

  final ordered = liveAccountsInOrder(snapshot);
  final byKey = <String, List<AccountEntry>>{};
  final hidden = <AccountEntry>[];
  for (final account in ordered) {
    if (!scope.has(account)) continue;
    if (account.hidden) {
      hidden.add(entryOf(account));
    } else {
      final key = sectionKeyOf(account, snapshot, scope);
      (byKey[key] ??= []).add(entryOf(account));
    }
  }

  final sections = <AccountSection>[
    for (final group in [
      ...liveGroupsInOrder(snapshot, scope: scope),
      if (scope == AccountScope.private)
        for (final group in liveGroupsInOrder(
          snapshot,
          scope: AccountScope.shared,
        ))
          if (byKey.containsKey(group.id)) group,
    ])
      _section(
        AccountSectionKind.group,
        group.id,
        byKey[group.id] ?? const [],
        totalOf,
        mainCurrency,
        group: group,
      ),
    if (scope == AccountScope.private)
      for (final type in AccountType.values)
        if (byKey[typeSectionKey(type)] case final entries?)
          _section(
            AccountSectionKind.type,
            typeSectionKey(type),
            entries,
            totalOf,
            mainCurrency,
            type: type,
          ),
    if (byKey[ungroupedSectionKey] case final entries?)
      _section(
        AccountSectionKind.ungrouped,
        ungroupedSectionKey,
        entries,
        totalOf,
        mainCurrency,
      ),
  ];
  final hiddenSection = hidden.isEmpty
      ? null
      : _section(
          AccountSectionKind.hidden,
          hiddenSectionKey,
          hidden,
          totalOf,
          mainCurrency,
        );
  var total = hiddenSection?.total.minor ?? 0;
  for (final section in sections) {
    total += section.total.minor;
  }
  return AccountLayout(
    sections: List.unmodifiable(sections),
    hidden: hiddenSection,
    total: Money(total, mainCurrency),
    unpricedGold: List.unmodifiable(unpriced),
  );
}

/// Builds the [AccountEntry] of an account of [snapshot], with its balance.
AccountEntry Function(Account) _entryMaker(LedgerSnapshot snapshot) {
  final balances = accountBalances(snapshot);
  return (account) {
    final linkedId = account.linkedAccountId;
    return AccountEntry(
      account: account,
      balance: balances[account.id] ?? Money(0, account.currency),
      linked: account.type == AccountType.debitCard && linkedId != null
          ? snapshot.account(linkedId)
          : null,
    );
  };
}

/// The sum, in minor units of [mainCurrency], of the balances of [entries]
/// that count in a total: `includeInTotal` on, not a debit card (its
/// balance is on its linked account) and in [mainCurrency].
int _totalInMainCurrency(
  List<AccountEntry> entries,
  String mainCurrency,
  Map<String, GoldType> goldTypes,
  List<String> unpriced,
) {
  var total = 0;
  for (final entry in entries) {
    final account = entry.account;
    if (!account.includeInTotal || account.type == AccountType.debitCard) {
      continue;
    }
    final currency = entry.balance.currency;
    if (isGoldCode(currency)) {
      // Gold counts at the price of today (Story 16.1, AD-11).
      final type = goldTypes[currency];
      final value = type == null
          ? null
          : valueOfGold(entry.balance, type, mainCurrency);
      if (value case Ok(:final value)) {
        total += value.minor;
      } else if (!unpriced.contains(currency)) {
        unpriced.add(currency);
      }
      continue;
    }
    if (currency != mainCurrency) continue;
    total += entry.balance.minor;
  }
  return total;
}

AccountSection _section(
  AccountSectionKind kind,
  String key,
  List<AccountEntry> entries,
  int Function(List<AccountEntry>) totalOf,
  String mainCurrency, {
  AccountGroup? group,
  AccountType? type,
}) => AccountSection(
  kind: kind,
  key: key,
  group: group,
  type: type,
  entries: List.unmodifiable(entries),
  total: Money(totalOf(entries), mainCurrency),
);

/// The accounts a new transaction may use (the pickers of Story 3.8): live
/// and not hidden, in display order.
List<Account> pickableAccounts(LedgerSnapshot snapshot) => [
  for (final account in liveAccountsInOrder(snapshot))
    if (!account.hidden) account,
];

/// The accounts a debit card may draw on: live shared bank accounts that
/// are not hidden, in display order. [keepId], the account a card is linked
/// to now, stays in the list even when hidden.
List<Account> linkableBankAccounts(LedgerSnapshot snapshot, {String? keepId}) =>
    [
      for (final account in liveAccountsInOrder(snapshot))
        if (account.type == AccountType.bank &&
            account.visibility is SharedVisibility &&
            (!account.hidden || account.id == keepId))
          account,
    ];

/// The types of account that can pay a credit card.
const Set<AccountType> payingAccountTypes = {
  AccountType.bank,
  AccountType.cash,
  AccountType.eWallet,
};

/// The live accounts of [scope], hidden ones included, that are in no live
/// group, in display order.
List<Account> ungroupedAccounts(LedgerSnapshot snapshot, AccountScope scope) =>
    [
      for (final account in liveAccountsInOrder(snapshot))
        if (scope.has(account) &&
            groupKeyOf(account, snapshot) == ungroupedSectionKey)
          account,
    ];

/// The accounts a credit card may be paid from: live shared bank, cash and
/// e-wallet accounts in [currency] that are not hidden, in display order.
/// [keepId], the paying account now, stays in the list even when hidden.
List<Account> payingAccountCandidates(
  LedgerSnapshot snapshot, {
  required String currency,
  String? keepId,
}) => [
  for (final account in liveAccountsInOrder(snapshot))
    if (payingAccountTypes.contains(account.type) &&
        account.visibility is SharedVisibility &&
        account.currency == currency &&
        (!account.hidden || account.id == keepId))
      account,
];

/// The default group of [type] for the accounts of [scope]: the first live
/// group, in display order, whose `defaultForType` is [type]; `null` when
/// there is none.
AccountGroup? defaultGroupFor(
  AccountType type,
  LedgerSnapshot snapshot, {
  AccountScope scope = AccountScope.shared,
}) {
  for (final group in liveGroupsInOrder(snapshot, scope: scope)) {
    if (group.defaultForType == type) return group;
  }
  return null;
}
