import 'dart:async';

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_deletion.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/accounts/private_funds.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';

/// The types an account can change between after it is made (Money Manager:
/// moving an account to another group), such as an imported account to a
/// fund. The balance and the transactions stay. A debit card, a credit card
/// and gold have data of their own, so they keep their type.
const Set<AccountType> changeableAccountTypes = {
  AccountType.cash,
  AccountType.bank,
  AccountType.eWallet,
  AccountType.fund,
  AccountType.loan,
  AccountType.overdraft,
  AccountType.savings,
  AccountType.investment,
  AccountType.insurance,
  AccountType.realEstate,
  AccountType.lent,
  AccountType.borrowed,
};

/// The types [account] can have after an edit: only its own for a
/// card or an account counting gold, and for a bank account a debit card is
/// linked to.
/// The account a credit card is paid from keeps a type that can pay it
/// (deleted cards count too, since they may be restored). While transfers
/// into the account count as expenses, only the types that can do so: losing
/// that would change past reports, which its own switch asks about first.
Set<AccountType> typesAfterEdit(LedgerSnapshot snapshot, Account account) {
  if (isGoldCode(account.currency) ||
      !changeableAccountTypes.contains(account.type) ||
      snapshot.accounts.any(
        (other) =>
            other.type == AccountType.debitCard &&
            other.linkedAccountId == account.id,
      )) {
    return {account.type};
  }
  final paysCard = snapshot.accounts.any(
    (other) =>
        other.type == AccountType.creditCard &&
        other.payingAccountId == account.id,
  );
  if (paysCard) return {account.type, ...payingAccountTypes};
  return account.transferAsExpense
      ? accountTypesCountingTransfers
      : changeableAccountTypes;
}

/// The longest account name, in characters after trimming.
const int accountNameMaxLength = 50;

/// The longest account group name, in characters after trimming.
const int accountGroupNameMaxLength = 40;

/// The account types the account form offers, in order: the four money
/// account types of Story 3.4, the credit card, the Story 7.5 types, the gold
/// account (Story 16.2, the owner only), then shared funds (Story 3.5).
const List<AccountType> creatableAccountTypes = [
  AccountType.cash,
  AccountType.bank,
  AccountType.debitCard,
  AccountType.eWallet,
  AccountType.creditCard,
  AccountType.loan,
  AccountType.overdraft,
  AccountType.savings,
  AccountType.investment,
  AccountType.insurance,
  AccountType.realEstate,
  AccountType.lent,
  AccountType.borrowed,
  AccountType.gold,
  AccountType.fund,
];

/// Why a name cannot be used.
enum NameError {
  /// Nothing but spaces was typed.
  empty,

  /// Longer than the limit.
  tooLong,
}

/// Why [name] cannot be used with at most [maxLength] characters, or `null`
/// when it can. Spaces at both ends do not count.
NameError? validateName(String name, int maxLength) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return NameError.empty;
  if (trimmed.runes.length > maxLength) return NameError.tooLong;
  return null;
}

/// The group a new or edited account goes to.
@immutable
sealed class GroupChoice {
  const new();
}

/// An existing live group.
final class ExistingGroup extends GroupChoice {
  /// Chooses the group [groupId].
  const new(this.groupId);

  /// The ID of the group.
  final String groupId;

  @override
  bool operator ==(Object other) =>
      other is ExistingGroup && other.groupId == groupId;

  @override
  int get hashCode => groupId.hashCode;
}

/// A new default group of the account's type, named [name] (in the
/// language of the app when it is created). When a default group of that
/// type exists by the time of saving, the account goes there instead.
final class NewDefaultGroup extends GroupChoice {
  /// Chooses a new default group named [name].
  const new(this.name);

  /// The name of the group to create.
  final String name;

  @override
  bool operator ==(Object other) =>
      other is NewDefaultGroup && other.name == name;

  @override
  int get hashCode => name.hashCode;
}

/// No group: the account shows in "Chưa xếp nhóm" (Story 6.1: the private
/// fund of an editor, who may not create the default "Quỹ" group).
final class NoGroup extends GroupChoice {
  /// Chooses no group.
  const new();

  @override
  bool operator ==(Object other) => other is NoGroup;

  @override
  int get hashCode => (NoGroup).hashCode;
}

/// What the account form (S25) sends to save an account.
@immutable
final class AccountDraft {
  /// Creates a draft.
  const new({
    required this.type,
    required this.name,
    required this.group,
    this.initialBalance = 0,
    this.linkedAccountId,
    this.payingAccountId,
    this.statementDay,
    this.dueDay,
    this.includeInTotal = true,
    this.transferAsExpense = false,
    this.hidden = false,
    this.private = false,
    this.makeDefault = false,
    this.newDefaultId,
    this.currency,
  });

  /// For a new account: the ISO 4217 code of a secondary currency
  /// (Story 7.8), or `null` for the main currency. A gold account needs the
  /// code of a Household gold type here; a private fund may have the code of
  /// a gold type it can use (Story 16.2). Ignored once the account
  /// exists (the currency never changes), for a debit card (the currency of
  /// its linked account) and for a fund.
  final String? currency;

  /// Whether the account is a private fund of the writer (Story 6.1); fixed
  /// once the account exists.
  final bool private;

  /// For a private fund: make it the default receiving fund (Quỹ nhận mặc
  /// định). The first usable private fund becomes it anyway.
  final bool makeDefault;

