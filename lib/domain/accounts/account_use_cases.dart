import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_deletion.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';

/// The longest account name, in characters after trimming.
const int accountNameMaxLength = 50;

/// The longest account group name, in characters after trimming.
const int accountGroupNameMaxLength = 40;

/// The account types the account form offers, in order: the four money
/// account types of Story 3.4, then shared funds (Story 3.5). The other
/// types come with Epic 7.
const List<AccountType> creatableAccountTypes = [
  AccountType.cash,
  AccountType.bank,
  AccountType.debitCard,
  AccountType.eWallet,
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
    this.includeInTotal = true,
    this.hidden = false,
  });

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

  /// Whether the balance counts in the totals. Ignored for a debit card
  /// (always `true`).
  final bool includeInTotal;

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

/// The next `sortOrder` in group [groupId]: after every live account in it,
/// hidden ones included.
int _nextAccountOrder(LedgerSnapshot snapshot, String groupId) => _nextOrder([
  for (final account in snapshot.accounts)
    if (account.deletedAt == null && account.groupId == groupId)
      account.sortOrder,
]);

/// The next `sortOrder` of a group: after every live group.
int _nextGroupOrder(LedgerSnapshot snapshot) => _nextOrder([
  for (final group in snapshot.accountGroups)
    if (group.deletedAt == null) group.sortOrder,
]);

Future<Result<void, Failure>> _write(
  LedgerWriter writer,
  List<LedgerOperation> operations,
) async {
  if (operations.isEmpty) return const Ok(null);
  final result = await writer.write(operations);
  return result.map((_) {});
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

/// Creates or edits a shared money account (S25, FR-7; the owner only).
///
/// - The name is trimmed and 1 to [accountNameMaxLength] characters.
/// - A new account has a type of [creatableAccountTypes] and the main
///   currency; a debit card instead has the currency of its linked account,
///   an initial balance of 0 and counts in the total. An edit keeps the
///   type and the currency.
/// - A debit card needs a linked account: a live shared bank account in the
///   card's currency, not hidden unless it is the one linked now.
/// - [NewDefaultGroup] creates the group (with `defaultForType`) before the
///   account, in the same write, unless a default group of the type exists
///   by now. A new account, or one moved to another group, goes last in it.
///
/// [InvalidDataFailure] for anything not valid, [NotFoundFailure] for an ID
/// the snapshot does not have. Nothing is written on a failure.
final class SaveAccount {
  /// Creates the use case writing through [_writer]; [newId] makes the IDs
  /// of new accounts and groups (UUID v7 by default).
  const new(this._writer, {this._newId});

  final LedgerWriter _writer;
  final String Function()? _newId;

  /// Saves [draft] as a new account ([accountId] `null`) or as the edit of
  /// account [accountId], in a household whose main currency is
  /// [mainCurrency].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required AccountDraft draft,
    required String mainCurrency,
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
      if (before.type != draft.type) return const Err(InvalidDataFailure());
    } else if (!creatableAccountTypes.contains(draft.type)) {
      return const Err(InvalidDataFailure());
    }
    final isCard = draft.type == AccountType.debitCard;

    var currency = before?.currency ?? mainCurrency;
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

    final operations = <LedgerOperation>[];
    final String groupId;
    switch (draft.group) {
      case ExistingGroup(groupId: final id):
        if (_liveGroup(snapshot, id) case Err(:final error)) return Err(error);
        groupId = id;
      case NewDefaultGroup(name: final groupName):
        final existing = defaultGroupFor(draft.type, snapshot);
        if (existing != null) {
          groupId = existing.id;
        } else {
          if (validateName(groupName, accountGroupNameMaxLength) != null) {
            return const Err(InvalidDataFailure());
          }
          final group = AccountGroup(
            id: makeId(),
            name: groupName.trim(),
            sortOrder: _nextGroupOrder(snapshot),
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

    if (before == null) {
      final account = Account(
        id: makeId(),
        name: name,
        type: draft.type,
        initialBalance: initialBalance,
        visibility: const AccountVisibility.shared(),
        groupId: groupId,
        linkedAccountId: linkedId,
        includeInTotal: includeInTotal,
        hidden: draft.hidden,
        sortOrder: sortOrder,
      );
      operations.add(LedgerOperation(AccountChange.create(account)));
    } else {
      final after = before.copyWith(
        name: name,
        initialBalance: initialBalance,
        groupId: groupId,
        linkedAccountId: linkedId,
        includeInTotal: includeInTotal,
        hidden: draft.hidden,
        sortOrder: sortOrder,
      );
      if (after != before) {
        operations.add(
          LedgerOperation(AccountChange.update(before: before, after: after)),
        );
      }
    }
    return await _write(_writer, operations);
  }
}

/// Creates an empty account group with a name, last in the list (the
/// owner only). [InvalidDataFailure] when the name is not 1 to
/// [accountGroupNameMaxLength] characters after trimming.
final class CreateAccountGroup {
  /// Creates the use case writing through [_writer]; [newId] makes the ID
  /// of the group (UUID v7 by default).
  const new(this._writer, {this._newId});

  final LedgerWriter _writer;
  final String Function()? _newId;

  /// Creates the group.
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String name,
  ) async {
    if (validateName(name, accountGroupNameMaxLength) != null) {
      return const Err(InvalidDataFailure());
    }
    final group = AccountGroup(
      id: (_newId ?? newId)(),
      name: name.trim(),
      sortOrder: _nextGroupOrder(snapshot),
    );
    return await _write(_writer, [
      LedgerOperation(AccountGroupChange.create(group)),
    ]);
  }
}

/// Renames a live account group (the owner only). Its
/// `defaultForType` stays, so new accounts of that type still go there.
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

/// Deletes (softly) a live account group (the owner only), only when no
/// live account, hidden ones included, is in it: [InvalidDataFailure]
/// otherwise.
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
    final inUse = snapshot.accounts.any(
      (account) => account.deletedAt == null && account.groupId == groupId,
    );
    if (inUse) return const Err(InvalidDataFailure());
    return await _write(_writer, [
      LedgerOperation(AccountGroupChange.delete(group)),
    ]);
  }
}

