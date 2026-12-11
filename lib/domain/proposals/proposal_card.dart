// What a card of the "Đề xuất từ AI" box (S42) shows for a proposal, worked
// out from the proposal and the ledger: pure, never stored (Story 14.4).

import 'package:meta/meta.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';

/// The prefix of the alias of another member's private fund in a card.
const String privateFundAliasPrefix = 'pf:';

/// The fields of a transaction a proposal sets, as the card shows and edits
/// them. [amount] is in the minor unit of [currency]; [occurredTime] is
/// `HH:MM` (local), or `null` for the time of the confirmation.
@immutable
final class ProposalValues {
  /// Creates the values.
  const new({
    required this.kind,
    required this.amount,
    required this.currency,
    required this.accountId,
    required this.occurredOn,
    this.toAccountId,
    this.categoryId,
    this.occurredTime,
    this.note = '',
  });

  /// Income, expense or transfer.
  final TransactionKind kind;

  /// The amount in the minor unit of [currency].
  final int amount;

  /// The ISO 4217 code, the currency of the account.
  final String currency;

  /// The account, or the source of a transfer.
  final String accountId;

  /// The destination of a transfer, `null` otherwise.
  final String? toAccountId;

  /// The category of an income or expense, `null` for a transfer.
  final String? categoryId;

  /// The calendar day.
  final CalendarDay occurredOn;

  /// The time of day as `HH:MM`, or `null`.
  final String? occurredTime;

  /// The note.
  final String note;

  /// The amount as [Money].
  Money get money => Money(amount, currency);

  /// These values with the given fields replaced; [clearTime] drops the time.
  ProposalValues copyWith({
    int? amount,
    String? currency,
    String? accountId,
    String? toAccountId,
    String? categoryId,
    CalendarDay? occurredOn,
    String? occurredTime,
    bool clearTime = false,
    String? note,
  }) => ProposalValues(
    kind: kind,
    amount: amount ?? this.amount,
    currency: currency ?? this.currency,
    accountId: accountId ?? this.accountId,
    toAccountId: toAccountId ?? this.toAccountId,
    categoryId: categoryId ?? this.categoryId,
    occurredOn: occurredOn ?? this.occurredOn,
    occurredTime: clearTime ? null : (occurredTime ?? this.occurredTime),
    note: note ?? this.note,
  );

  @override
  bool operator ==(Object other) =>
      other is ProposalValues &&
      other.kind == kind &&
      other.amount == amount &&
      other.currency == currency &&
      other.accountId == accountId &&
      other.toAccountId == toAccountId &&
      other.categoryId == categoryId &&
      other.occurredOn == occurredOn &&
      other.occurredTime == occurredTime &&
      other.note == note;

  @override
  int get hashCode => Object.hash(
    kind,
    amount,
    currency,
    accountId,
    toAccountId,
    categoryId,
    occurredOn,
    occurredTime,
    note,
  );

  // User data (amount, note): kept out of logs.
  @override
  String toString() => 'ProposalValues(${kind.wireName})';
}

/// A field of a transaction a proposal changes.
enum ProposalField {
  /// The amount.
  amount,

  /// The account, or the source of a transfer.
  account,

  /// The destination of a transfer.
  destination,

  /// The category.
  category,

  /// The day and time.
  date,

  /// The note.
  note,
}

/// One field of an edit proposal: its value now and as proposed.
@immutable
final class ProposalChange {
  /// Creates a change.
  const new(this.field, this.before, this.after);

  /// The field.
  final ProposalField field;

  /// The values of the transaction now.
  final ProposalValues before;

  /// The values as proposed (as edited on the card).
  final ProposalValues after;
}

/// Why a card only offers "Bỏ".
enum ProposalBlock {
  /// The transaction of an edit or delete is gone (deleted or missing).
  targetGone,

  /// The member may not record, or may not change that transaction.
  noPermission,

  /// An account the proposal names is missing, deleted or not usable.
  accountGone,

  /// The category the proposal names is missing, deleted or of the other
  /// kind.
  categoryGone,

  /// The proposal does not hold what its action needs.
  invalid,
}

/// The card of a proposal against a ledger.
@immutable
final class ProposalCard {
  /// Creates a card.
  const new({
    required this.proposal,
    this.block,
    this.changedSince = false,
    this.current,
    this.values,
  });

  /// The proposal.
  final AiProposal proposal;

  /// Why only "Bỏ" is offered, or `null` when it can be confirmed.
  final ProposalBlock? block;