  /// For the private fund that is the default receiving fund and is being
  /// archived ([hidden]): the private fund that becomes the default
  /// instead. Required when there is one ([receivingCandidates]).
  final String? newDefaultId;

  /// The type; fixed once the account exists.
  final AccountType type;

  /// The name as typed; trimmed when saved.
  final String name;

  /// The balance before any transaction, in minor units of the account's
  /// currency. Ignored for a debit card (always 0).
  final int initialBalance;

  /// The group.
  final GroupChoice group;

  /// For a debit card: the bank account it draws on.
  final String? linkedAccountId;

  /// For a credit card: the account its payments come from.
  final String? payingAccountId;

  /// For a credit card: the statement day, 1 to 31.
  final int? statementDay;

  /// For a credit card: the due day, 1 to 31.
  final int? dueDay;

  /// Whether the balance counts in the totals. Ignored for a debit card
  /// (always `true`).
  final bool includeInTotal;

  /// Whether a transfer into the account counts as an expense (Story 7.7).
  /// Kept only for savings, insurance, investment and loan.
  final bool transferAsExpense;

  /// Whether the account is hidden from the pickers.
  final bool hidden;
}

/// The next `sortOrder` after [orders]: their maximum plus 1, or 0 when
/// there is none.
int _nextOrder(Iterable<int> orders) {
  var next = 0;
  for (final order in orders) {
    if (order + 1 > next) next = order + 1;
  }
  return next;
}

/// The next `sortOrder` in group [groupId] (`null`: no group): after every
/// live account in it, hidden ones included.
int _nextAccountOrder(LedgerSnapshot snapshot, String? groupId) => _nextOrder([
  for (final account in snapshot.accounts)
    if (account.deletedAt == null && account.groupId == groupId)
      account.sortOrder,
]);

/// The next `sortOrder` of a group of [scope]: after every live one.
int _nextGroupOrder(LedgerSnapshot snapshot, AccountScope scope) => _nextOrder([
  for (final group in liveGroupsInOrder(snapshot, scope: scope))
    group.sortOrder,
]);

/// Who sees what a writer of [membershipId] makes in [scope]; `null` for the
/// private scope without a membership.
AccountVisibility? _visibilityOf(AccountScope scope, String? membershipId) =>
    switch ((scope, membershipId)) {
      (AccountScope.private, final String id) => AccountVisibility.private(id),
      (AccountScope.private, null) => null,
      _ => const AccountVisibility.shared(),
    };

/// Whether a live account of the scope of [group], hidden ones included, is
/// in it.
///
/// A plain loop on purpose: as a closure inside [DeleteAccountGroup], this
/// check crashes the Android AOT compiler of Dart 3.14.0 (linearscan.cc).
bool _groupInUse(LedgerSnapshot snapshot, AccountGroup group) {
  for (final account in snapshot.accounts) {
    if (account.deletedAt == null &&
        account.groupId == group.id &&
        _scopeOf(account).hasGroup(group)) {
      return true;
    }
  }
  return false;
}

/// The scope of [account].
AccountScope _scopeOf(Account account) =>
    account.visibility is PrivateVisibility
    ? AccountScope.private
    : AccountScope.shared;

Future<Result<void, Failure>> _write(
  LedgerWriter writer,
  List<LedgerOperation> operations,
) async {
  if (operations.isEmpty) return const Ok(null);
  final result = await writer.write(operations);
  return result.map((_) {});
}

/// What a change of one private fund does to the default receiving fund
/// (Story 6.1): the zone document change to write with it, if any, and the
/// default fund before and after.
final class _DefaultPlan {
  const new(this.zoneChange, this.before, this.after);

  final PrivateZoneChange? zoneChange;
  final Account? before;
  final Account? after;

  /// Tells the other members, right after the local write of [batches],
  /// when whether the member takes private transfers, or the currency,
  /// changed; the publisher's write waits in the offline queue like the
  /// ledger's, so a restart before the server answers loses neither. When
  /// the server refuses one of [batches], publishes the previous state back.
  /// Not awaited, so a write made offline never waits for it; a failure is
  /// ignored.
  void publishAfter(
    List<LedgerBatch> batches,
    PrivateReceivingPublisher? receiving,
  ) {
    if (receiving == null) return;
    final was = before;
    final now = after;
    if ((was == null) == (now == null) && was?.currency == now?.currency) {
      return;
    }
    try {
      unawaited(
        receiving
            .publish(accepts: now != null, currency: now?.currency)
            .catchError((Object _) {}),
      );
      unawaited(
        Future.wait([for (final batch in batches) batch.confirmed])
            .then((results) {
              if (results.every((result) => result is Ok)) return null;
              return receiving.publish(
                accepts: was != null,
                currency: was?.currency,
              );
            })
            .catchError((Object _) {}),
      );
    } on Object {
      // Publishing never fails the use case.
    }
  }
}

/// Writes [operations] like [_write]; once written, [plan] publishes the
/// member's receiving fields ([_DefaultPlan.publishAfter]).
Future<Result<void, Failure>> _writeAndPublish(
  LedgerWriter writer,
  List<LedgerOperation> operations,
  _DefaultPlan? plan,
  PrivateReceivingPublisher? receiving,
) async {
  if (operations.isEmpty) return const Ok(null);
  final result = await writer.write(operations);
  if (result case Ok(:final value)) plan?.publishAfter(value, receiving);
  return result.map((_) {});
}

