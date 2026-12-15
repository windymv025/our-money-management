import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// Field names of a `transactions` document.
abstract final class TransactionFields {
  /// `kind`: see [TransactionDto.kind].
  static const String kind = 'kind';

  /// `amount`: see [TransactionDto.amount].
  static const String amount = 'amount';

  /// `currency`: see [TransactionDto.currency].
  static const String currency = 'currency';

  /// `occurred_on`: see [TransactionDto.occurredOn].
  static const String occurredOn = 'occurred_on';

  /// `occurred_at`: see [TransactionDto.occurredAt].
  static const String occurredAt = 'occurred_at';

  /// `account_id`: see [TransactionDto.accountId].
  static const String accountId = 'account_id';

  /// `to_account_id`: see [TransactionDto.toAccountId].
  static const String toAccountId = 'to_account_id';

  /// `category_id`: see [TransactionDto.categoryId].
  static const String categoryId = 'category_id';

  /// `note`: see [TransactionDto.note].
  static const String note = 'note';

  /// `tags`: see [TransactionDto.tags].
  static const String tags = 'tags';

  /// `origin`: see [TransactionDto.origin].
  static const String origin = 'origin';

  /// `fx_to_main`: see [TransactionDto.fxToMain].
  static const String fxToMain = 'fx_to_main';

  /// `fee_of`: see [TransactionDto.feeOf].
  static const String feeOf = 'fee_of';

  /// `to_amount`: see [TransactionDto.toAmount].
  static const String toAmount = 'to_amount';

  /// `to_currency`: see [TransactionDto.toCurrency].
  static const String toCurrency = 'to_currency';

  /// `to_fx_to_main`: see [TransactionDto.toFxToMain].
  static const String toFxToMain = 'to_fx_to_main';

  /// `rule_id`: see [TransactionDto.ruleId].
  static const String ruleId = 'rule_id';

  /// `rule_version`: see [TransactionDto.ruleVersion].
  static const String ruleVersion = 'rule_version';

  /// `generated_by`: see [TransactionDto.generatedBy].
  static const String generatedBy = 'generated_by';

  /// `import_batch_id`: see [TransactionDto.importBatchId].
  static const String importBatchId = 'import_batch_id';

  /// `proposal_id`: see [TransactionDto.proposalId].
  static const String proposalId = 'proposal_id';

