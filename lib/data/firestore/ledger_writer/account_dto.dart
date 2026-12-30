import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';

/// Field names of an `accounts` document.
abstract final class AccountFields {
  /// `name`: see [AccountDto.name].
  static const String name = 'name';

  /// `type`: see [AccountDto.type].
  static const String type = 'type';

  /// `initial_balance`: see [AccountDto.initialBalance].
  static const String initialBalance = 'initial_balance';

  /// `currency`: see [AccountDto.currency].
  static const String currency = 'currency';

  /// `group_id`: see [AccountDto.groupId].
  static const String groupId = 'group_id';

  /// `linked_account_id`: see [AccountDto.linkedAccountId].
  static const String linkedAccountId = 'linked_account_id';

  /// `paying_account_id`: see [AccountDto.payingAccountId].
  static const String payingAccountId = 'paying_account_id';

  /// `statement_day`: see [AccountDto.statementDay].
  static const String statementDay = 'statement_day';

  /// `due_day`: see [AccountDto.dueDay].
  static const String dueDay = 'due_day';

  /// `include_in_total`: see [AccountDto.includeInTotal].
  static const String includeInTotal = 'include_in_total';

  /// `transfer_as_expense`: see [AccountDto.transferAsExpense].
  static const String transferAsExpense = 'transfer_as_expense';

  /// `initial_fx_to_main`: see [AccountDto.initialFxToMain].
  static const String initialFxToMain = 'initial_fx_to_main';

  /// `hidden`: see [AccountDto.hidden].
  static const String hidden = 'hidden';

  /// `sort_order`: see [AccountDto.sortOrder].
  static const String sortOrder = 'sort_order';