/// The default receiving fund once private fund [changed] is written as it
/// is (a deleted fund has `deletedAt`), over [snapshot] (Story 6.1):
///
/// - a usable fund (live, not archived) becomes the default when there is
///   no valid default, or when [makeDefault];
/// - the default fund archived or deleted hands over to [newDefaultId],
///   which must be one of the other usable funds when there is one
///   ([InvalidDataFailure] otherwise); with none left, there is no default;
/// - otherwise the default stays.
Result<_DefaultPlan, Failure> _planDefault(
  LedgerSnapshot snapshot,
  Account changed, {
  required String membershipId,
  bool makeDefault = false,
  String? newDefaultId,
}) {
  final before = receivingFundOf(snapshot);
  final afterFunds = LedgerSnapshot(
    accounts: [...snapshot.accounts, changed],
    accountGroups: snapshot.accountGroups,
    privateZone: snapshot.privateZone,
  );
  final usable =
      changed.deletedAt == null &&
      !changed.hidden &&
      canReceivePrivateTransfers(changed);
  final String? target;
  if (before != null && before.id == changed.id && !usable) {
    final candidates = receivingCandidates(afterFunds, excludeId: changed.id);
    if (candidates.isEmpty) {
      target = null;
    } else if (candidates.any((fund) => fund.id == newDefaultId)) {
      target = newDefaultId;
    } else {
      return const Err(InvalidDataFailure());
    }
  } else if (usable && (receivingFundOf(afterFunds) == null || makeDefault)) {
    target = changed.id;
  } else {
    // The zone may name [changed] already, now usable again.
    return Ok(_DefaultPlan(null, before, receivingFundOf(afterFunds)));
  }

  final stored = snapshot.privateZone;
  final PrivateZoneChange? zoneChange;
  if (stored == null) {
    zoneChange = target == null
        ? null
        : PrivateZoneChange.create(
            PrivateZone(
              membershipId: membershipId,
              defaultReceivingFundId: target,
            ),
          );
  } else if (stored.defaultReceivingFundId != target) {
    zoneChange = PrivateZoneChange.update(
      before: stored,
      after: stored.copyWith(defaultReceivingFundId: target),
    );
  } else {
    zoneChange = null;
  }
  final after = target == null ? null : afterFunds.account(target);
  return Ok(_DefaultPlan(zoneChange, before, after));
}

/// The operation writing [change] of a private fund with the zone document
/// change of [plan], or the zone change alone when [change] is `null`;
/// `null` when there is nothing to write.
LedgerOperation? _withZone(
  AccountChange? change,
  _DefaultPlan? plan, {
  List<LedgerChange> companions = const [],
}) {
  final zoneChange = plan?.zoneChange;
  if (change == null) {
    return zoneChange == null ? null : LedgerOperation(zoneChange);
  }
  return LedgerOperation(change, companions: [...companions, ?zoneChange]);
}

/// The live account [id] of [snapshot]: [NotFoundFailure] when there is
/// none, [InvalidDataFailure] when it is deleted.
Result<Account, Failure> _liveAccount(LedgerSnapshot snapshot, String id) {
  final account = snapshot.account(id);
  if (account == null) return const Err(NotFoundFailure());
  if (account.deletedAt != null) return const Err(InvalidDataFailure());
  return Ok(account);
}

/// The live group [id] of [snapshot]: [NotFoundFailure] when there is
/// none, [InvalidDataFailure] when it is deleted.
Result<AccountGroup, Failure> _liveGroup(LedgerSnapshot snapshot, String id) {
  final group = snapshot.accountGroup(id);
  if (group == null) return const Err(NotFoundFailure());
  if (group.deletedAt != null) return const Err(InvalidDataFailure());
  return Ok(group);
}

/// Creates or edits a shared money account (S25, FR-7; the owner only), or
/// a private fund of the writer (Story 6.1; the owner and editors).
///
/// - The name is trimmed and 1 to [accountNameMaxLength] characters.
/// - A new account has a type of [creatableAccountTypes] and the main
///   currency; a debit card instead has the currency of its linked account,
///   an initial balance of 0 and counts in the total. An edit keeps the
///   currency, and the type may change within [typesAfterEdit].
/// - A debit card needs a linked account: a live shared bank account in the
///   card's currency, not hidden unless it is the one linked now.
/// - [NewDefaultGroup] creates the group (with `defaultForType`) before the
///   account, in the same write, unless a default group of the type exists
///   by now; [NoGroup] leaves the account without a group. A new account,
///   or one moved to another group, goes last in it.
/// - A private account ([AccountDraft.private]) has a type of
///   [privateAccountTypes] and the visibility of the writer's membership; an
///   edit never changes the visibility. Its group is a group of the shared
///   book.
///   The default receiving fund follows the rules of `_planDefault`: the
///   zone document change goes in the same operation, and once written the
///   member's receiving fields are published when they change.
///
/// [InvalidDataFailure] for anything not valid, [NotFoundFailure] for an ID
/// the snapshot does not have. Nothing is written on a failure.
final class SaveAccount {
  /// Creates the use case writing through [_writer]; [newId] makes the IDs
  /// of new accounts and groups (UUID v7 by default). `membershipId` is the
  /// writer's membership, needed for private funds; `receiving` publishes
  /// whether they take private transfers.
  const new(this._writer, {this._newId, this._membershipId, this._receiving});

  final LedgerWriter _writer;
  final String Function()? _newId;
  final String? _membershipId;
  final PrivateReceivingPublisher? _receiving;

