import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// Field names of a `templates` document.
abstract final class TemplateFields {
  /// `name`: see [TemplateDto.name].
  static const String name = 'name';

  /// `kind`: see [TemplateDto.kind].
  static const String kind = 'kind';

  /// `amount`: see [TemplateDto.amount].
  static const String amount = 'amount';

  /// `currency`: see [TemplateDto.currency].
  static const String currency = 'currency';

  /// `account_id`: see [TemplateDto.accountId].
  static const String accountId = 'account_id';

  /// `to_account_id`: see [TemplateDto.toAccountId].
  static const String toAccountId = 'to_account_id';

  /// `category_id`: see [TemplateDto.categoryId].
  static const String categoryId = 'category_id';

  /// `note`: see [TemplateDto.note].
  static const String note = 'note';

  /// `tags`: see [TemplateDto.tags].
  static const String tags = 'tags';

  /// `sort_order`: see [TemplateDto.sortOrder].
  static const String sortOrder = 'sort_order';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    name,
    kind,
    amount,
    currency,
    accountId,
    toAccountId,
    categoryId,
    note,
    tags,
    sortOrder,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `templates` collection (AD-20), in the shared book
/// (Story 3.14) or a private zone (Story 6.2). The account fields hold real
/// account IDs, never a `pf:` alias.
///
/// [amount] and [currency] are both set or both absent. [createdBy] and
/// [createdAt] are set only when the writer creates the document, and left
/// out of the map otherwise. Unknown fields read from a document stay in
/// [extra] and are written back as they are.
@immutable
final class TemplateDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.name,
    required this.kind,
    required this.accountId,
    required this.stamp,
    this.amount,
    this.currency,
    this.toAccountId,
    this.categoryId,
    this.note = '',
    this.tags = const [],
    this.sortOrder = 0,
    this.deletedAt,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [template] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromTemplate(
    TransactionTemplate template, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => TemplateDto(
    id: template.id,
    name: template.name,
    kind: template.kind,
    amount: template.amount?.minor,
    currency: template.amount?.currency,
    accountId: template.accountId,
    toAccountId: template.toAccountId,
    categoryId: template.categoryId,
    note: template.note,
    tags: template.tags,
    sortOrder: template.sortOrder,
    deletedAt: template.deletedAt?.toUtc(),
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
    stamp: stamp,
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type, the kind is not one this app
  /// knows, or only one of `amount` and `currency` is set. A missing
  /// `note` reads as empty, missing `tags` as none, a missing `sort_order`
  /// as 0.
  static Result<TemplateDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final kind = TransactionKind.fromWire(map[TemplateFields.kind]);
    final amount = reader.optionalInteger(TemplateFields.amount);
    final currency = reader.optionalString(TemplateFields.currency);
    final dto = TemplateDto(
      id: reader.string(LedgerFields.id),
      name: reader.string(TemplateFields.name),
      kind: kind ?? TransactionKind.expense,
      amount: amount,
      currency: currency,
      accountId: reader.string(TemplateFields.accountId),
      toAccountId: reader.optionalString(TemplateFields.toAccountId),
      categoryId: reader.optionalString(TemplateFields.categoryId),
      note: reader.optionalString(TemplateFields.note) ?? '',
      tags: map[TemplateFields.tags] == null
          ? const []
          : reader.strings(TemplateFields.tags),
      sortOrder: reader.optionalInteger(TemplateFields.sortOrder) ?? 0,
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
      createdBy: reader.optionalString(LedgerFields.createdBy),
      createdAt: reader.optionalTime(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(TemplateFields.all),
    );
    final valid =
        reader.ok &&
        stamp.isOk &&
        kind != null &&
        (amount == null) == (currency == null);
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

  /// Income, expense or transfer; never changes.
  final TransactionKind kind;

  /// The amount in minor units of [currency], or `null` when the template
  /// has none.
  final int? amount;

  /// The ISO 4217 code of [amount], or `null` when the template has none.
  final String? currency;

  /// The account of an income or expense, the source of a transfer.
  final String accountId;

  /// The destination of a transfer, `null` otherwise.
  final String? toAccountId;

  /// The category of an income or expense, `null` for a transfer.
  final String? categoryId;

  /// The note, empty when there is none.
  final String note;

  /// The tags.
  final List<String> tags;

  /// The place of the template among the others.
  final int sortOrder;

  /// When the template was soft-deleted, or `null`.
  final DateTime? deletedAt;

  /// The uid of the creator, when known.
  final String? createdBy;

  /// When the template was created, when known.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document. `amount` and `currency` are both `null` when the
  /// template has no amount (so an update merged into the stored document
  /// clears them); `created_by` and `created_at` are left out when unknown,
  /// so a merge keeps the stored ones.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    TemplateFields.name: name,
    TemplateFields.kind: kind.wireName,
    TemplateFields.amount: amount,
    TemplateFields.currency: currency,
    TemplateFields.accountId: accountId,
    TemplateFields.toAccountId: toAccountId,
    TemplateFields.categoryId: categoryId,
    TemplateFields.note: note,
    TemplateFields.tags: List<String>.of(tags),
    TemplateFields.sortOrder: sortOrder,
    LedgerFields.deletedAt: deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The template this document stores.
  TransactionTemplate toTemplate() {
    final amount = this.amount;
    final currency = this.currency;
    return TransactionTemplate(
      id: id,
      name: name,
      kind: kind,
      amount: amount == null || currency == null
          ? null
          : Money(amount, currency),
      accountId: accountId,
      toAccountId: toAccountId,
      categoryId: categoryId,
      note: note,
      tags: tags,
      sortOrder: sortOrder,
      deletedAt: deletedAt,
    );
  }
}