/// Hides or shows a live account (the owner only). A hidden
/// account leaves the pickers; its transactions and balance stay.
final class SetAccountHidden {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Sets `hidden` to [hidden].
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String accountId, {
    required bool hidden,
  }) async {
    final Account before;
    switch (_liveAccount(snapshot, accountId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        before = value;
    }
    if (before.hidden == hidden) return const Ok(null);
    return await _write(_writer, [
      LedgerOperation(
        AccountChange.update(
          before: before,
          after: before.copyWith(hidden: hidden),
        ),
      ),
    ]);
  }
}

/// Deletes (softly) a live account (the owner only, Story 3.16), with the
/// live debit cards linked to it when it is a bank account
/// ([deletionGroupOf]): one operation, so one batch and the same
/// `deletedAt`. Nothing is written to its transactions (AD-11):
/// `ledgerVisibility` hides its incomes and expenses until it is restored.
///
/// [NotFoundFailure] for an account the snapshot does not have,
/// [InvalidDataFailure] for one already deleted; nothing is written then.
final class DeleteAccount {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Deletes account [accountId].
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String accountId,
  ) async {
    final Account account;
    switch (_liveAccount(snapshot, accountId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        account = value;
    }
    return await _write(_writer, [
      LedgerOperation(
        AccountChange.delete(account),
        companions: [
          for (final card in deletionGroupOf(snapshot, accountId).skip(1))
            AccountChange.delete(card),
        ],
      ),
    ]);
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
final class RestoreAccount {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Restores account [accountId].
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String accountId,
  ) async {
    final account = snapshot.account(accountId);
    if (account == null) return const Err(NotFoundFailure());
    final deletedAt = account.deletedAt;
    if (deletedAt == null) return const Err(InvalidDataFailure());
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
                  card.deletedAt == deletedAt,
            )
            .toList()
          ..sort(compareAccounts);
    return await _write(_writer, [
      LedgerOperation(
        AccountChange.restore(account),
        companions: [for (final card in cards) AccountChange.restore(card)],
      ),
    ]);
  }
}

/// Moves a live account to the end of a live group
/// (the owner only).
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
    if (_liveGroup(snapshot, groupId) case Err(:final error)) return Err(error);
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

/// Puts the accounts of one section in a new order (the owner only):
/// numbers them 0 to n − 1 and writes only the ones whose `sortOrder`
/// changes.
///
/// The ordered IDs must be exactly the accounts shown in the section
/// (a group ID or [ungroupedSectionKey]; hidden accounts are not part of
/// it): [InvalidDataFailure] otherwise.
final class ReorderAccounts {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Reorders the section.
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String sectionKey,
    List<String> orderedIds,
  ) async {
    final inSection = {
      for (final account in snapshot.accounts)
        if (account.deletedAt == null &&
            !account.hidden &&
            groupKeyOf(account, snapshot) == sectionKey)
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

/// Puts the live groups in a new order (the owner only): numbers them 0 to
/// n − 1 and writes only the ones whose `sortOrder` changes. The IDs
/// must be exactly the live groups: [InvalidDataFailure] otherwise.
final class ReorderAccountGroups {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Reorders the groups.
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    List<String> orderedIds,
  ) async {
    final live = {
      for (final group in snapshot.accountGroups)
        if (group.deletedAt == null) group.id: group,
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

/// Whether [ordered] holds each of [ids] exactly once.
bool _sameIds(List<String> ordered, Iterable<String> ids) {
  final expected = ids.toSet();
  return ordered.length == expected.length &&
      ordered.toSet().length == ordered.length &&
      expected.containsAll(ordered);
}

/// Every account use case of Story 3.4, with delete and restore of
/// Story 3.16, on one writer.
final class AccountUseCases {
  /// Creates the use cases writing through [writer]; [newId] makes the IDs
  /// of new accounts and groups (UUID v7 by default).
  new(LedgerWriter writer, {String Function()? newId})
    : saveAccount = SaveAccount(writer, newId: newId),
      createGroup = CreateAccountGroup(writer, newId: newId),
      renameGroup = RenameAccountGroup(writer),
      deleteGroup = DeleteAccountGroup(writer),
      setHidden = SetAccountHidden(writer),
      moveToGroup = MoveAccountToGroup(writer),
      reorderAccounts = ReorderAccounts(writer),
      reorderGroups = ReorderAccountGroups(writer),
      deleteAccount = DeleteAccount(writer),
      restoreAccount = RestoreAccount(writer);

  /// See [SaveAccount].
  final SaveAccount saveAccount;

  /// See [CreateAccountGroup].
  final CreateAccountGroup createGroup;

  /// See [RenameAccountGroup].
  final RenameAccountGroup renameGroup;

  /// See [DeleteAccountGroup].
  final DeleteAccountGroup deleteGroup;

  /// See [SetAccountHidden].
  final SetAccountHidden setHidden;

  /// See [MoveAccountToGroup].
  final MoveAccountToGroup moveToGroup;

  /// See [ReorderAccounts].
  final ReorderAccounts reorderAccounts;

  /// See [ReorderAccountGroups].
  final ReorderAccountGroups reorderGroups;

  /// See [DeleteAccount].
  final DeleteAccount deleteAccount;

  /// See [RestoreAccount].
  final RestoreAccount restoreAccount;
}