  /// Saves [draft] as a new account ([accountId] `null`) or as the edit of
  /// account [accountId], in a household whose main currency is
  /// [mainCurrency]. [rates] are the household's current rates of its
  /// secondary currencies (`currencies/{code}`): a new account in one of
  /// them keeps the current rate in `initialFxToMain`, and has none to keep
  /// when the currency has no rate, which gives [InvalidDataFailure].
  /// [goldTypes] are the gold types the caller can use, by code: a new gold
  /// account needs a Household one, a new private fund may use any.
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required AccountDraft draft,
    required String mainCurrency,
    Map<String, String> rates = const {},
    Map<String, GoldType> goldTypes = const {},
    String? accountId,
  }) async {
    final makeId = _newId ?? newId;
    if (validateName(draft.name, accountNameMaxLength) != null) {
      return const Err(InvalidDataFailure());
    }
    final name = draft.name.trim();

    Account? before;
    if (accountId != null) {
      switch (_liveAccount(snapshot, accountId)) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          before = value;
      }
      if (!typesAfterEdit(snapshot, before).contains(draft.type)) {
        return const Err(InvalidDataFailure());
      }
      // The scope of an account never changes (shared ⇄ private).
      if ((before.visibility is PrivateVisibility) != draft.private) {
        return const Err(InvalidDataFailure());
      }
    } else if (!creatableAccountTypes.contains(draft.type)) {
      return const Err(InvalidDataFailure());
    }
    final membershipId = _membershipId;
    if (draft.private &&
        (!privateAccountTypes.contains(draft.type) || membershipId == null)) {
      return const Err(InvalidDataFailure());
    }
    final isCard = draft.type == AccountType.debitCard;
    final isGold = draft.type == AccountType.gold;

    var currency = before?.currency ?? mainCurrency;
    var initialFxToMain = before?.initialFxToMain;
    final chosen = draft.currency;
    final goldChoice =
        isGold ||
        (draft.private &&
            draft.type == AccountType.fund &&
            chosen != null &&
            isGoldCode(chosen));
    if (before == null && goldChoice) {
      // A gold account counts gold of a Household type; a private fund may
      // also count gold of one of its holder's private types (Story 16.2).
      final type = chosen == null ? null : goldTypes[chosen];
      final owner = switch (type?.visibility) {
        PrivateGoldType(:final membershipId) => membershipId,
        _ => null,
      };
      if (type == null ||
          !isWellFormedGoldType(type) ||
          (isGold && type.visibility is! SharedGoldType) ||
          (owner != null && owner != membershipId)) {
        return const Err(InvalidDataFailure());
      }
      currency = type.code;
      initialFxToMain = type.fxToMain;
    } else if (before == null &&
        chosen != null &&
        chosen != mainCurrency &&
        draft.type != AccountType.debitCard &&
        draft.type != AccountType.fund &&
        !isGold) {
      final rate = rates[chosen];
      if (!secondaryCurrencyChoices.contains(chosen) ||
          rate == null ||
          !isValidRate(rate)) {
        return const Err(InvalidDataFailure());
      }
      currency = chosen;
      initialFxToMain = rate;
    }
    String? linkedId;
    if (isCard) {
      linkedId = draft.linkedAccountId;
      if (linkedId == null) return const Err(InvalidDataFailure());
      final linked = linkableBankAccounts(
        snapshot,
        keepId: before?.linkedAccountId,
      ).where((account) => account.id == linkedId).firstOrNull;
      if (linked == null) {
        return snapshot.account(linkedId) == null
            ? const Err(NotFoundFailure())
            : const Err(InvalidDataFailure());
      }
      if (before == null) {
        currency = linked.currency;
      } else if (linked.currency != currency) {
        return const Err(InvalidDataFailure());
      }
    }

    String? payingId;
    int? statementDay;
    int? dueDay;
    if (draft.type == AccountType.creditCard) {
      payingId = draft.payingAccountId;
      statementDay = draft.statementDay;
      dueDay = draft.dueDay;
      // A plan counts its parts in the cycles of the statement day it was
      // made with, so the day stays while a plan runs on the card.
      if (before != null &&
          statementDay != before.statementDay &&
          snapshot.installmentPlans.any(
            (plan) =>
                plan.deletedAt == null && plan.cardAccountId == before!.id,
          )) {
        return const Err(InvalidDataFailure());
      }
      if (payingId == null ||
          !isValidCreditCardDay(statementDay) ||
          !isValidCreditCardDay(dueDay)) {
        return const Err(InvalidDataFailure());
      }
      final usable = payingAccountCandidates(
        snapshot,
        currency: currency,
        keepId: before?.payingAccountId,
      ).any((account) => account.id == payingId);
      if (!usable) {
        return snapshot.account(payingId) == null
            ? const Err(NotFoundFailure())
            : const Err(InvalidDataFailure());
      }
    }

    final operations = <LedgerOperation>[];
    final scope = draft.private ? AccountScope.private : AccountScope.shared;
    final String? groupId;
    switch (draft.group) {
      case NoGroup():
        groupId = null;
      case ExistingGroup(groupId: final id):
        switch (_liveGroup(snapshot, id)) {
          case Err(:final error):
            return Err(error);
          case Ok(value: final group):
            // A private account may stay in the shared group it was in
            // before Story 24.19, but never joins one.
            if (!scope.hasGroup(group) && before?.groupId != id) {
              return const Err(InvalidDataFailure());
            }
        }
        groupId = id;
      case NewDefaultGroup(name: final groupName):
        final existing = defaultGroupFor(draft.type, snapshot, scope: scope);
        if (existing != null) {
          groupId = existing.id;
        } else {
          if (validateName(groupName, accountGroupNameMaxLength) != null) {
            return const Err(InvalidDataFailure());
          }
          final group = AccountGroup(
            id: makeId(),
            name: groupName.trim(),
            visibility: _visibilityOf(scope, membershipId)!,
            sortOrder: _nextGroupOrder(snapshot, scope),
            defaultForType: draft.type,
          );
          operations.add(LedgerOperation(AccountGroupChange.create(group)));
          groupId = group.id;
        }
    }

    final sortOrder = before != null && before.groupId == groupId
        ? before.sortOrder
        : _nextAccountOrder(snapshot, groupId);
    final initialBalance = Money(isCard ? 0 : draft.initialBalance, currency);
    final includeInTotal = isCard || draft.includeInTotal;
    final transferAsExpense =
        draft.transferAsExpense &&
        !draft.private &&
        accountTypesCountingTransfers.contains(draft.type);

    final Account after;
    if (before == null) {
      after = Account(
        id: makeId(),
        name: name,
        type: draft.type,
        initialBalance: initialBalance,
        visibility: draft.private
            ? AccountVisibility.private(membershipId!)
            : const AccountVisibility.shared(),
        groupId: groupId,
        linkedAccountId: linkedId,
        payingAccountId: payingId,
        statementDay: statementDay,
        dueDay: dueDay,
        includeInTotal: includeInTotal,
        transferAsExpense: transferAsExpense,
        initialFxToMain: initialFxToMain,
        hidden: draft.hidden,
        sortOrder: sortOrder,
      );
    } else {
      after = before.copyWith(
        name: name,
        type: draft.type,
        initialBalance: initialBalance,
        groupId: groupId,
        linkedAccountId: linkedId,
        payingAccountId: payingId,
        statementDay: statementDay,
        dueDay: dueDay,
        includeInTotal: includeInTotal,
        transferAsExpense: transferAsExpense,
        hidden: draft.hidden,
        sortOrder: sortOrder,
      );
    }
    final change = before == null
        ? AccountChange.create(after)
        : after != before
        ? AccountChange.update(before: before, after: after)
        : null;

    _DefaultPlan? plan;
    if (draft.private) {
      switch (_planDefault(
        snapshot,
        after,
        membershipId: membershipId!,
        makeDefault: draft.makeDefault,
        newDefaultId: draft.newDefaultId,
      )) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          plan = value;
      }
    }
    if (_withZone(change, plan) case final operation?) {
      operations.add(operation);
    }
    return await _writeAndPublish(_writer, operations, plan, _receiving);
  }
}