  /// `event_id`: see [TransactionDto.eventId].
  static const String eventId = 'event_id';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    kind,
    amount,
    currency,
    occurredOn,
    occurredAt,
    accountId,
    toAccountId,
    categoryId,
    note,
    tags,
    origin,
    fxToMain,
    feeOf,
    toAmount,
    toCurrency,
    toFxToMain,
    ruleId,
    ruleVersion,
    generatedBy,
    importBatchId,
    proposalId,
    eventId,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `transactions` collection, in the shared book and in
/// a private zone (AD-20).
///
/// [accountId] and [toAccountId] are stored values: a real account ID or
/// the alias `pf:{membership_id}` (AD-4). [accountId] is the account of an
/// income or expense, and the source of a transfer. Fields a kind does not
/// use are `null`. Unknown fields read from a document stay in [extra] and
/// are written back as they are.
@immutable
final class TransactionDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.kind,
    required this.amount,
    required this.currency,
    required this.occurredOn,
    required this.occurredAt,
    required this.accountId,
    required this.note,
    required this.tags,
    required this.origin,
    required this.createdBy,
    required this.createdAt,
    required this.stamp,
    this.toAccountId,
    this.categoryId,
    this.fxToMain,
    this.feeOf,
    this.toAmount,
    this.toCurrency,
    this.toFxToMain,
    this.ruleId,
    this.ruleVersion,
    this.generatedBy,
    this.importBatchId,
    this.proposalId,
    this.eventId,
    this.deletedAt,
    this.extra = const {},
  });

  /// The DTO of [transaction] with the stored account values [accountId]
  /// and [toAccountId] (already aliased) and the protocol [stamp].
  factory fromTransaction(
    Transaction transaction, {
    required String accountId,
    required String? toAccountId,
    required WriteStamp stamp,
  }) => TransactionDto(
    id: transaction.id,
    kind: transaction.kind,
    amount: transaction.amount.minor,
    currency: transaction.amount.currency,
    occurredOn: transaction.occurredOn,
    occurredAt: transaction.occurredAt.toUtc(),
    accountId: accountId,
    toAccountId: toAccountId,
    categoryId: switch (transaction) {
      Income(:final categoryId) || Expense(:final categoryId) => categoryId,
      Transfer() => null,
    },
    note: transaction.note,
    tags: transaction.tags,
    origin: transaction.origin,
    fxToMain: transaction.fxToMain,
    feeOf: switch (transaction) {
      Expense(:final feeOf) => feeOf,
      _ => null,
    },
    toAmount: switch (transaction) {
      Transfer(:final toAmount?) => toAmount.minor,
      _ => null,
    },
    toCurrency: switch (transaction) {
      Transfer(:final toAmount?) => toAmount.currency,
      _ => null,
    },
    toFxToMain: switch (transaction) {
      Transfer(:final toFxToMain) => toFxToMain,
      _ => null,
    },
    ruleId: transaction.ruleId,
    ruleVersion: transaction.ruleVersion,
    generatedBy: transaction.generatedBy,
    importBatchId: transaction.importBatchId,
    proposalId: transaction.proposalId,
    eventId: switch (transaction) {
      Income(:final eventId) || Expense(:final eventId) => eventId,
      Transfer() => null,
    },
    deletedAt: transaction.deletedAt?.toUtc(),
    createdBy: transaction.createdBy,
    createdAt: transaction.createdAt.toUtc(),
    stamp: stamp,
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type. Moments must already be
  /// `DateTime`.
  static Result<TransactionDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final kind = TransactionKind.fromWire(map[TransactionFields.kind]);
    final origin = TransactionOrigin.fromWire(map[TransactionFields.origin]);
    final reader = FieldReader(map);
    final occurredOn = CalendarDay.tryParse(
      reader.string(TransactionFields.occurredOn),
    );
    final dto = TransactionDto(
      id: reader.string(LedgerFields.id),
      kind: kind ?? TransactionKind.income,
      amount: reader.integer(TransactionFields.amount),
      currency: reader.string(TransactionFields.currency),
      occurredOn: occurredOn ?? CalendarDay(1970, 1, 1),
      occurredAt: reader.time(TransactionFields.occurredAt),
      accountId: reader.string(TransactionFields.accountId),
      toAccountId: reader.optionalString(TransactionFields.toAccountId),
      categoryId: reader.optionalString(TransactionFields.categoryId),
      note: reader.string(TransactionFields.note),
      tags: reader.strings(TransactionFields.tags),
      origin: origin ?? TransactionOrigin.normal,
      fxToMain: reader.optionalString(TransactionFields.fxToMain),
      feeOf: reader.optionalString(TransactionFields.feeOf),
      toAmount: reader.optionalInteger(TransactionFields.toAmount),
      toCurrency: reader.optionalString(TransactionFields.toCurrency),
      toFxToMain: reader.optionalString(TransactionFields.toFxToMain),
      ruleId: reader.optionalString(TransactionFields.ruleId),
      ruleVersion: reader.optionalInteger(TransactionFields.ruleVersion),
      generatedBy: reader.optionalString(TransactionFields.generatedBy),
      importBatchId: reader.optionalString(TransactionFields.importBatchId),
      proposalId: reader.optionalString(TransactionFields.proposalId),
      eventId: reader.optionalString(TransactionFields.eventId),
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
      createdBy: reader.string(LedgerFields.createdBy),
      createdAt: reader.time(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(TransactionFields.all),
    );
    final valid =
        reader.ok &&
        stamp.isOk &&
        kind != null &&
        origin != null &&
        occurredOn != null;
    return valid ? Ok(dto) : const Err(InvalidDataFailure());
  }

  /// Reads the content of a transaction ([content]) without its protocol
  /// fields, as an edit history entry keeps it in `before` / `after`: the
  /// protocol fields come from [stamp]. Returns [InvalidDataFailure] as
  /// [fromMap] does.
  static Result<TransactionDto, Failure> fromContent(
    Map<String, Object?> content,
    WriteStamp stamp,
  ) => fromMap({...content, ...stamp.toMap()});

  static final WriteStamp _emptyStamp = WriteStamp(
    writeOp: WriteOp.create,
    writeId: '',
    editedAt: DateTime.utc(1970),
    updatedBy: '',
  );

  /// The document ID.
  final String id;

  /// `income`, `expense` or `transfer`; never changes.
  final TransactionKind kind;

  /// The amount in minor units of [currency].
  final int amount;

  /// The ISO 4217 code of [amount].
  final String currency;

  /// The calendar day, stored as `YYYY-MM-DD` (AD-9).
  final CalendarDay occurredOn;

  /// UTC; only for sorting (AD-9).
  final DateTime occurredAt;

  /// The account of an income or expense, the source of a transfer: an
  /// account ID or a `pf:` alias.
  final String accountId;

  /// The destination of a transfer, `null` otherwise.
  final String? toAccountId;

  /// The category of an income or expense, `null` for a transfer.
  final String? categoryId;

  /// The note, empty when there is none.
  final String note;

  /// The tags.
  final List<String> tags;

  /// Where the transaction comes from.
  final TransactionOrigin origin;

  /// The rate to the main currency (AD-10), or `null`.
  final String? fxToMain;

  /// The transfer this fee expense belongs to, or `null`.
  final String? feeOf;

  /// The amount the destination of a transfer receives in another currency,
  /// in minor units of [toCurrency], or `null`.
  final int? toAmount;

  /// The ISO 4217 code of [toAmount], or `null`.
  final String? toCurrency;

  /// The rate of [toAmount] to the main currency, or `null`.
  final String? toFxToMain;

  /// The recurring rule this transaction was generated from, or `null`.
  final String? ruleId;

  /// The version of that rule when it was generated, or `null`.
  final int? ruleVersion;

  /// The uid of the user on the device that generated it, or `null`.
  final String? generatedBy;

  /// The import this transaction came from (Story 9.1), or `null`.
  final String? importBatchId;

  /// The AI proposal this transaction was made from (Story 14.4), or `null`.
  final String? proposalId;

  /// The event (Đám tiệc) this income or expense belongs to (Story 15.1), or
  /// `null`; never set on a transfer or a fee.
  final String? eventId;

  /// When the transaction was soft-deleted, or `null`.
  final DateTime? deletedAt;

  /// The uid of the creator; never changes.
  final String createdBy;

  /// When the transaction was created; never changes.
  final DateTime createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The content of the transaction: every field except the protocol
  /// fields. A history entry keeps it as `before` / `after`.
  Map<String, Object?> content() => {
    ...extra,
    LedgerFields.id: id,
    TransactionFields.kind: kind.wireName,
    TransactionFields.amount: amount,
    TransactionFields.currency: currency,
    TransactionFields.occurredOn: occurredOn.iso,
    TransactionFields.occurredAt: occurredAt.toUtc(),
    TransactionFields.accountId: accountId,
    TransactionFields.toAccountId: toAccountId,
    TransactionFields.categoryId: categoryId,
    TransactionFields.note: note,
    TransactionFields.tags: List<String>.of(tags),
    TransactionFields.origin: origin.wireName,
    TransactionFields.fxToMain: fxToMain,
    TransactionFields.feeOf: feeOf,
    TransactionFields.toAmount: toAmount,
    TransactionFields.toCurrency: toCurrency,
    TransactionFields.toFxToMain: toFxToMain,
    TransactionFields.ruleId: ruleId,
    TransactionFields.ruleVersion: ruleVersion,
    TransactionFields.generatedBy: generatedBy,
    TransactionFields.importBatchId: importBatchId,
    TransactionFields.proposalId: proposalId,
    TransactionFields.eventId: eventId,
    LedgerFields.deletedAt: deletedAt?.toUtc(),
    LedgerFields.createdBy: createdBy,
    LedgerFields.createdAt: createdAt.toUtc(),
  };

  /// The whole document: [content] and the protocol fields.
  Map<String, Object?> toMap() => {...content(), ...stamp.toMap()};

  /// The transaction this document stores, its sides read through
  /// [resolve] (the stored `account_id` / `to_account_id`, a real ID or a
  /// `pf:` alias, to an [AccountRef]; AD-4).
  ///
  /// Returns [InvalidDataFailure] when the kind lacks a field it needs: a
  /// category for income and expense, a destination for a transfer.
  Result<Transaction, Failure> toTransaction(
    AccountRef Function(String stored) resolve,
  ) {
    final money = Money(amount, currency);
    final category = categoryId;
    switch (kind) {
      case TransactionKind.income:
        if (category == null) return const Err(InvalidDataFailure());
        return Ok(
          Transaction.income(
            id: id,
            amount: money,
            occurredOn: occurredOn,
            occurredAt: occurredAt,
            account: resolve(accountId),
            categoryId: category,
            createdBy: createdBy,
            createdAt: createdAt,
            updatedBy: stamp.updatedBy,
            editedAt: stamp.editedAt,
            note: note,
            tags: tags,
            origin: origin,
            fxToMain: fxToMain,
            ruleId: ruleId,
            ruleVersion: ruleVersion,
            generatedBy: generatedBy,
            importBatchId: importBatchId,
            proposalId: proposalId,
            eventId: eventId,
            deletedAt: deletedAt,
          ),
        );
      case TransactionKind.expense:
        if (category == null) return const Err(InvalidDataFailure());
        return Ok(
          Transaction.expense(
            id: id,
            amount: money,
            occurredOn: occurredOn,
            occurredAt: occurredAt,
            account: resolve(accountId),
            categoryId: category,
            createdBy: createdBy,
            createdAt: createdAt,
            updatedBy: stamp.updatedBy,
            editedAt: stamp.editedAt,
            note: note,
            tags: tags,
            origin: origin,
            fxToMain: fxToMain,
            feeOf: feeOf,
            ruleId: ruleId,
            ruleVersion: ruleVersion,
            generatedBy: generatedBy,
            importBatchId: importBatchId,
            proposalId: proposalId,
            eventId: eventId,
            deletedAt: deletedAt,
          ),
        );
      case TransactionKind.transfer:
        final destination = toAccountId;
        if (destination == null) return const Err(InvalidDataFailure());
        final received = toAmount;
        final receivedCurrency = toCurrency;
        return Ok(
          Transaction.transfer(
            id: id,
            amount: money,
            occurredOn: occurredOn,
            occurredAt: occurredAt,
            from: resolve(accountId),
            to: resolve(destination),
            createdBy: createdBy,
            createdAt: createdAt,
            updatedBy: stamp.updatedBy,
            editedAt: stamp.editedAt,
            note: note,
            tags: tags,
            origin: origin,
            fxToMain: fxToMain,
            toAmount: received != null && receivedCurrency != null
                ? Money(received, receivedCurrency)
                : null,
            toFxToMain: toFxToMain,
            ruleId: ruleId,
            ruleVersion: ruleVersion,
            generatedBy: generatedBy,
            importBatchId: importBatchId,
            proposalId: proposalId,
            deletedAt: deletedAt,
          ),
        );
    }
  }
}
