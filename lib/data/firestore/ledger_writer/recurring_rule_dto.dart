import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// Field names of a `recurring_rules` document.
abstract final class RecurringRuleFields {
  /// `kind`: see [RecurringRuleDto.kind].
  static const String kind = 'kind';

  /// `amount`: see [RecurringRuleDto.amount].
  static const String amount = 'amount';

  /// `currency`: see [RecurringRuleDto.currency].
  static const String currency = 'currency';

  /// `account_id`: see [RecurringRuleDto.accountId].
  static const String accountId = 'account_id';

  /// `to_account_id`: see [RecurringRuleDto.toAccountId].
  static const String toAccountId = 'to_account_id';

  /// `category_id`: see [RecurringRuleDto.categoryId].
  static const String categoryId = 'category_id';

  /// `note`: see [RecurringRuleDto.note].
  static const String note = 'note';

  /// `tags`: see [RecurringRuleDto.tags].
  static const String tags = 'tags';

  /// `interval`: see [RecurringRuleDto.interval].
  static const String interval = 'interval';

  /// `unit`: see [RecurringRuleDto.unit].
  static const String unit = 'unit';

  /// `start_on`: see [RecurringRuleDto.startOn].
  static const String startOn = 'start_on';

  /// `show_mode`: see [RecurringRuleDto.showMode].
  static const String showMode = 'show_mode';

  /// `effective_from`: see [RecurringRuleDto.effectiveFrom].
  static const String effectiveFrom = 'effective_from';