/// Creates an empty account group with a name, last in the list: a shared
/// one (the owner only), or one for the writer's own private accounts (Story
/// 24.19; the owner and editors). [InvalidDataFailure] when the name is not 1
/// to [accountGroupNameMaxLength] characters after trimming.
final class CreateAccountGroup {
  /// Creates the use case writing through [_writer]; [newId] makes the ID
  /// of the group (UUID v7 by default) and `membershipId` is the writer's.
  const new(this._writer, {this._newId, this._membershipId});

  final LedgerWriter _writer;
  final String Function()? _newId;
  final String? _membershipId;

  /// Creates the group for the accounts of [scope].
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String name, {
    AccountScope scope = AccountScope.shared,
  }) async {
    final visibility = _visibilityOf(scope, _membershipId);
    if (visibility == null ||
        validateName(name, accountGroupNameMaxLength) != null) {
      return const Err(InvalidDataFailure());
    }
    final group = AccountGroup(
      id: (_newId ?? newId)(),
      name: name.trim(),
      visibility: visibility,
      sortOrder: _nextGroupOrder(snapshot, scope),
    );
    return await _write(_writer, [
      LedgerOperation(AccountGroupChange.create(group)),
    ]);
  }
}

/// Renames a live account group (the owner only; a private one: its holder).
/// Its `defaultForType` stays, so new accounts of that type still go there.
final class RenameAccountGroup {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Renames the group.
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String groupId,
    String name,
  ) async {
    if (validateName(name, accountGroupNameMaxLength) != null) {
      return const Err(InvalidDataFailure());
    }
    final AccountGroup before;
    switch (_liveGroup(snapshot, groupId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        before = value;
    }
    final after = before.copyWith(name: name.trim());
    if (after == before) return const Ok(null);
    return await _write(_writer, [
      LedgerOperation(AccountGroupChange.update(before: before, after: after)),
    ]);
  }
}

/// Deletes (softly) a live account group (the owner only; a private one: its
/// holder), only when no live account of its own scope, hidden ones included,
/// is in it: [InvalidDataFailure] otherwise. Private accounts do not keep a
/// shared group: the owner cannot see those of
/// the others, and an account whose group is deleted shows under its type.
final class DeleteAccountGroup {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Deletes the group.
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String groupId,
  ) async {
    final AccountGroup group;
    switch (_liveGroup(snapshot, groupId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        group = value;
    }
    if (_groupInUse(snapshot, group)) return const Err(InvalidDataFailure());
    return await _write(_writer, [
      LedgerOperation(AccountGroupChange.delete(group)),
    ]);
  }
}

/// Hides or shows a live account (the owner only; a private fund: its
/// owner). A hidden account leaves the pickers; its transactions and
/// balance stay. Hiding a fund is archiving it (FR-13).
///
/// For a private fund, the default receiving fund follows the rules of
/// [SaveAccount]: archiving the default fund needs `newDefaultId` when
/// another usable private fund is left ([InvalidDataFailure] otherwise,
/// nothing written).
final class SetAccountHidden {
  /// Creates the use case writing through [_writer]; see [SaveAccount] for
  /// `membershipId` and `receiving`.
  const new(this._writer, {this._membershipId, this._receiving});