  /// Whether the target was edited after the proposal was made (its
  /// `edited_at` differs from `base_edited_at`): the card warns, and the
  /// member must review it before confirming.
  final bool changedSince;

  /// The target as it is now (an edit or delete), `null` for a new one.
  final ProposalValues? current;

  /// The values the proposal sets: all of them for a new transaction, the
  /// target with the changes for an edit, `null` for a delete or when the
  /// proposal cannot be read.
  final ProposalValues? values;

  /// Whether the card can be confirmed at all.
  bool get canConfirm => block == null;

  /// Whether "Xác nhận tất cả" applies to it: it can be confirmed and has no
  /// warning.
  bool get appliesInBulk => canConfirm && !changedSince;
}

/// The fields that differ between [before] and [after].
List<ProposalChange> proposalChanges(
  ProposalValues before,
  ProposalValues after,
) => [
  if (before.amount != after.amount)
    ProposalChange(ProposalField.amount, before, after),
  if (before.accountId != after.accountId)
    ProposalChange(ProposalField.account, before, after),
  if (before.toAccountId != after.toAccountId)
    ProposalChange(ProposalField.destination, before, after),
  if (before.categoryId != after.categoryId)
    ProposalChange(ProposalField.category, before, after),
  if (before.occurredOn != after.occurredOn ||
      before.occurredTime != after.occurredTime)
    ProposalChange(ProposalField.date, before, after),
  if (before.note != after.note)
    ProposalChange(ProposalField.note, before, after),
];

/// The id of a side as the card holds it: the account ID, or the `pf:` alias
/// of another member's private fund.
String sideIdOf(AccountRef side) => switch (side) {
  Owned(:final accountId) => accountId,
  PrivateFundOf(:final membershipId) => '$privateFundAliasPrefix$membershipId',
};

String _two(int value) => value.toString().padLeft(2, '0');

/// The values of the stored transaction [tx], its time in local time.
ProposalValues valuesOfTransaction(Transaction tx) {
  final local = tx.occurredAt.toLocal();
  final time = '${_two(local.hour)}:${_two(local.minute)}';
  return switch (tx) {
    Income(:final account, :final categoryId) ||
    Expense(:final account, :final categoryId) => ProposalValues(
      kind: tx.kind,
      amount: tx.amount.minor,
      currency: tx.amount.currency,
      accountId: sideIdOf(account),
      categoryId: categoryId,
      occurredOn: tx.occurredOn,
      occurredTime: time,
      note: tx.note,
    ),
    Transfer(:final from, :final to) => ProposalValues(
      kind: tx.kind,
      amount: tx.amount.minor,
      currency: tx.amount.currency,
      accountId: sideIdOf(from),
      toAccountId: sideIdOf(to),
      occurredOn: tx.occurredOn,
      occurredTime: time,
      note: tx.note,
    ),
  };
}

String? _string(Map<String, Object?> payload, String key) {
  final value = payload[key];
  return value is String ? value : null;
}

String? _validTime(String? time) =>
    time != null && RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(time)
    ? time
    : null;

/// The values of a new-transaction proposal, or `null` when its payload
/// lacks what a transaction needs.
ProposalValues? _createValues(Map<String, Object?> payload) {
  final kindName = _string(payload, 'kind');
  TransactionKind? kind;
  for (final candidate in TransactionKind.values) {
    if (candidate.wireName == kindName) kind = candidate;
  }
  final amount = payload['amount'];
  final account = _string(payload, 'account_id');
  final currency = _string(payload, 'currency');
  final day = CalendarDay.tryParse(_string(payload, 'occurred_on') ?? '');
  if (kind == null ||
      amount is! int ||
      account == null ||
      currency == null ||
      day == null) {
    return null;
  }
  return ProposalValues(
    kind: kind,
    amount: amount,
    currency: currency,
    accountId: account,
    toAccountId: _string(payload, 'to_account_id'),
    categoryId: _string(payload, 'category_id'),
    occurredOn: day,
    occurredTime: _validTime(_string(payload, 'occurred_time')),
    note: _string(payload, 'note') ?? '',
  );
}