  /// `purged_at`: see [AccountDto.purgedAt].
  static const String purgedAt = 'purged_at';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    name,
    type,
    initialBalance,
    currency,
    groupId,
    linkedAccountId,
    payingAccountId,
    statementDay,
    dueDay,
    includeInTotal,
    transferAsExpense,
    initialFxToMain,
    hidden,
    sortOrder,
    purgedAt,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `accounts` collection, in the shared book and in a
/// private zone (AD-20).
///
/// Who sees the account is not stored: it follows from the path. The
/// entity has no creator, so [createdBy] and [createdAt] are set only when
/// the writer creates the document, and left out of the map otherwise.
/// Unknown fields read from a document stay in [extra] and are written
/// back as they are.
@immutable
final class AccountDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.name,
    required this.type,
    required this.initialBalance,
    required this.currency,
    required this.includeInTotal,
    required this.hidden,
    required this.stamp,
    this.sortOrder = 0,
    this.transferAsExpense = false,
    this.groupId,
    this.linkedAccountId,
    this.payingAccountId,
    this.statementDay,
    this.dueDay,
    this.initialFxToMain,
    this.deletedAt,
    this.purgedAt,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [account] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromAccount(
    Account account, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => AccountDto(
    id: account.id,
    name: account.name,
    type: account.type,
    initialBalance: account.initialBalance.minor,
    currency: account.currency,
    groupId: account.groupId,
    linkedAccountId: account.linkedAccountId,
    payingAccountId: account.payingAccountId,
    statementDay: account.statementDay,
    dueDay: account.dueDay,
    includeInTotal: account.includeInTotal,
    transferAsExpense: account.transferAsExpense,
    initialFxToMain: account.initialFxToMain,
    hidden: account.hidden,
    sortOrder: account.sortOrder,
    deletedAt: account.deletedAt?.toUtc(),
    purgedAt: account.purgedAt?.toUtc(),
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
    stamp: stamp,
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type. Moments must already be
  /// `DateTime`. A missing `sort_order` (written before Story 3.4) reads
  /// as 0.
  static Result<AccountDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final type = AccountType.fromWire(map[AccountFields.type]);
    final reader = FieldReader(map);
    final dto = AccountDto(
      id: reader.string(LedgerFields.id),
      name: reader.string(AccountFields.name),
      type: type ?? AccountType.cash,
      initialBalance: reader.integer(AccountFields.initialBalance),
      currency: reader.string(AccountFields.currency),
      groupId: reader.optionalString(AccountFields.groupId),
      linkedAccountId: reader.optionalString(AccountFields.linkedAccountId),
      payingAccountId: reader.optionalString(AccountFields.payingAccountId),
      statementDay: reader.optionalInteger(AccountFields.statementDay),
      dueDay: reader.optionalInteger(AccountFields.dueDay),
      includeInTotal: reader.boolean(AccountFields.includeInTotal),
      transferAsExpense:
          reader.optionalBoolean(AccountFields.transferAsExpense) ?? false,
      initialFxToMain: reader.optionalString(AccountFields.initialFxToMain),
      hidden: reader.boolean(AccountFields.hidden),
      sortOrder: reader.optionalInteger(AccountFields.sortOrder) ?? 0,
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
      purgedAt: reader.optionalTime(AccountFields.purgedAt),
      createdBy: reader.optionalString(LedgerFields.createdBy),
      createdAt: reader.optionalTime(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(AccountFields.all),
    );
    final valid = reader.ok && stamp.isOk && type != null;
    return valid ? Ok(dto) : const Err(InvalidDataFailure());
  }

  static final WriteStamp _emptyStamp = WriteStamp(
    writeOp: WriteOp.create,
    writeId: '',
    editedAt: DateTime.utc(1970),
    updatedBy: '',
  );

  /// The document ID.
  final String id;

  /// The name.
  final String name;

  /// The type.
  final AccountType type;

  /// The balance before any transaction, in minor units of [currency].
  final int initialBalance;

  /// The ISO 4217 code of the account.
  final String currency;

  /// The account group, or `null`.
  final String? groupId;

  /// The bank account of a debit card, or `null`.
  final String? linkedAccountId;

  /// The paying account of a credit card, or `null`.
  final String? payingAccountId;

  /// The statement day of a credit card, or `null`.
  final int? statementDay;

  /// The due day of a credit card, or `null`.
  final int? dueDay;

  /// Whether the balance counts in the total assets.
  final bool includeInTotal;

  /// Whether a transfer into the account counts as an expense. A missing
  /// field (written before Story 7.7) reads as `false`.
  final bool transferAsExpense;

  /// The rate to the main currency when the account was created, for an
  /// account in a secondary currency (Story 7.8); `null` otherwise, and
  /// for a document written before Story 7.8.
  final String? initialFxToMain;

  /// Whether the account is hidden from the pickers.
  final bool hidden;

  /// The place of the account in its group.
  final int sortOrder;

  /// When the account was soft-deleted, or `null`.
  final DateTime? deletedAt;

  /// When `purgeAccount` deleted the account for good, or `null`. Only the
  /// Command writes it.
  final DateTime? purgedAt;

  /// The uid of the creator, when known.
  final String? createdBy;

  /// When the account was created, when known.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document. `created_by` and `created_at` are left out when
  /// unknown, so a merge keeps the stored ones.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    AccountFields.name: name,
    AccountFields.type: type.wireName,
    AccountFields.initialBalance: initialBalance,
    AccountFields.currency: currency,
    AccountFields.groupId: groupId,
    AccountFields.linkedAccountId: linkedAccountId,
    AccountFields.payingAccountId: payingAccountId,
    AccountFields.statementDay: statementDay,
    AccountFields.dueDay: dueDay,
    AccountFields.includeInTotal: includeInTotal,
    AccountFields.transferAsExpense: transferAsExpense,
    AccountFields.initialFxToMain: initialFxToMain,
    AccountFields.hidden: hidden,
    AccountFields.sortOrder: sortOrder,
    LedgerFields.deletedAt: deletedAt?.toUtc(),
    AccountFields.purgedAt: ?purgedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The account this document stores. Who sees it follows from where it
  /// is stored, so the reader passes [visibility] (AD-4).
  Account toAccount(AccountVisibility visibility) => Account(
    id: id,
    name: name,
    type: type,
    initialBalance: Money(initialBalance, currency),
    visibility: visibility,
    groupId: groupId,
    linkedAccountId: linkedAccountId,
    payingAccountId: payingAccountId,
    statementDay: statementDay,
    dueDay: dueDay,
    includeInTotal: includeInTotal,
    transferAsExpense: transferAsExpense,
    initialFxToMain: initialFxToMain,
    hidden: hidden,
    sortOrder: sortOrder,
    deletedAt: deletedAt,
    purgedAt: purgedAt,
  );
}