  final LedgerWriter _writer;
  final String? _membershipId;
  final PrivateReceivingPublisher? _receiving;

  /// Sets `hidden` to [hidden].
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String accountId, {
    required bool hidden,
    String? newDefaultId,
  }) async {
    final Account before;
    switch (_liveAccount(snapshot, accountId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        before = value;
    }
    if (before.hidden == hidden) return const Ok(null);
    final after = before.copyWith(hidden: hidden);
    final change = AccountChange.update(before: before, after: after);
    switch (_privatePlan(snapshot, after, _membershipId, newDefaultId)) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final plan):
        return await _writeAndPublish(
          _writer,
          [_withZone(change, plan)!],
          plan,
          _receiving,
        );
    }
  }
}

/// The default receiving fund plan of [changed] when it is a private fund
/// of [membershipId], or `null` for any other account.
Result<_DefaultPlan?, Failure> _privatePlan(
  LedgerSnapshot snapshot,
  Account changed,
  String? membershipId,
  String? newDefaultId,
) {
  final visibility = changed.visibility;
  if (visibility is! PrivateVisibility) return const Ok(null);
  if (visibility.membershipId != membershipId) {
    return const Err(PermissionDeniedFailure());
  }
  return _planDefault(
    snapshot,
    changed,
    membershipId: visibility.membershipId,
    newDefaultId: newDefaultId,
  );
}

/// Deletes (softly) a live account (the owner only, Story 3.16), with the
/// live debit cards linked to it when it is a bank account
/// ([deletionGroupOf]): one operation, so one batch and the same
/// `deletedAt`. Nothing is written to its transactions (AD-11):
/// `ledgerVisibility` hides its incomes and expenses until it is restored.
///
/// [NotFoundFailure] for an account the snapshot does not have,
/// [InvalidDataFailure] for one already deleted; nothing is written then.
///
/// Deleting the default receiving fund follows the rules of
/// [SetAccountHidden] (`newDefaultId`).
final class DeleteAccount {
  /// Creates the use case writing through [_writer]; see [SaveAccount] for
  /// `membershipId` and `receiving`.
  const new(this._writer, {this._membershipId, this._receiving});

  final LedgerWriter _writer;
  final String? _membershipId;
  final PrivateReceivingPublisher? _receiving;

  /// Deletes account [accountId].
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String accountId, {
    String? newDefaultId,
  }) async {
    final Account account;
    switch (_liveAccount(snapshot, accountId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        account = value;
    }
    // Any moment marks it deleted for the plan; the writer stamps the real
    // one.
    final deleted = account.copyWith(deletedAt: DateTime.utc(1970));
    switch (_privatePlan(snapshot, deleted, _membershipId, newDefaultId)) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final plan):
        return await _writeAndPublish(
          _writer,
          [
            _withZone(
              AccountChange.delete(account),
              plan,
              companions: [
                for (final card in deletionGroupOf(snapshot, accountId).skip(1))
                  AccountChange.delete(card),
              ],
            )!,
          ],
          plan,
          _receiving,
        );
    }
  }
}

/// Restores a deleted account (the owner only, Story 3.16), at any time
/// after its deletion (FR-7), with the debit cards linked to it that were
/// deleted with it (the same `deletedAt`); cards deleted on their own stay
/// deleted.
///
/// [NotFoundFailure] for an account the snapshot does not have;
/// [InvalidDataFailure] for a live one, and for a debit card whose bank is
/// still deleted ([restoreBlockerOf]). Nothing is written then.
///
/// A restored private fund becomes the default receiving fund when there
/// is no valid one (see [SaveAccount]).
final class RestoreAccount {
  /// Creates the use case writing through [_writer]; see [SaveAccount] for
  /// `membershipId` and `receiving`.
  const new(this._writer, {this._membershipId, this._receiving});

  final LedgerWriter _writer;
  final String? _membershipId;
  final PrivateReceivingPublisher? _receiving;

  /// Restores account [accountId].
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String accountId,
  ) async {
    final account = snapshot.account(accountId);
    if (account == null) return const Err(NotFoundFailure());
    final deletedAt = account.deletedAt;
    if (deletedAt == null || account.purgedAt != null) {
      return const Err(InvalidDataFailure());
    }
    if (restoreBlockerOf(snapshot, account) != null) {
      return const Err(InvalidDataFailure());
    }
    final cards =
        snapshot.accounts
            .where(
              (card) =>
                  card.id != accountId &&
                  card.type == AccountType.debitCard &&
                  card.linkedAccountId == accountId &&
                  card.deletedAt == deletedAt &&
                  // Deleted for good: the Rules refuse to restore it.
                  card.purgedAt == null,
            )
            .toList()
          ..sort(compareAccounts);
    final restored = account.copyWith(deletedAt: null);
    switch (_privatePlan(snapshot, restored, _membershipId, null)) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final plan):
        return await _writeAndPublish(
          _writer,
          [
            _withZone(
              AccountChange.restore(account),
              plan,
              companions: [
                for (final card in cards) AccountChange.restore(card),
              ],
            )!,
          ],
          plan,
          _receiving,
        );
    }
  }
}