/// [current] with the keys the edit [payload] holds applied; `null` when a
/// key holds a value of the wrong type.
ProposalValues? _editValues(
  ProposalValues current,
  Map<String, Object?> payload,
) {
  var values = current;
  if (payload.containsKey('amount')) {
    final amount = payload['amount'];
    if (amount is! int) return null;
    values = values.copyWith(amount: amount);
  }
  if (payload.containsKey('account_id')) {
    final account = _string(payload, 'account_id');
    if (account == null) return null;
    values = values.copyWith(
      accountId: account,
      currency: _string(payload, 'currency') ?? current.currency,
    );
  }
  if (payload.containsKey('to_account_id')) {
    final to = _string(payload, 'to_account_id');
    if (to == null) return null;
    values = values.copyWith(toAccountId: to);
  }
  if (payload.containsKey('category_id')) {
    final category = _string(payload, 'category_id');
    if (category == null) return null;
    values = values.copyWith(categoryId: category);
  }
  if (payload.containsKey('occurred_on')) {
    final day = CalendarDay.tryParse(_string(payload, 'occurred_on') ?? '');
    if (day == null) return null;
    values = values.copyWith(occurredOn: day);
  }
  if (payload.containsKey('occurred_time')) {
    final time = _validTime(_string(payload, 'occurred_time'));
    values = time == null
        ? values.copyWith(clearTime: true)
        : values.copyWith(occurredTime: time);
  }
  if (payload.containsKey('note')) {
    values = values.copyWith(note: _string(payload, 'note') ?? '');
  }
  return values;
}

/// The card of [proposal] against [snapshot] for the member [uid], who may
/// record transactions when [canRecord].
///
/// A card has [ProposalCard.block] when it can only be dismissed: the member
/// may not record or change the target, the target is gone, or an account or
/// category the proposal names is gone. For an edit or delete whose target
/// was edited since ([AiProposal.baseEditedAt] differs from its `edited_at`),
/// [ProposalCard.changedSince] is set.
ProposalCard buildProposalCard(
  AiProposal proposal,
  LedgerSnapshot snapshot, {
  required String uid,
  required bool canRecord,
}) {
  ProposalCard blocked(ProposalBlock block, {ProposalValues? current}) =>
      ProposalCard(proposal: proposal, block: block, current: current);
  if (!canRecord) return blocked(ProposalBlock.noPermission);
  switch (proposal.action) {
    case ProposalAction.create:
      final values = _createValues(proposal.payload);
      if (values == null) return blocked(ProposalBlock.invalid);
      return ProposalCard(
        proposal: proposal,
        block: referenceBlock(snapshot, values),
        values: values,
      );
    case ProposalAction.edit || ProposalAction.delete:
      final targetId = proposal.targetId;
      final target = targetId == null ? null : snapshot.transaction(targetId);
      if (target == null || target.deletedAt != null) {
        return blocked(ProposalBlock.targetGone);
      }
      final current = valuesOfTransaction(target);
      if (!canChangeTransaction(target, uid) ||
          target.origin == TransactionOrigin.adjustment ||
          target.origin == TransactionOrigin.fee) {
        return blocked(ProposalBlock.noPermission, current: current);
      }
      final base = proposal.baseEditedAt;
      final changed = base != null && !target.editedAt.isAtSameMomentAs(base);
      if (proposal.action == ProposalAction.delete) {
        return ProposalCard(
          proposal: proposal,
          changedSince: changed,
          current: current,
        );
      }
      final values = _editValues(current, proposal.payload);
      if (values == null) {
        return blocked(ProposalBlock.invalid, current: current);
      }
      return ProposalCard(
        proposal: proposal,
        block: referenceBlock(snapshot, values, current: current),
        changedSince: changed,
        current: current,
        values: values,
      );
  }
}

/// Why [values] cannot be written against [snapshot], or `null`: an account
/// or category is missing, deleted or of the wrong kind. With [current] (an
/// edit), only what changed from it is checked: the target keeps what it
/// has now.
ProposalBlock? referenceBlock(
  LedgerSnapshot snapshot,
  ProposalValues values, {
  ProposalValues? current,
}) {
  if (values.accountId != current?.accountId &&
      pickableAccount(snapshot, values.accountId) == null) {
    return ProposalBlock.accountGone;
  }
  if (values.kind == TransactionKind.transfer) {
    final to = values.toAccountId;
    if (to == null) return ProposalBlock.invalid;
    if (to != current?.toAccountId && pickableAccount(snapshot, to) == null) {
      return ProposalBlock.accountGone;
    }
    return null;
  }
  final category = values.categoryId;
  if (category == null) return ProposalBlock.invalid;
  if (category != current?.categoryId &&
      !isPickableCategory(snapshot, category, values.kind)) {
    return ProposalBlock.categoryGone;
  }
  return null;
}