  /// `version`: see [RecurringRuleDto.version].
  static const String version = 'version';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    kind,
    amount,
    currency,
    accountId,
    toAccountId,
    categoryId,
    note,
    tags,
    interval,
    unit,
    startOn,
    showMode,
    effectiveFrom,
    version,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `recurring_rules` collection (AD-20), in the shared
/// book or a private zone (Story 8.1). The account fields hold real account
/// IDs, never a `pf:` alias.
///
/// [createdBy] and [createdAt] are set only when the writer creates the
/// document, and left out of the map otherwise. Unknown fields read from a
/// document stay in [extra] and are written back as they are.
@immutable
final class RecurringRuleDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.kind,
    required this.accountId,
    required this.amount,
    required this.currency,
    required this.interval,
    required this.unit,
    required this.startOn,
    required this.showMode,
    required this.effectiveFrom,
    required this.version,
    required this.stamp,
    this.toAccountId,
    this.categoryId,
    this.note = '',
    this.tags = const [],
    this.deletedAt,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [rule] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromRule(
    RecurringRule rule, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => RecurringRuleDto(
    id: rule.id,
    kind: rule.kind,
    accountId: rule.accountId,
    amount: rule.amount.minor,
    currency: rule.amount.currency,
    toAccountId: rule.toAccountId,
    categoryId: rule.categoryId,
    note: rule.note,
    tags: rule.tags,
    interval: rule.interval,
    unit: rule.unit,
    startOn: rule.startOn,
    showMode: rule.showMode,
    effectiveFrom: rule.effectiveFrom,
    version: rule.version,
    deletedAt: rule.deletedAt?.toUtc(),
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
    stamp: stamp,
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type, the kind, unit or show mode is
  /// not one this app knows, or a day is not a valid `YYYY-MM-DD`. A missing
  /// `note` reads as empty, missing `tags` as none.
  static Result<RecurringRuleDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final kind = TransactionKind.fromWire(map[RecurringRuleFields.kind]);
    final unit = RecurrenceUnit.fromWire(map[RecurringRuleFields.unit]);
    final showMode = RecurrenceShowMode.fromWire(
      map[RecurringRuleFields.showMode],
    );
    final startOn = CalendarDay.tryParse(
      reader.string(RecurringRuleFields.startOn),
    );
    final effectiveFrom = CalendarDay.tryParse(
      reader.string(RecurringRuleFields.effectiveFrom),
    );
    final dto = RecurringRuleDto(
      id: reader.string(LedgerFields.id),
      kind: kind ?? TransactionKind.expense,
      accountId: reader.string(RecurringRuleFields.accountId),
      amount: reader.integer(RecurringRuleFields.amount),
      currency: reader.string(RecurringRuleFields.currency),
      toAccountId: reader.optionalString(RecurringRuleFields.toAccountId),
      categoryId: reader.optionalString(RecurringRuleFields.categoryId),
      note: reader.optionalString(RecurringRuleFields.note) ?? '',
      tags: map[RecurringRuleFields.tags] == null
          ? const []
          : reader.strings(RecurringRuleFields.tags),
      interval: reader.integer(RecurringRuleFields.interval),
      unit: unit ?? RecurrenceUnit.month,
      startOn: startOn ?? CalendarDay(1970, 1, 1),
      showMode: showMode ?? RecurrenceShowMode.onDay,
      effectiveFrom: effectiveFrom ?? CalendarDay(1970, 1, 1),
      version: reader.integer(RecurringRuleFields.version),
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
      createdBy: reader.optionalString(LedgerFields.createdBy),
      createdAt: reader.optionalTime(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(RecurringRuleFields.all),
    );
    final valid =
        reader.ok &&
        stamp.isOk &&
        kind != null &&
        unit != null &&
        showMode != null &&
        startOn != null &&
        effectiveFrom != null;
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

  /// Income, expense or transfer; never changes.
  final TransactionKind kind;

  /// The account of an income or expense, the source of a transfer.
  final String accountId;

  /// The amount of each occurrence in minor units of [currency].
  final int amount;

  /// The ISO 4217 code of [amount].
  final String currency;

  /// The destination of a transfer, `null` otherwise.
  final String? toAccountId;

  /// The category of an income or expense, `null` for a transfer.
  final String? categoryId;

  /// The note, empty when there is none.
  final String note;

  /// The tags.
  final List<String> tags;

  /// Repeat every this many [unit]s.
  final int interval;

  /// The unit of [interval].
  final RecurrenceUnit unit;

  /// The day of the first occurrence.
  final CalendarDay startOn;

  /// When an occurrence shows up.
  final RecurrenceShowMode showMode;

  /// The day the current schedule applies from.
  final CalendarDay effectiveFrom;

  /// 1 when created, +1 each time the schedule changes.
  final int version;

  /// When the rule was soft-deleted, or `null`.
  final DateTime? deletedAt;

  /// The uid of the creator, when known.
  final String? createdBy;

  /// When the rule was created, when known.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document. `to_account_id` and `category_id` are `null` when
  /// the rule has none (so an update merged into the stored document clears
  /// them); `created_by` and `created_at` are left out when unknown, so a
  /// merge keeps the stored ones.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    RecurringRuleFields.kind: kind.wireName,
    RecurringRuleFields.amount: amount,
    RecurringRuleFields.currency: currency,
    RecurringRuleFields.accountId: accountId,
    RecurringRuleFields.toAccountId: toAccountId,
    RecurringRuleFields.categoryId: categoryId,
    RecurringRuleFields.note: note,
    RecurringRuleFields.tags: List<String>.of(tags),
    RecurringRuleFields.interval: interval,
    RecurringRuleFields.unit: unit.wireName,
    RecurringRuleFields.startOn: startOn.iso,
    RecurringRuleFields.showMode: showMode.wireName,
    RecurringRuleFields.effectiveFrom: effectiveFrom.iso,
    RecurringRuleFields.version: version,
    LedgerFields.deletedAt: deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The rule this document stores.
  RecurringRule toRule() => RecurringRule(
    id: id,
    kind: kind,
    accountId: accountId,
    amount: Money(amount, currency),
    toAccountId: toAccountId,
    categoryId: categoryId,
    note: note,
    tags: tags,
    interval: interval,
    unit: unit,
    startOn: startOn,
    showMode: showMode,
    effectiveFrom: effectiveFrom,
    version: version,
    createdBy: createdBy ?? '',
    deletedAt: deletedAt,
  );
}