/// Moves a live account to the end of a live group of its own scope (the
/// owner only; a private account: its holder).
final class MoveAccountToGroup {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Moves the account.
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String accountId,
    String groupId,
  ) async {
    final Account before;
    switch (_liveAccount(snapshot, accountId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        before = value;
    }
    switch (_liveGroup(snapshot, groupId)) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final group):
        if (!_scopeOf(before).hasGroup(group)) {
          return const Err(InvalidDataFailure());
        }
    }
    if (before.groupId == groupId) return const Ok(null);
    final after = before.copyWith(
      groupId: groupId,
      sortOrder: _nextAccountOrder(snapshot, groupId),
    );
    return await _write(_writer, [
      LedgerOperation(AccountChange.update(before: before, after: after)),
    ]);
  }
}

/// Puts every live account of a scope without a group, hidden ones included,
/// in the default group of its type (the owner only; private accounts: their
/// holder), such as accounts imported
/// before the household had groups. A missing default group is made with
/// the names given to [call]. Accounts already in a group stay.
final class GroupAccountsByType {
  /// Creates the use case writing through [_writer]; [newId] makes the IDs
  /// of new groups (UUID v7 by default) and `membershipId` is the writer's.
  const new(this._writer, {this._newId, this._membershipId});

  final LedgerWriter _writer;
  final String Function()? _newId;
  final String? _membershipId;

  /// Groups the accounts of [scope].
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String Function(AccountType type) names, {
    AccountScope scope = AccountScope.shared,
  }) async {
    final visibility = _visibilityOf(scope, _membershipId);
    if (visibility == null) return const Err(InvalidDataFailure());
    final groups = <AccountType, String>{};
    final nextOrder = <String, int>{};
    final created = <LedgerOperation>[];
    final moved = <LedgerOperation>[];
    for (final account in ungroupedAccounts(snapshot, scope)) {
      var groupId = groups[account.type];
      if (groupId == null) {
        groupId = defaultGroupFor(account.type, snapshot, scope: scope)?.id;
        if (groupId == null) {
          final name = names(account.type);
          if (validateName(name, accountGroupNameMaxLength) != null) {
            return const Err(InvalidDataFailure());
          }
          final group = AccountGroup(
            id: (_newId ?? newId)(),
            name: name.trim(),
            visibility: visibility,
            sortOrder: _nextGroupOrder(snapshot, scope) + created.length,
            defaultForType: account.type,
          );
          created.add(LedgerOperation(AccountGroupChange.create(group)));
          groupId = group.id;
        }
        groups[account.type] = groupId;
      }
      final order = nextOrder[groupId] ?? _nextAccountOrder(snapshot, groupId);
      nextOrder[groupId] = order + 1;
      moved.add(
        LedgerOperation(
          AccountChange.update(
            before: account,
            after: account.copyWith(groupId: groupId, sortOrder: order),
          ),
        ),
      );
    }
    return await _write(_writer, [...created, ...moved]);
  }
}

/// Puts the accounts of one section in a new order (the owner only; private
/// accounts: their holder): numbers them 0 to n − 1 and writes only the ones
/// whose `sortOrder` changes.
///
/// The ordered IDs must be exactly the accounts shown in the section
/// ([sectionKeyOf]; hidden accounts are not part of
/// it): [InvalidDataFailure] otherwise.
final class ReorderAccounts {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Reorders the section.
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String sectionKey,
    List<String> orderedIds, {
    AccountScope scope = AccountScope.shared,
  }) async {
    final inSection = {
      for (final account in snapshot.accounts)
        if (account.deletedAt == null &&
            !account.hidden &&
            scope.has(account) &&
            sectionKeyOf(account, snapshot, scope) == sectionKey)
          account.id: account,
    };
    if (!_sameIds(orderedIds, inSection.keys)) {
      return const Err(InvalidDataFailure());
    }
    return await _write(_writer, [
      for (final (i, id) in orderedIds.indexed)
        if (inSection[id]!.sortOrder != i)
          LedgerOperation(
            AccountChange.update(
              before: inSection[id]!,
              after: inSection[id]!.copyWith(sortOrder: i),
            ),
          ),
    ]);
  }
}

/// Puts the live groups of a scope in a new order (the owner only; private
/// groups: their holder): numbers them 0 to
/// n − 1 and writes only the ones whose `sortOrder` changes. The IDs
/// must be exactly the live groups: [InvalidDataFailure] otherwise.
final class ReorderAccountGroups {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Reorders the groups.
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    List<String> orderedIds, {
    AccountScope scope = AccountScope.shared,
  }) async {
    final live = {
      for (final group in liveGroupsInOrder(snapshot, scope: scope))
        group.id: group,
    };
    if (!_sameIds(orderedIds, live.keys)) {
      return const Err(InvalidDataFailure());
    }
    return await _write(_writer, [
      for (final (i, id) in orderedIds.indexed)
        if (live[id]!.sortOrder != i)
          LedgerOperation(
            AccountGroupChange.update(
              before: live[id]!,
              after: live[id]!.copyWith(sortOrder: i),
            ),
          ),
    ]);
  }
}

/// Gives the writer's private accounts groups of their own (Story 24.19): each
/// shared group that still holds some of them gets a private group of the same
/// name, and the accounts, hidden ones included, move there in the same order.
/// A live private group with that name takes them instead. The shared groups
/// and everybody else's accounts stay as they are; nothing is written when no
/// private account is in a shared group.
final class AdoptPrivateGroups {
  /// Creates the use case writing through [_writer]; [newId] makes the IDs
  /// of new groups (UUID v7 by default) and `membershipId` is the writer's.
  const new(this._writer, {this._newId, this._membershipId});

  final LedgerWriter _writer;
  final String Function()? _newId;
  final String? _membershipId;

  /// Makes the groups. [names] gives another name to the private copy of a
  /// shared group, by ID: renaming a shared group on the private screen only
  /// renames it for the writer.
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot, {
    Map<String, String> names = const {},
  }) async {
    final operations = _operations(snapshot, names);
    if (operations == null) return const Err(InvalidDataFailure());
    return await _write(_writer, operations);
  }

  /// The new groups, then the moved accounts; `null` without a membership or
  /// for a name that is not valid.
  List<LedgerOperation>? _operations(
    LedgerSnapshot snapshot,
    Map<String, String> names,
  ) {
    final visibility = _visibilityOf(AccountScope.private, _membershipId);
    if (visibility == null) return null;
    final own = liveGroupsInOrder(snapshot, scope: AccountScope.private);
    final created = <LedgerOperation>[];
    final moved = <LedgerOperation>[];
    for (final shared in liveGroupsInOrder(
      snapshot,
      scope: AccountScope.shared,
    )) {
      final accounts = [
        for (final account in liveAccountsInOrder(snapshot))
          if (account.visibility is PrivateVisibility &&
              account.groupId == shared.id)
            account,
      ];
      if (accounts.isEmpty) continue;
      final name = (names[shared.id] ?? shared.name).trim();
      if (validateName(name, accountGroupNameMaxLength) != null) return null;
      final existing = own.where((group) => group.name == name).firstOrNull;
      final String groupId;
      final int firstOrder;
      if (existing != null) {
        groupId = existing.id;
        firstOrder = _nextAccountOrder(snapshot, groupId);
      } else {
        final type = shared.defaultForType;
        final group = AccountGroup(
          id: (_newId ?? newId)(),
          name: name,
          visibility: visibility,
          sortOrder:
              _nextGroupOrder(snapshot, AccountScope.private) + created.length,
          defaultForType: own.any((group) => group.defaultForType == type)
              ? null
              : type,
        );
        created.add(LedgerOperation(AccountGroupChange.create(group)));
        groupId = group.id;
        firstOrder = 0;
      }
      for (final (index, account) in accounts.indexed) {
        moved.add(
          LedgerOperation(
            AccountChange.update(
              before: account,
              after: account.copyWith(
                groupId: groupId,
                sortOrder: firstOrder + index,
              ),
            ),
          ),
        );
      }
    }
    return [...created, ...moved];
  }
}

/// Whether [ordered] holds each of [ids] exactly once.
bool _sameIds(List<String> ordered, Iterable<String> ids) {
  final expected = ids.toSet();
  return ordered.length == expected.length &&
      ordered.toSet().length == ordered.length &&
      expected.containsAll(ordered);
}

/// Every account use case of Story 3.4, with delete and restore of
/// Story 3.16 and the private funds of Story 6.1, on one writer.
final class AccountUseCases {
  /// Creates the use cases writing through [writer]; [newId] makes the IDs
  /// of new accounts and groups (UUID v7 by default). [membershipId] is the
  /// writer's membership (private funds), and [receiving] publishes whether
  /// they take private transfers.
  new(
    LedgerWriter writer, {
    String? membershipId,
    PrivateReceivingPublisher? receiving,
    String Function()? newId,
  }) : saveAccount = SaveAccount(
         writer,
         newId: newId,
         membershipId: membershipId,
         receiving: receiving,
       ),
       createGroup = CreateAccountGroup(
         writer,
         newId: newId,
         membershipId: membershipId,
       ),
       adoptGroups = AdoptPrivateGroups(
         writer,
         newId: newId,
         membershipId: membershipId,
       ),
       renameGroup = RenameAccountGroup(writer),
       deleteGroup = DeleteAccountGroup(writer),
       setHidden = SetAccountHidden(
         writer,
         membershipId: membershipId,
         receiving: receiving,
       ),
       moveToGroup = MoveAccountToGroup(writer),
       groupByType = GroupAccountsByType(
         writer,
         newId: newId,
         membershipId: membershipId,
       ),
       reorderAccounts = ReorderAccounts(writer),
       reorderGroups = ReorderAccountGroups(writer),
       deleteAccount = DeleteAccount(
         writer,
         membershipId: membershipId,
         receiving: receiving,
       ),
       restoreAccount = RestoreAccount(
         writer,
         membershipId: membershipId,
         receiving: receiving,
       );

  /// See [SaveAccount].
  final SaveAccount saveAccount;

  /// See [CreateAccountGroup].
  final CreateAccountGroup createGroup;

  /// See [AdoptPrivateGroups].
  final AdoptPrivateGroups adoptGroups;

  /// See [RenameAccountGroup].
  final RenameAccountGroup renameGroup;

  /// See [DeleteAccountGroup].
  final DeleteAccountGroup deleteGroup;

  /// See [SetAccountHidden].
  final SetAccountHidden setHidden;

  /// See [MoveAccountToGroup].
  final MoveAccountToGroup moveToGroup;

  /// Puts the accounts without a group in the group of their type.
  final GroupAccountsByType groupByType;

  /// See [ReorderAccounts].
  final ReorderAccounts reorderAccounts;

  /// See [ReorderAccountGroups].
  final ReorderAccountGroups reorderGroups;

  /// See [DeleteAccount].
  final DeleteAccount deleteAccount;

  /// See [RestoreAccount].
  final RestoreAccount restoreAccount;
}
